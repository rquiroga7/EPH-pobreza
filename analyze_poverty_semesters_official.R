#!/usr/bin/env Rscript
# =============================================================================
# Poverty Analysis with Income Adjustments (Rolling Semesters 2016-2025)
# Using Official INDEC Methodology (Adult Equivalent Scales)
# Rolling semesters: Q(n-1) + Q(n) for 4 periods per year
# =============================================================================
library(eph)
library(dplyr)
library(tidyr)
library(readxl)
library(readr)

# Setup
outdir <- "outputs"
datadir <- "data"
if (!dir.exists(outdir)) dir.create(outdir, recursive = TRUE)
if (!dir.exists(datadir)) dir.create(datadir, recursive = TRUE)

message("=== POVERTY ANALYSIS - ROLLING SEMESTERS (2016-2025) ===")
message("Using official INDEC methodology with adult equivalent scales")
message("4 rolling semesters per year: Q(n-1)+Q1, Q1+Q2, Q2+Q3, Q3+Q4\n")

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

# 3. Helper function to load quarter data
load_quarter <- function(year, quarter) {
  cache_file <- file.path(datadir, paste0("eph_", year, "q", quarter, "_individual.rds"))
  
  if (!file.exists(cache_file)) {
    return(NULL)
  }
  
  base <- readRDS(cache_file)
  
  # Standardize CH05 to character to avoid type conflicts
  if ("CH05" %in% names(base)) {
    base$CH05 <- as.character(base$CH05)
  }
  
  base
}

# 4. Calculate poverty for rolling semesters
years <- 2016:2025
results_list <- list()

for (year in years) {
  for (semester in 1:4) {
    # Define which quarters to combine for this semester
    if (semester == 1) {
      # Prev year Q4 + Current year Q1
      year1 <- year - 1
      q1 <- 4
      year2 <- year
      q2 <- 1
      sem_label <- paste0("S1 ", year, " (", year1, " Q4 + ", year, " Q1)")
    } else if (semester == 2) {
      # Q1 + Q2
      year1 <- year
      q1 <- 1
      year2 <- year
      q2 <- 2
      sem_label <- paste0("S2 ", year, " (Q1 + Q2)")
    } else if (semester == 3) {
      # Q2 + Q3
      year1 <- year
      q1 <- 2
      year2 <- year
      q2 <- 3
      sem_label <- paste0("S3 ", year, " (Q2 + Q3)")
    } else {
      # Q3 + Q4
      year1 <- year
      q1 <- 3
      year2 <- year
      q2 <- 4
      sem_label <- paste0("S4 ", year, " (Q3 + Q4)")
    }
    
    message("\n--- Processing ", sem_label, " ---")
    
    tryCatch({
      # Load both quarters
      base_q1 <- load_quarter(year1, q1)
      base_q2 <- load_quarter(year2, q2)
      
      if (is.null(base_q1) || is.null(base_q2)) {
        message("Data not available for ", sem_label, ", skipping...")
        next
      }
      
      # Combine the two quarters
      base_original <- bind_rows(base_q1, base_q2)
      message("Combined ", nrow(base_q1), " + ", nrow(base_q2), " = ", nrow(base_original), " records")
      
      # Get SIPA adjustment (use the year of the second quarter)
      sipa_adj <- sipa_eph %>% filter(year == !!year2) %>% pull(sipa_adjustment)
      if (length(sipa_adj) == 0) {
        message("WARNING: No SIPA adjustment for ", year2, ", using 1.0")
        sipa_adj <- 1.0
      }
      message("SIPA adjustment: ", round(sipa_adj, 4))
      
      # Check for ITF variable
      if (!"ITF" %in% names(base_original)) {
        message("WARNING: No ITF variable, skipping...")
        next
      }
      
      # Calculate poverty for each quarter separately using official methodology
      # Use ALL individuals (not just household heads) weighted by PONDIH
      
      # Quarter 1 - original
      pov_data_q1_orig <- calculate_poverty(base_q1, basket, print_summary = FALSE)
      rate_q1_orig <- pov_data_q1_orig %>%
        summarise(Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH, na.rm = TRUE),
                  Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH, na.rm = TRUE))
      
      # Quarter 2 - original
      pov_data_q2_orig <- calculate_poverty(base_q2, basket, print_summary = FALSE)
      rate_q2_orig <- pov_data_q2_orig %>%
        summarise(Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH, na.rm = TRUE),
                  Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH, na.rm = TRUE))
      
      # Semester = average of two quarters
      pov_hh_orig <- tibble(
        Tasa_pobreza = mean(c(rate_q1_orig$Tasa_pobreza, rate_q2_orig$Tasa_pobreza)),
        Tasa_indigencia = mean(c(rate_q1_orig$Tasa_indigencia, rate_q2_orig$Tasa_indigencia))
      )
      
      message("Quarter 1 poverty: ", round(rate_q1_orig$Tasa_pobreza * 100, 2), "%")
      message("Quarter 2 poverty: ", round(rate_q2_orig$Tasa_pobreza * 100, 2), "%")
      message("Semester average: ", round(pov_hh_orig$Tasa_pobreza * 100, 2), "%")
      
      # Scenario 1: SIPA-adjusted
      base_q1_sipa <- base_q1 %>% mutate(ITF = ITF * sipa_adj)
      base_q2_sipa <- base_q2 %>% mutate(ITF = ITF * sipa_adj)
      
      # Quarter 1 - SIPA adjusted
      pov_data_q1_sipa <- calculate_poverty(base_q1_sipa, basket, print_summary = FALSE)
      rate_q1_sipa <- pov_data_q1_sipa %>%
        summarise(Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH, na.rm = TRUE),
                  Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH, na.rm = TRUE))
      
      # Quarter 2 - SIPA adjusted
      pov_data_q2_sipa <- calculate_poverty(base_q2_sipa, basket, print_summary = FALSE)
      rate_q2_sipa <- pov_data_q2_sipa %>%
        summarise(Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH, na.rm = TRUE),
                  Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH, na.rm = TRUE))
      
      # Semester average
      pov_hh_sipa <- tibble(
        Tasa_pobreza = mean(c(rate_q1_sipa$Tasa_pobreza, rate_q2_sipa$Tasa_pobreza)),
        Tasa_indigencia = mean(c(rate_q1_sipa$Tasa_indigencia, rate_q2_sipa$Tasa_indigencia))
      )
      
      # Scenario 2: Fully adjusted (SIPA × CEDLAS)
      # Apply to Q1
      base_q1_pct <- base_q1 %>%
        filter(!is.na(IPCF), !is.na(PONDIH), PONDIH > 0, IPCF >= 0) %>%
        arrange(IPCF) %>%
        mutate(
          cumsum_weight = cumsum(PONDIH),
          percentile = pmin(100, ceiling(cumsum_weight / sum(PONDIH) * 100))
        ) %>%
        select(CODUSU, NRO_HOGAR, COMPONENTE, percentile)
      
      base_q1_full <- base_q1 %>%
        left_join(base_q1_pct, by = c("CODUSU", "NRO_HOGAR", "COMPONENTE")) %>%
        left_join(cedlas_coef, by = "percentile") %>%
        mutate(cedlas_coef = ifelse(is.na(cedlas_coef), 1.0, cedlas_coef)) %>%
        group_by(CODUSU, NRO_HOGAR) %>%
        mutate(cedlas_avg = weighted.mean(cedlas_coef, PONDIH, na.rm = TRUE)) %>%
        ungroup() %>%
        mutate(
          cedlas_avg = ifelse(is.na(cedlas_avg), 1.0, cedlas_avg),
          ITF = ITF * sipa_adj * cedlas_avg
        )
      
      # Apply to Q2
      base_q2_pct <- base_q2 %>%
        filter(!is.na(IPCF), !is.na(PONDIH), PONDIH > 0, IPCF >= 0) %>%
        arrange(IPCF) %>%
        mutate(
          cumsum_weight = cumsum(PONDIH),
          percentile = pmin(100, ceiling(cumsum_weight / sum(PONDIH) * 100))
        ) %>%
        select(CODUSU, NRO_HOGAR, COMPONENTE, percentile)
      
      base_q2_full <- base_q2 %>%
        left_join(base_q2_pct, by = c("CODUSU", "NRO_HOGAR", "COMPONENTE")) %>%
        left_join(cedlas_coef, by = "percentile") %>%
        mutate(cedlas_coef = ifelse(is.na(cedlas_coef), 1.0, cedlas_coef)) %>%
        group_by(CODUSU, NRO_HOGAR) %>%
        mutate(cedlas_avg = weighted.mean(cedlas_coef, PONDIH, na.rm = TRUE)) %>%
        ungroup() %>%
        mutate(
          cedlas_avg = ifelse(is.na(cedlas_avg), 1.0, cedlas_avg),
          ITF = ITF * sipa_adj * cedlas_avg
        )
      
      # Quarter 1 - Fully adjusted
      pov_data_q1_full <- calculate_poverty(base_q1_full, basket, print_summary = FALSE)
      rate_q1_full <- pov_data_q1_full %>%
        summarise(Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH, na.rm = TRUE),
                  Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH, na.rm = TRUE))
      
      # Quarter 2 - Fully adjusted
      pov_data_q2_full <- calculate_poverty(base_q2_full, basket, print_summary = FALSE)
      rate_q2_full <- pov_data_q2_full %>%
        summarise(Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH, na.rm = TRUE),
                  Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH, na.rm = TRUE))
      
      # Semester average
      pov_hh_full <- tibble(
        Tasa_pobreza = mean(c(rate_q1_full$Tasa_pobreza, rate_q2_full$Tasa_pobreza)),
        Tasa_indigencia = mean(c(rate_q1_full$Tasa_indigencia, rate_q2_full$Tasa_indigencia))
      )
      
      # Create result rows
      result_original <- tibble(
        year = year,
        semester = semester,
        semester_label = sem_label,
        scenario = "Original EPH",
        Tasa_pobreza = pov_hh_orig$Tasa_pobreza,
        Tasa_indigencia = pov_hh_orig$Tasa_indigencia
      )
      
      result_sipa <- tibble(
        year = year,
        semester = semester,
        semester_label = sem_label,
        scenario = "SIPA-adjusted",
        Tasa_pobreza = pov_hh_sipa$Tasa_pobreza,
        Tasa_indigencia = pov_hh_sipa$Tasa_indigencia
      )
      
      result_full <- tibble(
        year = year,
        semester = semester,
        semester_label = sem_label,
        scenario = "Fully Adjusted",
        Tasa_pobreza = pov_hh_full$Tasa_pobreza,
        Tasa_indigencia = pov_hh_full$Tasa_indigencia
      )
      
      # Combine results
      semester_results <- bind_rows(result_original, result_sipa, result_full)
      
      # Print summary
      message(sprintf("\nPoverty rates (official methodology with adult equivalent scales):"))
      message(sprintf("  Original EPH:     %5.2f%%", result_original$Tasa_pobreza * 100))
      message(sprintf("  SIPA-adjusted:    %5.2f%%", result_sipa$Tasa_pobreza * 100))
      message(sprintf("  Fully Adjusted:   %5.2f%%", result_full$Tasa_pobreza * 100))
      
      key <- paste0(year, "_S", semester)
      results_list[[key]] <- semester_results
      
    }, error = function(e) {
      message("ERROR processing ", sem_label, ": ", e$message)
    })
  }
}

# Combine all results
if (length(results_list) > 0) {
  
  message(sprintf("\n=== Combining %d semester results ===", length(results_list)))
  
  results_df <- bind_rows(results_list)
  
  # Add percentage columns
  results_df <- results_df %>%
    mutate(
      poverty_rate_pct = Tasa_pobreza * 100,
      indigence_rate_pct = Tasa_indigencia * 100
    )
  
  # Save results
  output_file <- file.path(outdir, "poverty_rates_semesters_official_2016_2025.csv")
  readr::write_csv(results_df, output_file)
  message("\n=== SAVED RESULTS TO ", output_file, " ===\n")
  
  # Print summary table
  message("\n=== POVERTY RATE SUMMARY (ALL SEMESTERS) ===\n")
  
  summary_table <- results_df %>%
    select(year, semester, semester_label, scenario, poverty_rate_pct) %>%
    pivot_wider(names_from = scenario, values_from = poverty_rate_pct) %>%
    arrange(year, semester)
  
  message(sprintf("%-25s %12s %15s %17s %12s %12s",
                  "Semester", "Original", "SIPA-adj", "Full-adj", 
                  "Diff SIPA", "Diff Full"))
  message(paste(rep("-", 100), collapse = ""))
  
  for (i in seq_len(nrow(summary_table))) {
    diff_sipa <- summary_table$`SIPA-adjusted`[i] - summary_table$`Original EPH`[i]
    diff_full <- summary_table$`Fully Adjusted`[i] - summary_table$`Original EPH`[i]
    
    message(sprintf("%-25s %11.2f%% %14.2f%% %16.2f%% %10.2f pp %10.2f pp",
                    summary_table$semester_label[i],
                    summary_table$`Original EPH`[i],
                    summary_table$`SIPA-adjusted`[i],
                    summary_table$`Fully Adjusted`[i],
                    diff_sipa,
                    diff_full))
  }
  
  # Highlight key periods
  message("\n=== KEY PERIODS ===")
  
  s1_2025 <- summary_table %>% filter(year == 2025, semester == 1)
  if (nrow(s1_2025) > 0) {
    message(sprintf("\n2024 Q4 + 2025 Q1 (First semester 2025):"))
    message(sprintf("  Original EPH:     %5.2f%% (expected ~34.7%%)", s1_2025$`Original EPH`))
    message(sprintf("  SIPA-adjusted:    %5.2f%%", s1_2025$`SIPA-adjusted`))
    message(sprintf("  Fully Adjusted:   %5.2f%%", s1_2025$`Fully Adjusted`))
  }
  
  s2_2025 <- summary_table %>% filter(year == 2025, semester == 2)
  if (nrow(s2_2025) > 0) {
    message(sprintf("\n2025 Q1 + 2025 Q2 (Second semester 2025):"))
    message(sprintf("  Original EPH:     %5.2f%% (expected ~31.6%%)", s2_2025$`Original EPH`))
    message(sprintf("  SIPA-adjusted:    %5.2f%%", s2_2025$`SIPA-adjusted`))
    message(sprintf("  Fully Adjusted:   %5.2f%%", s2_2025$`Fully Adjusted`))
  }
  
  message("\n=== ANALYSIS COMPLETE ===")
  message("\nTo generate visualizations, run: Rscript plot_poverty_semesters_official.R")
  
} else {
  message("ERROR: No results to analyze!")
}
