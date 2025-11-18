#!/usr/bin/env Rscript
# =============================================================================
# Poverty Analysis with Income Adjustments (2016-2025, All Quarters)
# Using Official INDEC Methodology (Adult Equivalent Scales)
# =============================================================================
library(eph)
library(dplyr)
library(tidyr)
library(readxl)
library(ggplot2)
library(scales)
library(readr)

# Setup
outdir <- "outputs"
datadir <- "data"
if (!dir.exists(outdir)) dir.create(outdir, recursive = TRUE)
if (!dir.exists(datadir)) dir.create(datadir, recursive = TRUE)

message("=== POVERTY ANALYSIS WITH INCOME ADJUSTMENTS (2016-2025) ===")
message("Using official INDEC methodology with adult equivalent scales\n")

# 1. Load poverty basket (regional CBT)
message("Loading poverty basket...")
basket <- get_poverty_lines(regional = TRUE)

# 2. Load adjustment coefficients
message("\n=== LOADING ADJUSTMENT COEFFICIENTS ===\n")

# SIPA/EPH ratios (normalized to 2022 = 1.0)
sipa_eph <- read.csv(file.path(outdir, "sipa_eph_q2_comparison_yearly.csv"))
sipa_2022_ratio <- sipa_eph$ratio_net_to_eph[sipa_eph$year == 2022]
sipa_eph <- sipa_eph %>%
  mutate(sipa_adjustment = ratio_net_to_eph / sipa_2022_ratio) %>%
  select(year, sipa_adjustment)

message("SIPA adjustments loaded (normalized to 2022 = 1.0)")

# CEDLAS percentile coefficients
cedlas_coef <- read_excel("coef_ajuste.xlsx", sheet = "coef_p", skip = 3)
names(cedlas_coef) <- c("percentile", "cedlas_coef")

message("CEDLAS percentile coefficients loaded (100 percentiles)")

# 3. Calculate poverty for each year-quarter
years <- 2016:2025
quarters <- 1:4
results_list <- list()

for (year in years) {
  for (quarter in quarters) {
    message("\n--- Processing ", year, " Q", quarter, " ---")
    
    tryCatch({
      # Load EPH data
      cache_file <- file.path(datadir, paste0("eph_", year, "q", quarter, "_individual.rds"))
      
      if (!file.exists(cache_file)) {
        message("Data not found for ", year, " Q", quarter, ", skipping...")
        next
      }
      
      base_original <- readRDS(cache_file)
      message("Loaded ", nrow(base_original), " records")
      
      # Get SIPA adjustment
      sipa_adj <- sipa_eph %>% filter(year == !!year) %>% pull(sipa_adjustment)
      if (length(sipa_adj) == 0) {
        message("WARNING: No SIPA adjustment for ", year, ", using 1.0")
        sipa_adj <- 1.0
      }
      message("SIPA adjustment: ", round(sipa_adj, 4))
      
      # Check for ITF variable (total family income)
      if (!"ITF" %in% names(base_original)) {
        message("WARNING: No ITF variable for ", year, " Q", quarter, ", skipping...")
        next
      }
      
      # Calculate original poverty using official method
      # Capture the summary output
      pov_summary_orig <- capture.output({
        pov_data_orig <- calculate_poverty(base_original, basket, print_summary = TRUE)
      })
      
      # Extract rates from the summary tibble printed
      # The function prints but also groups and summarizes
      pov_orig_summary <- pov_data_orig %>%
        group_by(ANO4, TRIMESTRE) %>%
        summarise(
          Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH[COMPONENTE == 1], na.rm = TRUE),
          Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH[COMPONENTE == 1], na.rm = TRUE),
          .groups = "drop"
        )
      
      # Create adjusted datasets
      # We need to adjust ITF (total family income) at the household level
      
      # Scenario 1: SIPA-adjusted
      base_sipa <- base_original %>%
        mutate(ITF = ITF * sipa_adj)
      
      pov_summary_sipa <- capture.output({
        pov_data_sipa <- calculate_poverty(base_sipa, basket, print_summary = TRUE)
      })
      
      pov_sipa_summary <- pov_data_sipa %>%
        group_by(ANO4, TRIMESTRE) %>%
        summarise(
          Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH[COMPONENTE == 1], na.rm = TRUE),
          Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH[COMPONENTE == 1], na.rm = TRUE),
          .groups = "drop"
        )
      
      # Scenario 2: Fully adjusted (SIPA × CEDLAS)
      # For this, we need to assign percentiles based on original IPCF
      # Then apply both adjustments to ITF
      
      # Calculate IPCF for percentile assignment
      base_for_percentiles <- base_original %>%
        filter(!is.na(IPCF), !is.na(PONDIH), PONDIH > 0, IPCF >= 0) %>%
        arrange(IPCF, CODUSU, NRO_HOGAR)
      
      total_pop <- sum(base_for_percentiles$PONDIH)
      
      base_for_percentiles <- base_for_percentiles %>%
        mutate(
          cumsum_weight = cumsum(PONDIH),
          percentile = pmin(100, ceiling(cumsum_weight / total_pop * 100))
        ) %>%
        select(CODUSU, NRO_HOGAR, COMPONENTE, percentile)
      
      # Join percentiles back and apply adjustments
      base_full <- base_original %>%
        left_join(base_for_percentiles, by = c("CODUSU", "NRO_HOGAR", "COMPONENTE")) %>%
        left_join(cedlas_coef, by = "percentile") %>%
        mutate(
          cedlas_coef = ifelse(is.na(cedlas_coef), 1.0, cedlas_coef),
          # Apply both adjustments to ITF
          # Note: We apply household-average CEDLAS coefficient
          ITF = ITF * sipa_adj
        )
      
      # For full adjustment, we need to apply CEDLAS at individual level
      # then aggregate back to household ITF
      # This is complex - let's use a household-level average approach
      
      # Calculate household average CEDLAS coefficient
      household_cedlas <- base_full %>%
        filter(!is.na(PONDIH), PONDIH > 0) %>%
        group_by(CODUSU, NRO_HOGAR) %>%
        summarise(
          cedlas_avg = weighted.mean(cedlas_coef, PONDIH, na.rm = TRUE),
          .groups = 'drop'
        )
      
      base_full <- base_full %>%
        select(-cedlas_coef) %>%
        left_join(household_cedlas, by = c("CODUSU", "NRO_HOGAR")) %>%
        mutate(
          cedlas_avg = ifelse(is.na(cedlas_avg), 1.0, cedlas_avg),
          ITF = ITF * cedlas_avg
        )
      
      pov_full <- suppressMessages(calculate_poverty(base_full, basket, print_summary = TRUE)) %>%
        ungroup() %>%
        as_tibble()
      
      # Extract results (these are already summary tibbles)
      # Create simple tibbles with only the necessary columns
      result_original <- tibble(
        year = year,
        quarter = quarter,
        scenario = "Original EPH",
        Tasa_pobreza = pov_original$Tasa_pobreza[1],
        Tasa_indigencia = pov_original$Tasa_indigencia[1]
      )
      
      result_sipa <- tibble(
        year = year,
        quarter = quarter,
        scenario = "SIPA-adjusted",
        Tasa_pobreza = pov_sipa$Tasa_pobreza[1],
        Tasa_indigencia = pov_sipa$Tasa_indigencia[1]
      )
      
      result_full <- tibble(
        year = year,
        quarter = quarter,
        scenario = "Fully Adjusted",
        Tasa_pobreza = pov_full$Tasa_pobreza[1],
        Tasa_indigencia = pov_full$Tasa_indigencia[1]
      )
      
      # Combine results
      year_results <- bind_rows(result_original, result_sipa, result_full)
      
      message("year_results columns: ", paste(names(year_results), collapse = ", "))
      
      # Print summary
      message(sprintf("\nPoverty rates (official methodology with adult equivalent scales):"))
      message(sprintf("  Original EPH:     %5.2f%%", result_original$Tasa_pobreza * 100))
      message(sprintf("  SIPA-adjusted:    %5.2f%%", result_sipa$Tasa_pobreza * 100))
      message(sprintf("  Fully Adjusted:   %5.2f%%", result_full$Tasa_pobreza * 100))
      
      key <- paste0(year, "_Q", quarter)
      results_list[[key]] <- year_results
      
    }, error = function(e) {
      message("ERROR processing ", year, " Q", quarter, ": ", e$message)
      message("Traceback: ", paste(sys.calls(), collapse = "\n"))
    })
  }
}

# Combine all results
if (length(results_list) > 0) {
  
  message(sprintf("\n=== Combining %d quarter results ===", length(results_list)))
  
  results_df <- bind_rows(results_list)
  
  message("Columns in results: ", paste(names(results_df), collapse = ", "))
  
  # Rename columns for clarity (already have correct names)
  results_df <- results_df %>%
    rename(
      poverty_rate = Tasa_pobreza,
      indigence_rate = Tasa_indigencia
    ) %>%
    mutate(
      poverty_rate_pct = poverty_rate * 100,
      indigence_rate_pct = indigence_rate * 100
    )
  
  # Save results
  output_file <- file.path(outdir, "poverty_rates_official_2016_2025_quarterly.csv")
  readr::write_csv(results_df, output_file)
  message("\n=== SAVED RESULTS TO ", output_file, " ===\n")
  
  # Print summary for Q2 only
  message("\n=== POVERTY RATE SUMMARY (Q2 ONLY) ===\n")
  
  summary_q2 <- results_df %>%
    filter(quarter == 2) %>%
    select(year, scenario, poverty_rate_pct) %>%
    pivot_wider(names_from = scenario, values_from = poverty_rate_pct)
  
  message(sprintf("%-6s %12s %15s %17s %12s %12s",
                  "Year", "Original", "SIPA-adj", "Full-adj", 
                  "Diff SIPA", "Diff Full"))
  message(paste(rep("-", 85), collapse = ""))
  
  for (i in seq_len(nrow(summary_q2))) {
    diff_sipa <- summary_q2$`SIPA-adjusted`[i] - summary_q2$`Original EPH`[i]
    diff_full <- summary_q2$`Fully Adjusted`[i] - summary_q2$`Original EPH`[i]
    
    message(sprintf("%-6d %11.2f%% %14.2f%% %16.2f%% %10.2f pp %10.2f pp",
                    summary_q2$year[i],
                    summary_q2$`Original EPH`[i],
                    summary_q2$`SIPA-adjusted`[i],
                    summary_q2$`Fully Adjusted`[i],
                    diff_sipa,
                    diff_full))
  }
  
  # Calculate average
  if (nrow(summary_q2) > 0) {
    avg_original <- mean(summary_q2$`Original EPH`, na.rm = TRUE)
    avg_sipa <- mean(summary_q2$`SIPA-adjusted`, na.rm = TRUE)
    avg_full <- mean(summary_q2$`Fully Adjusted`, na.rm = TRUE)
    
    message(paste(rep("-", 85), collapse = ""))
    message(sprintf("%-6s %11.2f%% %14.2f%% %16.2f%% %10.2f pp %10.2f pp",
                    "Average",
                    avg_original,
                    avg_sipa,
                    avg_full,
                    avg_sipa - avg_original,
                    avg_full - avg_original))
  }
  
  message("\n=== ANALYSIS COMPLETE ===")
  message("Using official INDEC methodology with adult equivalent scales")
  
} else {
  message("ERROR: No results to analyze!")
}
