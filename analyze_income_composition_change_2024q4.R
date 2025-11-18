#!/usr/bin/env Rscript
# =============================================================================
# Income Composition Analysis: 2024 Q4 Methodological Change
# Analyzing changes in job vs non-job income subdeclaration
# =============================================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)

outdir <- "outputs"
datadir <- "data"

message("=== INCOME COMPOSITION CHANGE ANALYSIS ===\n")
message("Hypothesis: Starting 2024 Q4, subdeclaration of non-job income reduced\n")

# Helper function to calculate income components by decile
analyze_quarter <- function(year, quarter) {
  
  file_path <- file.path(datadir, paste0("eph_", year, "q", quarter, "_individual.rds"))
  
  if (!file.exists(file_path)) {
    return(NULL)
  }
  
  base <- readRDS(file_path)
  
  # Individual level: separate labor and non-labor income
  # P47T = Total individual income (all sources)
  # P21 = Main occupation labor income
  # Non-labor = P47T - P21
  
  ind_data <- base %>%
    filter(!is.na(P47T), !is.na(P21)) %>%
    mutate(
      P47T = ifelse(P47T < 0, 0, P47T),  # Clean negative codes
      P21 = ifelse(P21 < 0, 0, P21),
      non_labor_income = pmax(0, P47T - P21),  # Non-job income
      labor_income = P21
    ) %>%
    select(CODUSU, NRO_HOGAR, COMPONENTE, PONDERA, PONDIH, IPCF,
           labor_income, non_labor_income, P47T)
  
  # Aggregate to household level
  hh_data <- ind_data %>%
    group_by(CODUSU, NRO_HOGAR) %>%
    summarise(
      PONDIH = first(PONDIH),
      IPCF = first(IPCF),
      total_labor = sum(labor_income, na.rm = TRUE),
      total_non_labor = sum(non_labor_income, na.rm = TRUE),
      total_income = sum(P47T, na.rm = TRUE),
      .groups = 'drop'
    ) %>%
    filter(!is.na(IPCF), IPCF > 0, !is.na(PONDIH), PONDIH > 0)
  
  # Calculate deciles
  hh_data <- hh_data %>%
    arrange(IPCF) %>%
    mutate(
      cumsum_weight = cumsum(PONDIH),
      percentile = pmin(100, ceiling(cumsum_weight / sum(PONDIH) * 100)),
      decile = ceiling(percentile / 10)
    )
  
  # Summary by decile
  summary <- hh_data %>%
    group_by(decile) %>%
    summarise(
      n_households = n(),
      mean_labor = weighted.mean(total_labor, PONDIH, na.rm = TRUE),
      mean_non_labor = weighted.mean(total_non_labor, PONDIH, na.rm = TRUE),
      mean_total = weighted.mean(total_income, PONDIH, na.rm = TRUE),
      median_labor = median(total_labor),
      median_non_labor = median(total_non_labor),
      .groups = 'drop'
    ) %>%
    mutate(
      pct_labor = mean_labor / mean_total * 100,
      pct_non_labor = mean_non_labor / mean_total * 100,
      year = year,
      quarter = quarter,
      period = paste0(year, " Q", quarter)
    )
  
  return(summary)
}

# Analyze all quarters from 2023 onwards
message("Analyzing quarters 2023 Q1 - 2025 Q2...\n")

results_list <- list()
periods <- expand.grid(year = 2023:2025, quarter = 1:4)

for (i in 1:nrow(periods)) {
  year <- periods$year[i]
  quarter <- periods$quarter[i]
  
  result <- analyze_quarter(year, quarter)
  if (!is.null(result)) {
    key <- paste0(year, "_Q", quarter)
    results_list[[key]] <- result
    message(sprintf("✓ Processed %s Q%d", year, quarter))
  }
}

# Combine all results
results_df <- bind_rows(results_list)

# Save results
output_file <- file.path(outdir, "income_composition_by_quarter_decile.csv")
write_csv(results_df, output_file)
message("\n✓ Saved: ", output_file)

# Print summary
message("\n=== SUMMARY: AVERAGE INCOME COMPOSITION ===\n")

# Before vs After 2024 Q4
before_q4 <- results_df %>%
  filter(year < 2024 | (year == 2024 & quarter < 4)) %>%
  group_by(decile) %>%
  summarise(
    mean_pct_labor = mean(pct_labor, na.rm = TRUE),
    mean_pct_non_labor = mean(pct_non_labor, na.rm = TRUE),
    .groups = 'drop'
  )

after_q4 <- results_df %>%
  filter(year == 2024 & quarter >= 4 | year == 2025) %>%
  group_by(decile) %>%
  summarise(
    mean_pct_labor = mean(pct_labor, na.rm = TRUE),
    mean_pct_non_labor = mean(pct_non_labor, na.rm = TRUE),
    .groups = 'drop'
  )

comparison <- before_q4 %>%
  rename(labor_before = mean_pct_labor, non_labor_before = mean_pct_non_labor) %>%
  left_join(
    after_q4 %>% rename(labor_after = mean_pct_labor, non_labor_after = mean_pct_non_labor),
    by = "decile"
  ) %>%
  mutate(
    change_non_labor = non_labor_after - non_labor_before,
    change_labor = labor_after - labor_before
  )

message("Average income composition by decile (% of total income):\n")
message(sprintf("%-8s %12s %12s %12s %12s %15s", 
                "Decile", "Labor-Pre", "Labor-Post", "NonLab-Pre", "NonLab-Post", "Change NonLab"))
message(strrep("-", 80))

for (i in 1:nrow(comparison)) {
  message(sprintf("%-8d %11.1f%% %11.1f%% %11.1f%% %12.1f%% %14.1f pp",
                  comparison$decile[i],
                  comparison$labor_before[i],
                  comparison$labor_after[i],
                  comparison$non_labor_before[i],
                  comparison$non_labor_after[i],
                  comparison$change_non_labor[i]))
}

message("\n=== ANALYSIS COMPLETE ===")
message("\nNext step: Run plot_income_composition_change_2024q4.R to visualize")
