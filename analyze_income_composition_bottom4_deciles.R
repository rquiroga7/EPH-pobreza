#!/usr/bin/env Rscript
# =============================================================================
# Income Composition Analysis - Bottom 4 Deciles Focus
# Looking for breakpoint in non-labor income in 2024Q4 or 2025Q1
# =============================================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)

outdir <- "outputs"
datadir <- "data"

message("=== INCOME COMPOSITION ANALYSIS - BOTTOM 4 DECILES ===\n")
message("Analyzing non-labor income changes for poorest 40% of households\n")

# Analyze quarter
analyze_quarter <- function(year, quarter) {
  
  file_path <- file.path(datadir, paste0("eph_", year, "q", quarter, "_individual.rds"))
  
  if (!file.exists(file_path)) {
    return(NULL)
  }
  
  base <- readRDS(file_path)
  
  # Define labor and non-labor income at individual level
  # P21 = Main occupation labor income (includes annualized aguinaldo)
  # V12_M = Pensions/retirement
  # Other non-labor = P47T - P21 - pensions
  
  ind_data <- base %>%
    mutate(
      P21 = ifelse(is.na(P21) | P21 < 0, 0, P21),
      P47T = ifelse(is.na(P47T) | P47T < 0, 0, P47T),
      V12_M = ifelse(is.na(V12_M) | V12_M < 0, 0, V12_M),
      labor_income = P21,
      pension_income = V12_M,
      other_non_labor = pmax(0, P47T - P21 - V12_M),
      non_labor_income = pension_income + other_non_labor,
      total_income = P47T
    ) %>%
    select(CODUSU, NRO_HOGAR, COMPONENTE, PONDERA, PONDIH, IPCF,
           labor_income, pension_income, other_non_labor, non_labor_income, total_income)
  
  # Aggregate to household level
  hh_data <- ind_data %>%
    group_by(CODUSU, NRO_HOGAR) %>%
    summarise(
      PONDIH = first(PONDIH),
      IPCF = first(IPCF),
      total_labor = sum(labor_income, na.rm = TRUE),
      total_pension = sum(pension_income, na.rm = TRUE),
      total_other_non_labor = sum(other_non_labor, na.rm = TRUE),
      total_non_labor = sum(non_labor_income, na.rm = TRUE),
      total_income = sum(total_income, na.rm = TRUE),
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
  
  # Focus on bottom 4 deciles
  summary <- hh_data %>%
    filter(decile <= 4) %>%
    group_by(decile) %>%
    summarise(
      n_households = n(),
      mean_labor = weighted.mean(total_labor, PONDIH, na.rm = TRUE),
      mean_pension = weighted.mean(total_pension, PONDIH, na.rm = TRUE),
      mean_other_non_labor = weighted.mean(total_other_non_labor, PONDIH, na.rm = TRUE),
      mean_non_labor = weighted.mean(total_non_labor, PONDIH, na.rm = TRUE),
      mean_total = weighted.mean(total_income, PONDIH, na.rm = TRUE),
      .groups = 'drop'
    ) %>%
    mutate(
      pct_labor = mean_labor / mean_total * 100,
      pct_pension = mean_pension / mean_total * 100,
      pct_other_non_labor = mean_other_non_labor / mean_total * 100,
      pct_non_labor = mean_non_labor / mean_total * 100,
      year = year,
      quarter = quarter,
      period = paste0(year, " Q", quarter),
      year_qtr = year + (quarter - 1) / 4
    )
  
  return(summary)
}

# Analyze 2023 Q1 through 2025 Q2
message("Analyzing quarters 2023Q1 - 2025Q2 for bottom 4 deciles...\n")

results_list <- list()
periods <- expand.grid(year = 2023:2025, quarter = 1:4)

for (i in 1:nrow(periods)) {
  year <- periods$year[i]
  quarter <- periods$quarter[i]
  
  result <- analyze_quarter(year, quarter)
  if (!is.null(result)) {
    key <- paste0(year, "_Q", quarter)
    results_list[[key]] <- result
    message(sprintf("✓ %s Q%d", year, quarter))
  }
}

results_df <- bind_rows(results_list)

# Save
output_file <- file.path(outdir, "income_composition_bottom4_deciles.csv")
write_csv(results_df, output_file)
message("\n✓ Saved: ", output_file)

# Display chronological time series
message("\n=== NON-LABOR INCOME % - BOTTOM 4 DECILES (Chronological) ===\n")

wide_data <- results_df %>%
  select(decile, year, quarter, pct_non_labor) %>%
  mutate(period = sprintf('%dQ%d', year, quarter)) %>%
  arrange(year, quarter) %>%
  select(decile, period, pct_non_labor) %>%
  pivot_wider(names_from = period, values_from = pct_non_labor)

print(wide_data, width = Inf)

# Calculate average across bottom 4 deciles by quarter
message("\n=== AVERAGE NON-LABOR % (Bottom 4 Deciles Combined) ===\n")

avg_by_quarter <- results_df %>%
  group_by(year, quarter) %>%
  summarise(
    avg_non_labor_pct = weighted.mean(pct_non_labor, n_households, na.rm = TRUE),
    avg_pension_pct = weighted.mean(pct_pension, n_households, na.rm = TRUE),
    avg_other_non_labor_pct = weighted.mean(pct_other_non_labor, n_households, na.rm = TRUE),
    .groups = 'drop'
  ) %>%
  mutate(period = sprintf('%dQ%d', year, quarter)) %>%
  arrange(year, quarter)

print(avg_by_quarter)

# Test for breakpoint
message("\n=== TESTING FOR STRUCTURAL BREAK ===\n")

message("Comparing periods:\n")
message("  Pre-2024Q4:  2023Q1 - 2024Q3 (7 quarters)\n")
message("  Post-2024Q4: 2024Q4 - 2025Q2 (3 quarters)\n\n")

pre_2024q4 <- avg_by_quarter %>%
  filter(year < 2024 | (year == 2024 & quarter < 4)) %>%
  summarise(
    mean_non_labor = mean(avg_non_labor_pct),
    sd_non_labor = sd(avg_non_labor_pct)
  )

post_2024q4 <- avg_by_quarter %>%
  filter(year == 2024 & quarter >= 4 | year == 2025) %>%
  summarise(
    mean_non_labor = mean(avg_non_labor_pct),
    sd_non_labor = sd(avg_non_labor_pct)
  )

message(sprintf("Pre-2024Q4:  Mean = %.2f%%, SD = %.2f%%", 
                pre_2024q4$mean_non_labor, pre_2024q4$sd_non_labor))
message(sprintf("Post-2024Q4: Mean = %.2f%%, SD = %.2f%%", 
                post_2024q4$mean_non_labor, post_2024q4$sd_non_labor))
message(sprintf("Difference:  %.2f pp", 
                post_2024q4$mean_non_labor - pre_2024q4$mean_non_labor))

# Test for 2025Q1 breakpoint
message("\n\nAlternative: Testing 2025Q1 as breakpoint:\n")
message("  Pre-2025Q1:  2023Q1 - 2024Q4 (8 quarters)\n")
message("  Post-2025Q1: 2025Q1 - 2025Q2 (2 quarters)\n\n")

pre_2025q1 <- avg_by_quarter %>%
  filter(year < 2025) %>%
  summarise(
    mean_non_labor = mean(avg_non_labor_pct),
    sd_non_labor = sd(avg_non_labor_pct)
  )

post_2025q1 <- avg_by_quarter %>%
  filter(year >= 2025) %>%
  summarise(
    mean_non_labor = mean(avg_non_labor_pct),
    sd_non_labor = sd(avg_non_labor_pct)
  )

message(sprintf("Pre-2025Q1:  Mean = %.2f%%, SD = %.2f%%", 
                pre_2025q1$mean_non_labor, pre_2025q1$sd_non_labor))
message(sprintf("Post-2025Q1: Mean = %.2f%%, SD = %.2f%%", 
                post_2025q1$mean_non_labor, post_2025q1$sd_non_labor))
message(sprintf("Difference:  %.2f pp", 
                post_2025q1$mean_non_labor - pre_2025q1$mean_non_labor))

message("\n=== ANALYSIS COMPLETE ===")
message("\nRun plot_income_composition_change_2024q4.R to visualize (will update for bottom 4 deciles)")
