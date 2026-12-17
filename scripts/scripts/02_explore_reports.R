# 02_explore_reports.R
# Purpose: first exploratory look at the cleaned WHW reports.
# Input:   clean_data/whw_clean_live.csv   (made by 01_clean_whw_reports.R)
# Output:  results/figures/reports_per_month_by_conservancy.png
#          results/figures/syndrome_frequency.png
#          results/tables/syndrome_frequency.csv
# Run from the repository root folder.

library(tidyverse)

live_clean <- read_csv("clean_data/whw_clean_live.csv")
dir.create("results/figures", showWarnings = FALSE, recursive = TRUE)
dir.create("results/tables", showWarnings = FALSE, recursive = TRUE)

# ---- 1. How many reports, where, and when? ---------------------------
# Supports Question 1 (seasonality) and Question 2 (is reporting uneven?)
reports_per_month <- live_clean |>
  count(year_month, conservancy)
print(reports_per_month)

p_month <- ggplot(reports_per_month, aes(year_month, n, fill = conservancy)) +
  geom_col() +
  labs(title = "Reports with syndrome answers, by month and conservancy",
       x = "Month", y = "Number of reports", fill = "Conservancy") +
  theme_minimal()
ggsave("results/figures/reports_per_month_by_conservancy.png",
       p_month, width = 8, height = 5, dpi = 150)

# ---- 2. Which syndromes are reported most often? ---------------------
# For each yes/no question: how many reports answered, and how many said yes.
syndrome_freq <- live_clean |>
  select(report_id, where(~ all(na.omit(.x) %in% c("yes", "no", "unsure")) &&
                            any(!is.na(.x)))) |>
  pivot_longer(-report_id, names_to = "question", values_to = "answer") |>
  filter(!is.na(answer)) |>
  group_by(question) |>
  summarise(n_answered = n(),
            n_yes      = sum(answer == "yes"),
            n_unsure   = sum(answer == "unsure"),
            pct_yes    = round(100 * n_yes / n_answered, 1),
            .groups = "drop") |>
  arrange(desc(n_yes))
write_csv(syndrome_freq, "results/tables/syndrome_frequency.csv")
print(syndrome_freq, n = 10)

p_syn <- syndrome_freq |>
  filter(n_yes > 0) |>
  mutate(question = str_replace_all(question, "_", " ") |> str_remove("\\?$")) |>
  ggplot(aes(n_yes, reorder(question, n_yes))) +
  geom_col() +
  labs(title = "Syndrome questions answered 'yes' most often",
       x = "Number of reports answering yes", y = NULL) +
  theme_minimal()
ggsave("results/figures/syndrome_frequency.png",
       p_syn, width = 9, height = 5, dpi = 150)

# ---- 3. Missing data check -------------------------------------------
# Which variables are most often blank?
missing_summary <- live_clean |>
  summarise(across(everything(), ~ sum(is.na(.x)))) |>
  pivot_longer(everything(), names_to = "variable", values_to = "n_missing") |>
  filter(n_missing > 0) |>
  arrange(desc(n_missing))
print(missing_summary, n = 10)
