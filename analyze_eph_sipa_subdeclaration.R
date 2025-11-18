#!/usr/bin/env Rscript
# =============================================================================
# EPH vs SIPA Income Comparison: Estimating Under-Declaration
# =============================================================================
# This script compares EPH (household survey) income data with SIPA 
# (administrative payroll data) to estimate income under-declaration rates.
#
# NOTE: This script requires SIPA data BY DECILE, which is not publicly available.
#
# For aggregate EPH vs SIPA comparison using REAL DATA, use instead:
#   load_and_compare_sipa_eph.R
#
# That script:
# - Uses actual SIPA Excel file: nacional_serie_remuneraciones_mensual_5.xlsx
# - Compares aggregate means (not by decile)
# - Successfully replicates published research (Equilibra study within ±4pp)
#
# SIPA Data Source:
# -----------------
# https://www.argentina.gob.ar/sites/default/files/nacional_serie_remuneraciones_mensual_5.xlsx
# =============================================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)
library(scales)
library(eph)

# Output directory
outdir <- "outputs"
if (!dir.exists(outdir)) dir.create(outdir, recursive = TRUE)

# =============================================================================
# STEP 1: Load EPH Data (2015-2025, Q2)
# =============================================================================

message("\n=== LOADING EPH DATA (2015-2025 Q2) ===\n")

years <- 2015:2025
eph_income_data <- list()

for (year in years) {
  message(sprintf("--- Processing %d Q2 ---", year))
  
  # Try to load cached data first
  cache_file <- file.path(outdir, sprintf("eph_%dq2_individual.rds", year))
  
  if (file.exists(cache_file)) {
    message(sprintf("Loading cached data from %s", cache_file))
    eph_data <- readRDS(cache_file)
  } else {
    message(sprintf("Downloading EPH data for %d Q2...", year))
    eph_data <- tryCatch({
      eph::get_microdata(year = year, trimester = 2, type = 'individual')
    }, error = function(e) {
      message(sprintf("Error downloading %d Q2: %s", year, e$message))
      return(NULL)
    })
    
    if (!is.null(eph_data)) {
      saveRDS(eph_data, cache_file)
      message(sprintf("Cached data to %s", cache_file))
    }
  }
  
  if (is.null(eph_data)) next
  
  # Select weight variable based on availability
  # PONDIH is preferred for income analysis but not available in 2015
  if ("PONDIH" %in% names(eph_data)) {
    weight_var <- "PONDIH"
  } else if ("PONDERA" %in% names(eph_data)) {
    weight_var <- "PONDERA"
  } else {
    message("ERROR: No weight variable found")
    next
  }
  
  income_var <- "P47T"  # Individual labor income
  message(sprintf("Using weight: %s, income: %s", weight_var, income_var))
  
  # Filter to FORMAL PRIVATE SECTOR workers only (to match SIPA coverage)
  # SIPA only covers PRIVATE sector formal workers with social security contributions
  eph_employed <- eph_data %>%
    filter(ESTADO == 1) %>%  # Employed
    filter(CAT_OCUP == 3) %>%  # Asalariados (wage earners, not self-employed)
    filter(PP07H == 1) %>%  # Has descuento jubilatorio (pension deduction = formal)
    filter(PP04A == 2) %>%  # Private sector only (1=estatal/public, 2=privada/private, 3=otro/other)
    filter(!is.na(!!sym(income_var))) %>%
    filter(!!sym(income_var) > 0) %>%
    filter(!is.na(!!sym(weight_var))) %>%
    filter(!!sym(weight_var) > 0)
  
  total_pop <- sum(eph_employed[[weight_var]], na.rm = TRUE)
  message(sprintf("Formal private sector workers (CAT_OCUP=3, PP07H=1, PP04A=2): %s", 
                  format(round(total_pop), big.mark = ",")))
  
  # Sort by income and calculate deciles using cumulative population
  eph_sorted <- eph_employed %>%
    arrange(!!sym(income_var)) %>%
    mutate(cum_pop = cumsum(!!sym(weight_var)),
           cum_pct = cum_pop / total_pop * 100)
  
  # Assign deciles based on cumulative population
  eph_sorted <- eph_sorted %>%
    mutate(decile = case_when(
      cum_pct <= 10 ~ 1,
      cum_pct <= 20 ~ 2,
      cum_pct <= 30 ~ 3,
      cum_pct <= 40 ~ 4,
      cum_pct <= 50 ~ 5,
      cum_pct <= 60 ~ 6,
      cum_pct <= 70 ~ 7,
      cum_pct <= 80 ~ 8,
      cum_pct <= 90 ~ 9,
      TRUE ~ 10
    ))
  
  # Calculate statistics by decile
  decile_stats <- eph_sorted %>%
    group_by(decile) %>%
    summarise(
      population = sum(!!sym(weight_var), na.rm = TRUE),
      # Use sum-based calculation to avoid integer overflow
      mean_income = sum(as.numeric(!!sym(income_var)) * as.numeric(!!sym(weight_var)), na.rm = TRUE) / 
                    sum(as.numeric(!!sym(weight_var)), na.rm = TRUE),
      median_income = Hmisc::wtd.quantile(!!sym(income_var), 
                                          weights = !!sym(weight_var), 
                                          probs = 0.5, na.rm = TRUE),
      .groups = 'drop'
    ) %>%
    mutate(year = year,
           source = "EPH",
           income_type = "P47T (Labor Income - Declared)")
  
  eph_income_data[[as.character(year)]] <- decile_stats
  
  message(sprintf("EPH - Mean income D1: %s, D10: %s\n", 
                  format(round(decile_stats$mean_income[1]), big.mark = ","),
                  format(round(decile_stats$mean_income[10]), big.mark = ",")))
}

# Combine all years
eph_all_years <- bind_rows(eph_income_data)

# Save EPH results
write_csv(eph_all_years, file.path(outdir, "eph_labor_income_by_decile_2015_2025.csv"))
message("\n=== SAVED EPH DATA ===\n")

# =============================================================================
# STEP 2: Load or Input SIPA Data
# =============================================================================

message("\n=== LOADING SIPA DATA ===\n")

# Check if user has SIPA data file
sipa_file <- file.path(outdir, "sipa_salary_data.csv")

if (file.exists(sipa_file)) {
  message(sprintf("Loading SIPA data from %s", sipa_file))
  sipa_data <- read_csv(sipa_file, show_col_types = FALSE)
  
} else {
  message("\n!!! SIPA DATA NOT FOUND !!!")
  message("\nTo complete this analysis, you need SIPA salary data by decile.")
  message("\nRecommended approach:")
  message("1. For aggregate comparison: Use load_and_compare_sipa_eph.R")
  message("   - This uses real SIPA Excel file: nacional_serie_remuneraciones_mensual_5.xlsx")
  message("   - Provides year-by-year EPH vs SIPA comparison")
  message("   - Successfully replicates published research (Equilibra study)")
  message("\n2. For decile-level comparison:")
  message("   - SIPA salary distribution by decile is NOT publicly available")
  message("   - Would require special request from OEDE or INDEC")
  message("   - Contact: ces@indec.gob.ar for research access")
  message("\nCannot proceed without SIPA decile data. Exiting...\n")
  
  stop("SIPA decile data file not found. Use load_and_compare_sipa_eph.R for aggregate analysis with real data.")
}

# =============================================================================
# STEP 3: Convert SIPA Gross to Net (83% factor)
# =============================================================================

message("\n=== CONVERTING SIPA GROSS TO NET SALARY ===\n")

sipa_data <- sipa_data %>%
  mutate(
    mean_net_salary = mean_gross_salary * 0.83,
    income_type = "Net Salary (SIPA, estimated 83%)"
  )

message("Applied 83% net salary factor (accounting for taxes and contributions)")

# =============================================================================
# STEP 4: Compare EPH vs SIPA and Calculate Under-Declaration
# =============================================================================

message("\n=== CALCULATING UNDER-DECLARATION RATES ===\n")

# Join EPH and SIPA data
comparison <- eph_all_years %>%
  select(year, decile, mean_eph = mean_income, population) %>%
  left_join(
    sipa_data %>% select(year, decile, mean_sipa_net = mean_net_salary),
    by = c("year", "decile")
  ) %>%
  mutate(
    # Under-declaration rate
    subdeclaration_pct = (1 - mean_eph / mean_sipa_net) * 100,
    
    # Absolute gap
    income_gap = mean_sipa_net - mean_eph,
    
    # Ratio
    sipa_to_eph_ratio = mean_sipa_net / mean_eph
  )

# Save comparison results
write_csv(comparison, file.path(outdir, "eph_sipa_subdeclaration_analysis.csv"))
message("\n=== SAVED COMPARISON RESULTS ===\n")

# Print summary by year
summary_by_year <- comparison %>%
  group_by(year) %>%
  summarise(
    mean_subdeclaration = mean(subdeclaration_pct, na.rm = TRUE),
    median_subdeclaration = median(subdeclaration_pct, na.rm = TRUE),
    min_subdeclaration = min(subdeclaration_pct, na.rm = TRUE),
    max_subdeclaration = max(subdeclaration_pct, na.rm = TRUE),
    .groups = 'drop'
  )

message("\n=== UNDER-DECLARATION SUMMARY BY YEAR ===\n")
print(summary_by_year, n = Inf)

# =============================================================================
# STEP 5: Visualizations
# =============================================================================

message("\n=== CREATING VISUALIZATIONS ===\n")

# Plot 1: Under-declaration rate by decile over time
p1 <- ggplot(comparison, aes(x = year, y = subdeclaration_pct, 
                              color = factor(decile), group = decile)) +
  geom_line(linewidth = 1.2) +
  geom_point(size = 2) +
  scale_color_viridis_d(option = "turbo", name = "Decile") +
  scale_x_continuous(breaks = 2015:2025) +
  labs(
    title = "Income Under-Declaration Rate in EPH vs SIPA (2015-2025)",
    subtitle = "Percentage difference between SIPA net salary (83% of gross) and EPH declared labor income (P47T)",
    x = "Year",
    y = "Under-Declaration Rate (%)",
    caption = "Source: EPH (INDEC) and SIPA (OEDE). SIPA net salary estimated as 83% of gross."
  ) +
  theme_minimal() +
  theme(
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA),
    plot.title = element_text(size = 16, face = "bold"),
    plot.subtitle = element_text(size = 11, margin = margin(b = 15)),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 10),
    axis.text.y = element_text(size = 10),
    axis.title = element_text(size = 12, face = "bold"),
    legend.position = "right",
    legend.background = element_rect(fill = "white", color = NA),
    legend.title = element_text(face = "bold"),
    panel.grid.minor = element_blank(),
    plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
  )

ggsave(file.path(outdir, "subdeclaration_rate_by_decile_2015_2025.png"),
       p1, width = 14, height = 8, dpi = 300, bg = "white")
message("Saved: subdeclaration_rate_by_decile_2015_2025.png")

# Plot 2: Heatmap of under-declaration by year and decile
p2 <- ggplot(comparison, aes(x = factor(year), y = factor(decile), 
                              fill = subdeclaration_pct)) +
  geom_tile(color = "white", linewidth = 0.5) +
  geom_text(aes(label = sprintf("%.1f%%", subdeclaration_pct)), 
            color = "white", size = 3, fontface = "bold") +
  scale_fill_gradient2(
    low = "#2166ac", mid = "#f7f7f7", high = "#b2182b",
    midpoint = 20, name = "Under-\nDeclaration\n(%)",
    limits = c(0, NA)
  ) +
  labs(
    title = "Income Under-Declaration Heatmap: EPH vs SIPA (2015-2025)",
    subtitle = "Higher values indicate more under-reporting in EPH relative to SIPA administrative data",
    x = "Year",
    y = "Income Decile",
    caption = "Source: EPH (INDEC) and SIPA (OEDE). SIPA net salary estimated as 83% of gross."
  ) +
  theme_minimal() +
  theme(
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA),
    plot.title = element_text(size = 16, face = "bold"),
    plot.subtitle = element_text(size = 11, margin = margin(b = 15)),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 10),
    axis.text.y = element_text(size = 10),
    axis.title = element_text(size = 12, face = "bold"),
    legend.position = "right",
    legend.background = element_rect(fill = "white", color = NA),
    legend.title = element_text(face = "bold", size = 10),
    panel.grid = element_blank(),
    plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
  )

ggsave(file.path(outdir, "subdeclaration_heatmap_2015_2025.png"),
       p2, width = 12, height = 8, dpi = 300, bg = "white")
message("Saved: subdeclaration_heatmap_2015_2025.png")

# Plot 3: Average under-declaration by year
p3 <- ggplot(summary_by_year, aes(x = year, y = mean_subdeclaration)) +
  geom_line(linewidth = 1.5, color = "#d62728") +
  geom_point(size = 3, color = "#d62728") +
  geom_ribbon(aes(ymin = min_subdeclaration, ymax = max_subdeclaration),
              alpha = 0.2, fill = "#d62728") +
  scale_x_continuous(breaks = 2015:2025) +
  labs(
    title = "Average Income Under-Declaration Rate: EPH vs SIPA (2015-2025)",
    subtitle = "Mean across all deciles with min-max range shaded",
    x = "Year",
    y = "Average Under-Declaration Rate (%)",
    caption = "Source: EPH (INDEC) and SIPA (OEDE). SIPA net salary estimated as 83% of gross."
  ) +
  theme_minimal() +
  theme(
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA),
    plot.title = element_text(size = 16, face = "bold"),
    plot.subtitle = element_text(size = 11, margin = margin(b = 15)),
    axis.text.x = element_text(size = 10),
    axis.text.y = element_text(size = 10),
    axis.title = element_text(size = 12, face = "bold"),
    panel.grid.minor = element_blank(),
    plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
  )

ggsave(file.path(outdir, "subdeclaration_average_2015_2025.png"),
       p3, width = 12, height = 7, dpi = 300, bg = "white")
message("Saved: subdeclaration_average_2015_2025.png")

# Plot 4: Comparison of EPH vs SIPA income levels
comparison_long <- comparison %>%
  select(year, decile, EPH = mean_eph, `SIPA (Net)` = mean_sipa_net) %>%
  pivot_longer(cols = c(EPH, `SIPA (Net)`), 
               names_to = "source", values_to = "mean_income")

p4 <- ggplot(comparison_long %>% filter(year %in% c(2015, 2020, 2025)), 
             aes(x = factor(decile), y = mean_income, fill = source)) +
  geom_bar(stat = "identity", position = "dodge", width = 0.7) +
  facet_wrap(~ year, scales = "free_y", ncol = 3) +
  scale_fill_manual(values = c("EPH" = "#3182bd", "SIPA (Net)" = "#e6550d"),
                    name = "Data Source") +
  scale_y_continuous(labels = comma) +
  labs(
    title = "EPH vs SIPA Income Comparison by Decile (Selected Years)",
    subtitle = "SIPA net salaries consistently higher than EPH declared income",
    x = "Income Decile",
    y = "Mean Monthly Income",
    caption = "Source: EPH (INDEC) and SIPA (OEDE). SIPA net = 83% of gross."
  ) +
  theme_minimal() +
  theme(
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA),
    plot.title = element_text(size = 16, face = "bold"),
    plot.subtitle = element_text(size = 11, margin = margin(b = 15)),
    axis.text.x = element_text(size = 9),
    axis.text.y = element_text(size = 9),
    axis.title = element_text(size = 12, face = "bold"),
    legend.position = "top",
    legend.background = element_rect(fill = "white", color = NA),
    legend.title = element_text(face = "bold"),
    strip.text = element_text(size = 12, face = "bold"),
    panel.grid.minor = element_blank(),
    plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
  )

ggsave(file.path(outdir, "eph_vs_sipa_comparison_selected_years.png"),
       p4, width = 14, height = 7, dpi = 300, bg = "white")
message("Saved: eph_vs_sipa_comparison_selected_years.png")

# =============================================================================
# FINAL SUMMARY
# =============================================================================

message("\n" , paste(rep("=", 70), collapse = ""))
message("=== ANALYSIS COMPLETE ===")
message(paste(rep("=", 70), collapse = ""), "\n")

message("FILES CREATED:")
message("  - outputs/eph_labor_income_by_decile_2015_2025.csv")
message("  - outputs/eph_sipa_subdeclaration_analysis.csv")
message("  - outputs/subdeclaration_rate_by_decile_2015_2025.png")
message("  - outputs/subdeclaration_heatmap_2015_2025.png")
message("  - outputs/subdeclaration_average_2015_2025.png")
message("  - outputs/eph_vs_sipa_comparison_selected_years.png")

message("\n" , paste(rep("=", 70), collapse = ""))
message("IMPORTANT: NEXT STEPS TO GET REAL SIPA DATA")
message(paste(rep("=", 70), collapse = ""))
message("\n1. Contact OEDE to request SIPA salary statistics")
message("   Website: https://www.anses.gob.ar/")
message("\n2. Check SIPA statistical bulletins (Boletín Estadístico)")
message("   May contain aggregate salary data by sector/region")
message("\n3. Contact INDEC for research access to matched datasets")
message("   Email: ces@indec.gob.ar")
message("\n4. Alternative: Use published reports from:")
message("   - Ministry of Labor (Ministerio de Trabajo)")
message("   - CIPPEC research reports")
message("   - Academic papers with SIPA access\n")

message("Once you obtain SIPA data, save it to:")
message("  outputs/sipa_salary_data.csv")
message("\nRequired format:")
message("  year,decile,mean_gross_salary,obs_count")
message("  2015,1,5000,100000")
message("  2015,2,7500,100000")
message("  ...\n")

message(paste(rep("=", 70), collapse = ""), "\n")
