#!/usr/bin/env Rscript
# =============================================================================
# Poverty Analysis - CEDLAS Adjustment Applied ONLY to Labor Income
# (Not to non-labor income like pensions, transfers, etc.)
# =============================================================================

library(eph)
library(dplyr)
library(tidyr)
library(readxl)
library(readr)

outdir <- "outputs"
datadir <- "data"

message("=== POVERTY ANALYSIS - LABOR-ONLY CEDLAS ADJUSTMENT ===")
message("Applying CEDLAS top-coding ONLY to labor income, NOT to non-labor income\n")

# Load poverty basket
basket <- get_poverty_lines(regional = TRUE)

# Load SIPA adjustments
sipa_eph <- read.csv(file.path(outdir, "sipa_eph_q2_comparison_yearly.csv"))
sipa_2022_ratio <- sipa_eph$ratio_net_to_eph[sipa_eph$year == 2022]
sipa_eph <- sipa_eph %>%
  mutate(sipa_adjustment = ratio_net_to_eph / sipa_2022_ratio) %>%
  select(year, sipa_adjustment)

# Load CEDLAS coefficients
cedlas_coef <- read_excel("coef_ajuste.xlsx", sheet = "coef_p", skip = 3)
names(cedlas_coef) <- c("percentile", "cedlas_coef")

# Helper function
load_quarter <- function(year, quarter) {
  cache_file <- file.path(datadir, paste0("eph_", year, "q", quarter, "_individual.rds"))
  if (!file.exists(cache_file)) return(NULL)
  base <- readRDS(cache_file)
  if ("CH05" %in% names(base)) base$CH05 <- as.character(base$CH05)
  base
}

# Calculate poverty for rolling semesters with labor-only adjustment
years <- 2016:2025
results_list <- list()

for (year in years) {
  for (semester in 1:4) {
    
    # Define quarters
    if (semester == 1) {
      year1 <- year - 1; q1 <- 4; year2 <- year; q2 <- 1
      sem_label <- paste0("S1 ", year, " (", year1, " Q4 + ", year, " Q1)")
    } else if (semester == 2) {
      year1 <- year; q1 <- 1; year2 <- year; q2 <- 2
      sem_label <- paste0("S2 ", year, " (Q1 + Q2)")
    } else if (semester == 3) {
      year1 <- year; q1 <- 2; year2 <- year; q2 <- 3
      sem_label <- paste0("S3 ", year, " (Q2 + Q3)")
    } else {
      year1 <- year; q1 <- 3; year2 <- year; q2 <- 4
      sem_label <- paste0("S4 ", year, " (Q3 + Q4)")
    }
    
    message("\n--- Processing ", sem_label, " ---")
    
    tryCatch({
      base_q1 <- load_quarter(year1, q1)
      base_q2 <- load_quarter(year2, q2)
      
      if (is.null(base_q1) || is.null(base_q2)) {
        message("Data not available, skipping...")
        next
      }
      
      # Get SIPA adjustment
      sipa_adj <- sipa_eph %>% filter(year == !!year2) %>% pull(sipa_adjustment)
      if (length(sipa_adj) == 0) sipa_adj <- 1.0
      
      # Helper function to apply labor-only adjustment
      apply_labor_only_adjustment <- function(base, sipa_adj, cedlas_coef) {
        
        # Separate labor and non-labor income at individual level
        # P21 = Labor income from main occupation
        # P47T = Total individual income
        # Non-labor = P47T - P21
        
        base <- base %>%
          mutate(
            P21_clean = ifelse(is.na(P21) | P21 < 0, 0, P21),
            P47T_clean = ifelse(is.na(P47T) | P47T < 0, 0, P47T),
            labor_income = P21_clean,
            non_labor_income = pmax(0, P47T_clean - P21_clean)
          )
        
        # Calculate percentiles based on IPCF (as before)
        base <- base %>%
          filter(!is.na(IPCF), !is.na(PONDIH), PONDIH > 0, IPCF >= 0) %>%
          arrange(IPCF) %>%
          mutate(
            cumsum_weight = cumsum(PONDIH),
            percentile = pmin(100, ceiling(cumsum_weight / sum(PONDIH) * 100))
          )
        
        # Add CEDLAS coefficients
        base <- base %>%
          left_join(cedlas_coef, by = "percentile") %>%
          mutate(cedlas_coef = ifelse(is.na(cedlas_coef), 1.0, cedlas_coef))
        
        # Calculate household-level average CEDLAS coefficient
        base <- base %>%
          group_by(CODUSU, NRO_HOGAR) %>%
          mutate(cedlas_avg = weighted.mean(cedlas_coef, PONDIH, na.rm = TRUE)) %>%
          ungroup() %>%
          mutate(
            cedlas_avg = ifelse(is.na(cedlas_avg), 1.0, cedlas_avg),
            # Apply SIPA × CEDLAS ONLY to labor income
            labor_income_adj = labor_income * sipa_adj * cedlas_avg,
            # Apply ONLY SIPA to non-labor income (NO CEDLAS)
            non_labor_income_adj = non_labor_income * sipa_adj,
            # Reconstruct total individual income
            P47T_new = labor_income_adj + non_labor_income_adj
          )
        
        # Aggregate to household level to get new ITF
        hh_totals <- base %>%
          group_by(CODUSU, NRO_HOGAR) %>%
          summarise(ITF_new = sum(P47T_new, na.rm = TRUE), .groups = 'drop')
        
        # Merge back - use the original base with all rows
        base_with_new_itf <- base %>%
          left_join(hh_totals, by = c("CODUSU", "NRO_HOGAR")) %>%
          mutate(ITF = ifelse(!is.na(ITF_new), ITF_new, ITF))
        
        return(base_with_new_itf)
      }
      
      # Apply to both quarters
      base_q1_adj <- apply_labor_only_adjustment(base_q1, sipa_adj, cedlas_coef)
      base_q2_adj <- apply_labor_only_adjustment(base_q2, sipa_adj, cedlas_coef)
      
      # Calculate poverty for labor-only adjusted
      pov_q1 <- calculate_poverty(base_q1_adj, basket, print_summary = FALSE)
      rate_q1 <- pov_q1 %>%
        summarise(Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH, na.rm = TRUE),
                  Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH, na.rm = TRUE))
      
      pov_q2 <- calculate_poverty(base_q2_adj, basket, print_summary = FALSE)
      rate_q2 <- pov_q2 %>%
        summarise(Tasa_pobreza = weighted.mean(situacion %in% c("pobre", "indigente"), PONDIH, na.rm = TRUE),
                  Tasa_indigencia = weighted.mean(situacion == "indigente", PONDIH, na.rm = TRUE))
      
      # Semester average
      rate_semester <- tibble(
        Tasa_pobreza = mean(c(rate_q1$Tasa_pobreza, rate_q2$Tasa_pobreza)),
        Tasa_indigencia = mean(c(rate_q1$Tasa_indigencia, rate_q2$Tasa_indigencia))
      )
      
      message(sprintf("Poverty (Labor-only CEDLAS): %.2f%%", rate_semester$Tasa_pobreza * 100))
      
      # Store result
      result <- tibble(
        year = year,
        semester = semester,
        semester_label = sem_label,
        scenario = "Labor-only CEDLAS",
        Tasa_pobreza = rate_semester$Tasa_pobreza,
        Tasa_indigencia = rate_semester$Tasa_indigencia
      )
      
      key <- paste0(year, "_S", semester)
      results_list[[key]] <- result
      
    }, error = function(e) {
      message("ERROR: ", e$message)
    })
  }
}

# Combine and save
if (length(results_list) > 0) {
  results_df <- bind_rows(results_list) %>%
    mutate(
      poverty_rate_pct = Tasa_pobreza * 100,
      indigence_rate_pct = Tasa_indigencia * 100
    )
  
  output_file <- file.path(outdir, "poverty_rates_semesters_labor_only_cedlas.csv")
  write_csv(results_df, output_file)
  
  message("\n\n=== SAVED: ", output_file, " ===\n")
  
  # Summary
  message("=== RECENT PERIODS (Labor-only CEDLAS) ===\n")
  recent <- results_df %>%
    filter(year >= 2024) %>%
    arrange(year, semester)
  
  for (i in 1:nrow(recent)) {
    message(sprintf("%s: %.2f%%", recent$semester_label[i], recent$poverty_rate_pct[i]))
  }
  
} else {
  message("ERROR: No results!")
}

message("\n=== COMPLETE ===")
