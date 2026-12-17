# 01_clean_whw_reports.R
# Purpose: clean the raw WHW (EarthRanger) report export for analysis.
# Input:   raw_data/whw_raw_live.csv   (not in the repo; see README)
# Output:  clean_data/whw_clean_live.csv
#          results/tables/cleaning_log.csv
# Run from the repository root folder.

library(tidyverse)

# ---- 1. read in raw data ---------------------------------------------
live_reports_raw <- read_csv("raw_data/whw_raw_live.csv")

# Keep a log of how many reports remain after each step
cleaning_log <- tibble(step = "Raw reports", reports = nrow(live_reports_raw))
log_step <- function(df, step) {
  cleaning_log <<- bind_rows(cleaning_log, tibble(step = step, reports = nrow(df)))
  df
}

# ---- 2. remove test reports ------------------------------------------
live_reports <- live_reports_raw |>
  filter(is.na(Title) | !str_detect(Title, regex("test", ignore_case = TRUE))) |>
  log_step("Removed test reports")

# ---- 3. merge questions renamed between form versions ----------------
# The newer question is used; the older one fills in where it is blank.
live_reports <- live_reports |>
  mutate(
    `Is_the_animal_struggling_to_pass_stool?` =
      coalesce(`Is_the_animal_struggling_to_pass_stool?`,
               `Is_animal_struggling_to_pass_stool?`),
    `Are_there_a_lot_of_ticks?` =
      coalesce(`Are_there_a_lot_of_ticks?`,
               `Are_there_a_lot_of_ticks_or_fleas?`)
  )

# ---- 4. find the yes/no/unsure syndrome questions --------------------
is_yes_no <- function(x) {
  vals <- unique(tolower(trimws(x[!is.na(x)])))
  length(vals) > 0 && all(vals %in% c("yes", "no", "unsure"))
}
# Two yes/no questions that describe the scene, not a syndrome
scene_cols <- c("Is_there_a_carcass_visible_that_may_have_been_fed_on?",
                "Are_there_any_signs_of_human_activity?")
syndrome_cols <- live_reports |>
  select(where(is_yes_no)) |>
  select(-any_of(scene_cols)) |>
  select(-`Is_animal_struggling_to_pass_stool?`,
         -`Are_there_a_lot_of_ticks_or_fleas?`) |>
  names()

# ---- 5. keep reports that answered at least one syndrome question ----
# Reports with no syndrome answers carry no syndromic information.
live_reports <- live_reports |>
  filter(if_any(all_of(syndrome_cols), ~ !is.na(.x))) |>
  log_step("Kept reports with at least one syndrome answer")

# ---- 6. build the analysis table -------------------------------------
live_clean <- live_reports |>
  transmute(
    report_id    = Report_Id,
    reported_at  = `Reported_At_(GMT+0:0)`,
    report_date  = as_date(reported_at),
    year_month   = floor_date(report_date, "month"),
    conservancy  = str_extract(Report_Type, "^[^-]+"),          # e.g. "Mpala"
    species      = str_remove(Species, " / .*") |> str_squish(), # drop Swahili names
    body_condition = as.integer(str_extract(Body_condition_score, "^\\s*\\d")),
    across(all_of(syndrome_cols), ~ str_to_lower(str_squish(.x)))
  ) |>
  # Standardise the zebra species names
  mutate(species = case_when(
    str_detect(species, regex("zebra", ignore_case = TRUE)) &
      str_detect(species, regex("grevy", ignore_case = TRUE))    ~ "Grevy's zebra",
    str_detect(species, regex("zebra", ignore_case = TRUE)) &
      str_detect(species, regex("burchell", ignore_case = TRUE)) ~ "Burchell's zebra",
    TRUE ~ species))

# ---- 7. save ---------------------------------------------------------
dir.create("clean_data", showWarnings = FALSE)
dir.create("results/tables", showWarnings = FALSE, recursive = TRUE)
write_csv(live_clean, "clean_data/whw_clean_live.csv")
write_csv(cleaning_log, "results/tables/cleaning_log.csv")
print(cleaning_log)
