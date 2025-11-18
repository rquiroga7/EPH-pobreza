#!/usr/bin/env Rscript
# =============================================================================
# Calculate Poverty with Three Baskets and Subdeclaration Adjustment
# 
# This script calculates poverty rates using:
# 1. INDEC basket (official)
# 2. ENGHO 2004 basket (reconstructed - validation)
# 3. ENGHO 2017 basket (alternative with 2017-2018 patterns)
#
# For each basket, calculates poverty:
# - WITHOUT adjustment (raw EPH data)
# - WITH adjustment (CEDLAS+SIPA subdeclaration correction)
#
# Total: 6 poverty estimates per period
# =============================================================================

library(dplyr)
library(tidyr)
library(eph)
library(readr)
library(readxl)

message("=== POVERTY CALCULATION WITH THREE BASKETS ===\n")

# =============================================================================
# STEP 1: Load the three baskets
# =============================================================================

message("STEP 1: Loading baskets...\n")

basket_indec <- readRDS("data/basket_indec.rds")
basket_engho2004 <- readRDS("data/basket_engho2004.rds")
basket_engho2017 <- readRDS("data/basket_engho2017.rds")

message("✓ Loaded 3 baskets:")
message("  - INDEC: ", nrow(basket_indec), " observations")
message("  - ENGHO 2004: ", nrow(basket_engho2004), " observations")
message("  - ENGHO 2017: ", nrow(basket_engho2017), " observations\n")

# Quick comparison of basket levels (2025.1, GBA)
comparison <- data.frame(
  basket = c("INDEC", "ENGHO 2004", "ENGHO 2017"),
  CBA = c(
    basket_indec$CBA[basket_indec$region == "GBA" & basket_indec$periodo == "2025.1"],
    basket_engho2004$CBA[basket_engho2004$region == "GBA" & basket_engho2004$periodo == "2025.1"],
    basket_engho2017$CBA[basket_engho2017$region == "GBA" & basket_engho2017$periodo == "2025.1"]
  ),
  CBT = c(
    basket_indec$CBT[basket_indec$region == "GBA" & basket_indec$periodo == "2025.1"],
    basket_engho2004$CBT[basket_engho2004$region == "GBA" & basket_engho2004$periodo == "2025.1"],
    basket_engho2017$CBT[basket_engho2017$region == "GBA" & basket_engho2017$periodo == "2025.1"]
  )
)

message("Basket comparison (2025.1, GBA):")
print(comparison)
message("")

# =============================================================================
# STEP 2: Load EPH microdata for recent periods
# =============================================================================

message("STEP 2: Loading EPH microdata...\n")

# Analyze from 2017.1 onwards (when ENGHO baskets are available) through 2025.2
# This gives us 8+ years of data for comparison
periods <- c(
  "2017.1", "2017.2", "2017.3", "2017.4",
  "2018.1", "2018.2", "2018.3", "2018.4",
  "2019.1", "2019.2", "2019.3", "2019.4",
  "2020.1", "2020.2", "2020.3", "2020.4",
  "2021.1", "2021.2", "2021.3", "2021.4",
  "2022.1", "2022.2", "2022.3", "2022.4",
  "2023.1", "2023.2", "2023.3", "2023.4",
  "2024.1", "2024.2", "2024.3", "2024.4",
  "2025.1", "2025.2"
)

# Function to load EPH (check data folder first, then download)
download_eph_safe <- function(year, trimester) {
  # Check if data exists in data folder first (try both naming conventions)
  rds_file1 <- paste0("data/eph_", year, "q", trimester, "_individual.rds")
  rds_file2 <- paste0("data/eph_", year, "_q", trimester, "_individual.rds")
  
  if (file.exists(rds_file1)) {
    message("  ✓ ", year, " Q", trimester, " (loaded from ", rds_file1, ")")
    return(readRDS(rds_file1))
  }
  
  if (file.exists(rds_file2)) {
    message("  ✓ ", year, " Q", trimester, " (loaded from ", rds_file2, ")")
    return(readRDS(rds_file2))
  }
  
  # If not found, download
  tryCatch({
    df <- get_microdata(year = year, trimester = trimester, type = "individual")
    if (nrow(df) > 0) {
      message("  ✓ ", year, " Q", trimester, " (downloaded)")
      return(df)
    } else {
      message("  ✗ ", year, " Q", trimester, " (no data)")
      return(NULL)
    }
  }, error = function(e) {
    message("  ✗ ", year, " Q", trimester, " (error: ", e$message, ")")
    return(NULL)
  })
}

# Download data
eph_list <- list()
for (periodo in periods) {
  parts <- strsplit(periodo, "\\.")[[1]]
  year <- as.integer(parts[1])
  quarter <- as.integer(parts[2])
  
  eph_list[[periodo]] <- download_eph_safe(year, quarter)
}

# Filter out NULLs
eph_list <- Filter(Negate(is.null), eph_list)

message("\n✓ Loaded ", length(eph_list), " EPH periods\n")

# =============================================================================
# STEP 3: Load SIPA subdeclaration adjustment factors
# =============================================================================

message("STEP 3: Loading SIPA subdeclaration factors...\n")

# Load SIPA/EPH ratios (same as analyze_poverty_with_adjustments.R)
if (file.exists("outputs/sipa_eph_q2_comparison_yearly.csv")) {
  sipa_eph <- read.csv("outputs/sipa_eph_q2_comparison_yearly.csv")
  
  # Normalize to 2022 = 1.0 (CEDLAS coefficients already capture 2022 under-reporting)
  sipa_2022_ratio <- sipa_eph$ratio_net_to_eph[sipa_eph$year == 2022]
  
  sipa_eph <- sipa_eph %>%
    mutate(sipa_adjustment = ratio_net_to_eph / sipa_2022_ratio) %>%
    select(year, sipa_adjustment)
  
  message("✓ Loaded SIPA adjustments (normalized to 2022 = 1.0)")
  message("  Years available: ", paste(sipa_eph$year, collapse = ", "))
  has_sipa <- TRUE
} else {
  message("⚠ SIPA adjustment file not found: outputs/sipa_eph_q2_comparison_yearly.csv")
  message("  Will only calculate poverty without adjustment\n")
  has_sipa <- FALSE
  sipa_eph <- NULL
}

# Load CEDLAS percentile coefficients
if (has_sipa && file.exists("coef_ajuste.xlsx")) {
  cedlas_coef <- read_excel("coef_ajuste.xlsx", sheet = "coef_p", skip = 3)
  names(cedlas_coef) <- c("percentile", "cedlas_coef")
  message("✓ Loaded CEDLAS percentile coefficients (100 percentiles)\n")
  has_cedlas <- TRUE
} else if (has_sipa) {
  message("⚠ CEDLAS coefficient file not found: coef_ajuste.xlsx")
  message("  Will only apply SIPA adjustment (no CEDLAS)\n")
  has_cedlas <- FALSE
  cedlas_coef <- NULL
} else {
  has_cedlas <- FALSE
  cedlas_coef <- NULL
}

# =============================================================================
# STEP 4: Function to calculate poverty with a given basket
# =============================================================================

calculate_poverty_with_basket <- function(eph_data, basket, basket_name, 
                                         adjust = FALSE, sipa_eph = NULL, 
                                         cedlas_coef = NULL) {
  
  year <- unique(eph_data$ANO4)[1]
  trimestre <- unique(eph_data$TRIMESTRE)[1]
  periodo <- paste0(year, ".", trimestre)
  
  if (!adjust) {
    # Original EPH data - no adjustment
    pov <- calculate_poverty(eph_data, basket = basket, print_summary = FALSE)
    
    # Identify weight variable
    weight_var <- if ("PONDIH" %in% names(pov)) "PONDIH" else "PONDERA"
    
    summary <- pov %>%
      summarise(
        periodo = periodo,
        basket = basket_name,
        adjusted = FALSE,
        n_obs = n(),
        poverty_rate = weighted.mean(situacion %in% c("pobre", "indigente"), 
                                    .data[[weight_var]], na.rm = TRUE) * 100,
        indigence_rate = weighted.mean(situacion == "indigente", 
                                      .data[[weight_var]], na.rm = TRUE) * 100,
        .groups = "drop"
      )
    
    return(summary)
    
  } else {
    # Adjusted data - apply SIPA and CEDLAS
    
    # Get SIPA adjustment
    sipa_adj <- sipa_eph %>% filter(year == !!year) %>% pull(sipa_adjustment)
    if (length(sipa_adj) == 0) {
      message("  WARNING: No SIPA adjustment for ", year, ", using 1.0")
      sipa_adj <- 1.0
    }
    
    # Identify weight variable
    weight_var <- if ("PONDIH" %in% names(eph_data)) "PONDIH" else "PONDERA"

    # 1) SIPA-only: apply household-level ITF * sipa_adj and use calculate_poverty()
    base_sipa <- eph_data %>% mutate(ITF = ITF * sipa_adj)
    pov_data_sipa <- calculate_poverty(base_sipa, basket, print_summary = FALSE)
    rate_sipa <- pov_data_sipa %>%
      summarise(
        periodo = periodo,
        basket = basket_name,
        adjusted = TRUE,
        n_obs = n(),
        poverty_rate = weighted.mean(situacion %in% c("pobre", "indigente"), .data[[weight_var]], na.rm = TRUE) * 100,
        indigence_rate = weighted.mean(situacion == "indigente", .data[[weight_var]], na.rm = TRUE) * 100,
        .groups = "drop"
      )

    # 2) Full adjustment: SIPA × CEDLAS
    # Compute percentiles only on valid IPCF subset, then join percentiles to full base
    pct_table <- eph_data %>%
      filter(!is.na(IPCF), !is.na(.data[[weight_var]]), .data[[weight_var]] > 0, IPCF >= 0) %>%
      arrange(IPCF) %>%
      mutate(cumsum_weight = cumsum(.data[[weight_var]]),
             percentile = pmin(100, ceiling(cumsum_weight / sum(.data[[weight_var]]) * 100))) %>%
      select(CODUSU, NRO_HOGAR, COMPONENTE, percentile)

    base_full <- eph_data %>%
      left_join(pct_table, by = c("CODUSU", "NRO_HOGAR", "COMPONENTE")) %>%
      left_join(cedlas_coef, by = "percentile") %>%
      mutate(cedlas_coef = ifelse(is.na(cedlas_coef), 1.0, cedlas_coef)) %>%
      group_by(CODUSU, NRO_HOGAR) %>%
      mutate(cedlas_avg = weighted.mean(cedlas_coef, .data[[weight_var]], na.rm = TRUE)) %>%
      ungroup() %>%
      mutate(cedlas_avg = ifelse(is.na(cedlas_avg), 1.0, cedlas_avg),
             ITF = ITF * sipa_adj * cedlas_avg)

    pov_data_full <- calculate_poverty(base_full, basket, print_summary = FALSE)
    rate_full <- pov_data_full %>%
      summarise(
        periodo = periodo,
        basket = basket_name,
        adjusted = TRUE,
        n_obs = n(),
        poverty_rate = weighted.mean(situacion %in% c("pobre", "indigente"), .data[[weight_var]], na.rm = TRUE) * 100,
        indigence_rate = weighted.mean(situacion == "indigente", .data[[weight_var]], na.rm = TRUE) * 100,
        .groups = "drop"
      )

    # Return the fully adjusted (SIPA × CEDLAS) result to match prior behavior
    return(rate_full)
  }
}

# =============================================================================
# STEP 5: Calculate poverty for all combinations
# =============================================================================

message("STEP 4: Calculating poverty rates...\n")

all_results <- list()
counter <- 1

for (periodo in names(eph_list)) {
  eph_data <- eph_list[[periodo]]
  
  message("Processing ", periodo, "...")
  
  # INDEC basket
  message("  - INDEC (no adjustment)...")
  all_results[[counter]] <- calculate_poverty_with_basket(
    eph_data, basket_indec, "INDEC", adjust = FALSE
  )
  counter <- counter + 1
  
  if (has_sipa) {
    message("  - INDEC (with SIPA+CEDLAS adjustment)...")
    all_results[[counter]] <- calculate_poverty_with_basket(
      eph_data, basket_indec, "INDEC", 
      adjust = TRUE, sipa_eph = sipa_eph, cedlas_coef = cedlas_coef
    )
    counter <- counter + 1
  }
  
  # ENGHO 2004 basket
  message("  - ENGHO 2004 (no adjustment)...")
  all_results[[counter]] <- calculate_poverty_with_basket(
    eph_data, basket_engho2004, "ENGHO 2004", adjust = FALSE
  )
  counter <- counter + 1
  
  if (has_sipa) {
    message("  - ENGHO 2004 (with SIPA+CEDLAS adjustment)...")
    all_results[[counter]] <- calculate_poverty_with_basket(
      eph_data, basket_engho2004, "ENGHO 2004", 
      adjust = TRUE, sipa_eph = sipa_eph, cedlas_coef = cedlas_coef
    )
    counter <- counter + 1
  }
  
  # ENGHO 2017 basket
  message("  - ENGHO 2017 (no adjustment)...")
  all_results[[counter]] <- calculate_poverty_with_basket(
    eph_data, basket_engho2017, "ENGHO 2017", adjust = FALSE
  )
  counter <- counter + 1
  
  if (has_sipa) {
    message("  - ENGHO 2017 (with SIPA+CEDLAS adjustment)...")
    all_results[[counter]] <- calculate_poverty_with_basket(
      eph_data, basket_engho2017, "ENGHO 2017", 
      adjust = TRUE, sipa_eph = sipa_eph, cedlas_coef = cedlas_coef
    )
    counter <- counter + 1
  }
  
  message("")
}

# Combine results
poverty_comparison <- bind_rows(all_results)

message("✓ Calculated poverty for ", nrow(poverty_comparison), " scenarios\n")

# =============================================================================
# STEP 6: Display and save results
# =============================================================================

message("STEP 5: Displaying results...\n")

# Reshape for comparison
poverty_wide <- poverty_comparison %>%
  mutate(
    scenario = paste0(basket, ifelse(adjusted, " (Adj)", " (Raw)"))
  ) %>%
  select(periodo, scenario, poverty_rate, indigence_rate) %>%
  arrange(periodo, scenario)

cat("\n=== POVERTY RATES BY BASKET AND ADJUSTMENT METHOD ===\n\n")
print(poverty_wide, n = Inf)

# Summary statistics
cat("\n\n=== AVERAGE POVERTY RATES (across all periods) ===\n\n")
summary_stats <- poverty_comparison %>%
  group_by(basket, adjusted) %>%
  summarise(
    n_periods = n(),
    mean_poverty = mean(poverty_rate, na.rm = TRUE),
    sd_poverty = sd(poverty_rate, na.rm = TRUE),
    min_poverty = min(poverty_rate, na.rm = TRUE),
    max_poverty = max(poverty_rate, na.rm = TRUE),
    mean_indigence = mean(indigence_rate, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  arrange(basket, adjusted)

print(summary_stats)

# Impact of basket choice
cat("\n\n=== IMPACT OF BASKET CHOICE (2025.1) ===\n\n")
impact_2025 <- poverty_comparison %>%
  filter(periodo == "2025.1") %>%
  select(basket, adjusted, poverty_rate, indigence_rate) %>%
  arrange(adjusted, basket)

if (nrow(impact_2025) > 0) {
  print(impact_2025)
  
  # Calculate differences
  if (has_sipa) {
    cat("\n\nDifferences (ENGHO 2017 vs INDEC, 2025.1):\n")
    raw_indec <- impact_2025$poverty_rate[impact_2025$basket == "INDEC" & !impact_2025$adjusted]
    raw_2017 <- impact_2025$poverty_rate[impact_2025$basket == "ENGHO 2017" & !impact_2025$adjusted]
    adj_indec <- impact_2025$poverty_rate[impact_2025$basket == "INDEC" & impact_2025$adjusted]
    adj_2017 <- impact_2025$poverty_rate[impact_2025$basket == "ENGHO 2017" & impact_2025$adjusted]
    
    if (length(raw_indec) > 0 && length(raw_2017) > 0) {
      cat(sprintf("  Raw data: %.1f%% → %.1f%% (+%.1f pp)\n", 
                  raw_indec, raw_2017, raw_2017 - raw_indec))
    }
    if (length(adj_indec) > 0 && length(adj_2017) > 0) {
      cat(sprintf("  Adjusted: %.1f%% → %.1f%% (+%.1f pp)\n", 
                  adj_indec, adj_2017, adj_2017 - adj_indec))
    }
  }
}

# =============================================================================
# STEP 7: Save results
# =============================================================================

message("\n\nSTEP 6: Saving results...\n")

saveRDS(poverty_comparison, "data/poverty_three_baskets_comparison.rds")
write_csv(poverty_comparison, "data/poverty_three_baskets_comparison.csv")

message("✓ Saved results to:")
message("  - data/poverty_three_baskets_comparison.rds")
message("  - data/poverty_three_baskets_comparison.csv")

# Create a visualization-ready format
poverty_plot_data <- poverty_comparison %>%
  mutate(
    method = ifelse(adjusted, "With SIPA adjustment", "Raw EPH data"),
    basket_label = factor(basket, 
                         levels = c("INDEC", "ENGHO 2004", "ENGHO 2017"),
                         labels = c("INDEC\n(official)", 
                                   "ENGHO 2004\n(reconstructed)", 
                                   "ENGHO 2017\n(alternative)"))
  )

saveRDS(poverty_plot_data, "data/poverty_plot_data.rds")

# =============================================================================
# Summary
# =============================================================================

cat("\n\n=== ANALYSIS COMPLETE ===\n\n")

cat("Key findings:\n\n")

# Find basket with highest and lowest poverty
avg_by_basket <- poverty_comparison %>%
  filter(!adjusted) %>%  # Compare raw data
  group_by(basket) %>%
  summarise(avg_pov = mean(poverty_rate), .groups = "drop") %>%
  arrange(desc(avg_pov))

if (nrow(avg_by_basket) >= 2) {
  highest <- avg_by_basket$basket[1]
  lowest <- avg_by_basket$basket[nrow(avg_by_basket)]
  diff <- avg_by_basket$avg_pov[1] - avg_by_basket$avg_pov[nrow(avg_by_basket)]
  
  cat(sprintf("1. Basket choice impact: %s shows %.1f pp higher poverty than %s (avg)\n",
              highest, diff, lowest))
}

# Impact of adjustment
if (has_sipa && nrow(poverty_comparison %>% filter(adjusted)) > 0) {
  adj_impact <- poverty_comparison %>%
    select(periodo, basket, adjusted, poverty_rate) %>%
    pivot_wider(names_from = adjusted, values_from = poverty_rate, 
                names_prefix = "adj_") %>%
    mutate(diff = adj_TRUE - adj_FALSE) %>%
    summarise(mean_diff = mean(diff, na.rm = TRUE))
  
  cat(sprintf("2. SIPA adjustment impact: %.1f pp average change in poverty rate\n", 
              adj_impact$mean_diff))
}

cat("\n3. Comparison files:\n")
cat("   - Full results: data/poverty_three_baskets_comparison.csv\n")
cat("   - Plot data: data/poverty_plot_data.rds\n")

cat("\nNext steps:\n")
cat("1. Compare trends over time for each basket\n")
cat("2. Analyze regional differences (if available)\n")
cat("3. Create visualizations showing basket sensitivity\n")
cat("4. Document methodological choices and their impact\n")

message("\n✓ Script complete!")
