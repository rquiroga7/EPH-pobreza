# Poverty Analysis with Income Adjustments (2016-2025)
# 
# This script calculates poverty rates using official INDEC CBT (Canasta Básica Total)
# and compares:
# 1. Original EPH poverty rates (official methodology)
# 2. Adjusted poverty rates (with SIPA + CEDLAS income corrections)
#
# Key Question: Do income adjustments affect poverty measurement?
# - SIPA adjustment: Scales all incomes → may change absolute poverty
# - CEDLAS adjustment: Varies by percentile → redistributes who is poor
#
# Methodology:
# - Individual is poor if: IPCF < CBT (per capita family income below poverty line)
# - Poverty rate = (Population below CBT) / (Total population)
# - Uses PONDIH weights for population estimates

library(eph)
library(dplyr)
library(tidyr)
library(ggplot2)
library(scales)
library(readxl)
library(lubridate)

# Setup
outdir <- "outputs"
datadir <- "data"
if (!dir.exists(outdir)) dir.create(outdir, recursive = TRUE)
if (!dir.exists(datadir)) dir.create(datadir, recursive = TRUE)

message("=== POVERTY ANALYSIS WITH INCOME ADJUSTMENTS (2016-2025, ALL QUARTERS) ===\n")

# 1. Load poverty lines (CBT) by region
message("Loading official CBT (Canasta Básica Total) from INDEC by region...")
poverty_lines <- get_poverty_lines(regional = TRUE)

# Parse periodo field (format: "YYYY.Q" where Q is 1-4)
poverty_lines <- poverty_lines %>%
  mutate(
    year = as.integer(floor(as.numeric(periodo))),
    quarter = as.integer(round((as.numeric(periodo) - year) * 10))
  )

# Get CBT per year-quarter-region
cbt_quarterly <- poverty_lines %>%
  select(year, quarter, region, CBT) %>%
  filter(year >= 2016)  # Start from 2016

message("\nCBT by region (sample):")
print(head(cbt_quarterly, 20))

# 2. Load adjustment coefficients
message("\n=== LOADING ADJUSTMENT COEFFICIENTS ===\n")

# SIPA/EPH ratios
# ratio_net_to_eph = SIPA/EPH (e.g., 1.19 means SIPA is 19% higher)
# To correct EPH to SIPA levels: multiply EPH by ratio (increase incomes)
# IMPORTANT: Normalize to 2022 = 1.0 (CEDLAS coefficients already capture 2022 under-reporting)
sipa_eph <- read.csv(file.path(outdir, "sipa_eph_q2_comparison_yearly.csv"))

sipa_2022_ratio <- sipa_eph$ratio_net_to_eph[sipa_eph$year == 2022]

sipa_eph <- sipa_eph %>%
  mutate(sipa_adjustment = ratio_net_to_eph / sipa_2022_ratio) %>%  # Normalize to 2022 = 1.0
  select(year, sipa_adjustment)

message("SIPA adjustments loaded for years: ", paste(sipa_eph$year, collapse = ", "))
message("(Normalized to 2022 = 1.0, since CEDLAS coefficients capture 2022 under-reporting)")

# CEDLAS percentile coefficients
cedlas_coef <- read_excel("coef_ajuste.xlsx", sheet = "coef_p", skip = 3)
names(cedlas_coef) <- c("percentile", "cedlas_coef")

message("CEDLAS percentile coefficients loaded (100 percentiles)")

# 3. Calculate poverty for each year-quarter
years <- 2016:2025  # CBT data starts in April 2016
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
      
      base <- readRDS(cache_file)
      
      # Identify region variable (REGION or REGION_EPH)
      region_var <- if ("REGION" %in% names(base)) "REGION" else if ("REGION_EPH" %in% names(base)) "REGION_EPH" else NULL
      
      if (is.null(region_var)) {
        message("WARNING: No region variable found for ", year, " Q", quarter, ", skipping...")
        next
      }
      
      # Map region codes to names (EPH uses numeric codes)
      region_map <- tibble(
        region_code = c(1, 40, 41, 42, 43, 44),
        region = c("GBA", "Noroeste", "Noreste", "Cuyo", "Pampeana", "Patagonia")
      )
      
      # Get SIPA adjustment
      sipa_adj <- sipa_eph %>% filter(year == !!year) %>% pull(sipa_adjustment)
      if (length(sipa_adj) == 0) {
        message("WARNING: No SIPA adjustment for ", year, ", using 1.0")
        sipa_adj <- 1.0
      }
      message("SIPA adjustment: ", round(sipa_adj, 4))
      
      # Find income and weight variables
      cols <- names(base)
      
      if ("IPCF" %in% cols) {
        income_var <- "IPCF"
        weight_var <- if ("PONDIH" %in% cols) "PONDIH" else "PONDERA"
      } else {
        message("ERROR: No IPCF variable for ", year, " Q", quarter)
        next
      }
      
      # Filter valid data and prepare for CBT join
      valid_data <- base %>%
        filter(!is.na(.data[[income_var]]), 
               !is.na(.data[[weight_var]]), 
               .data[[weight_var]] > 0,
               .data[[income_var]] >= 0,
               !is.na(.data[[region_var]])) %>%
        rename(region_code = !!region_var) %>%
        left_join(region_map, by = "region_code")
      
      # Join with regional CBT
      cbt_data <- cbt_quarterly %>% 
        filter(year == !!year, quarter == !!quarter)
      
      if (nrow(cbt_data) == 0) {
        message("WARNING: No CBT for ", year, " Q", quarter, ", skipping...")
        next
      }
      
      valid_data <- valid_data %>%
        left_join(cbt_data %>% select(region, CBT), by = "region")
      
      # Check for missing CBT
      if (any(is.na(valid_data$CBT))) {
        message("WARNING: Some regions missing CBT, filling with national average")
        national_cbt <- mean(cbt_data$CBT, na.rm = TRUE)
        valid_data <- valid_data %>%
          mutate(CBT = ifelse(is.na(CBT), national_cbt, CBT))
      }
      
      total_pop <- sum(valid_data[[weight_var]])
      message("Total population: ", format(round(total_pop), big.mark = ","))
      message("Regions with CBT: ", paste(unique(cbt_data$region), collapse = ", "))
    
    # Sort and assign percentiles
    sorted_data <- valid_data %>%
      arrange(.data[[income_var]], CODUSU, NRO_HOGAR) %>%
      mutate(
        cumsum_weight = cumsum(.data[[weight_var]]),
        percentile = pmin(100, ceiling(cumsum_weight / total_pop * 100))
      )
    
    # Join with CEDLAS coefficients
    sorted_data <- sorted_data %>%
      left_join(cedlas_coef, by = "percentile") %>%
      mutate(cedlas_coef = ifelse(is.na(cedlas_coef), 1.0, cedlas_coef))
    
    # Calculate adjusted incomes
    sorted_data <- sorted_data %>%
      mutate(
        ipcf_original = .data[[income_var]],
        ipcf_sipa_only = ipcf_original * sipa_adj,
        ipcf_full_adjusted = ipcf_original * sipa_adj * cedlas_coef
      )
    
    # Calculate poverty status for each scenario (using regional CBT)
    sorted_data <- sorted_data %>%
      mutate(
        poor_original = ipcf_original < CBT,
        poor_sipa_only = ipcf_sipa_only < CBT,
        poor_full_adjusted = ipcf_full_adjusted < CBT
      )
    
    # Calculate poverty rates
    poverty_original <- sorted_data %>%
      summarise(
        total_pop = sum(.data[[weight_var]]),
        poor_pop = sum(.data[[weight_var]][poor_original]),
        poverty_rate = poor_pop / total_pop * 100
      ) %>%
      mutate(year = year, quarter = quarter, scenario = "Original EPH")
    
    poverty_sipa <- sorted_data %>%
      summarise(
        total_pop = sum(.data[[weight_var]]),
        poor_pop = sum(.data[[weight_var]][poor_sipa_only]),
        poverty_rate = poor_pop / total_pop * 100
      ) %>%
      mutate(year = year, quarter = quarter, scenario = "SIPA-adjusted")
    
    poverty_full <- sorted_data %>%
      summarise(
        total_pop = sum(.data[[weight_var]]),
        poor_pop = sum(.data[[weight_var]][poor_full_adjusted]),
        poverty_rate = poor_pop / total_pop * 100
      ) %>%
      mutate(year = year, quarter = quarter, scenario = "Fully Adjusted")
    
    # Combine and add average CBT for the quarter
    avg_cbt <- weighted.mean(sorted_data$CBT, sorted_data[[weight_var]], na.rm = TRUE)
    year_results <- bind_rows(poverty_original, poverty_sipa, poverty_full) %>%
      mutate(CBT_avg = avg_cbt)
    
    message(sprintf("\nPoverty rates (CBT weighted average = $%s):",
                    format(round(avg_cbt, 2), big.mark = ",")))
    message(sprintf("  Original EPH:     %5.2f%% (%s poor)",
                    poverty_original$poverty_rate,
                    format(round(poverty_original$poor_pop), big.mark = ",")))
    message(sprintf("  SIPA-adjusted:    %5.2f%% (%s poor)",
                    poverty_sipa$poverty_rate,
                    format(round(poverty_sipa$poor_pop), big.mark = ",")))
    message(sprintf("  Fully Adjusted:   %5.2f%% (%s poor)",
                    poverty_full$poverty_rate,
                    format(round(poverty_full$poor_pop), big.mark = ",")))
    
    key <- paste0(year, "_Q", quarter)
    results_list[[key]] <- year_results
    
  }, error = function(e) {
    message("ERROR processing ", year, " Q", quarter, ": ", e$message)
  })
  }  # End quarter loop
}  # End year loop

# Combine all results
if (length(results_list) > 0) {
  
  results_df <- bind_rows(results_list)
  
  # Save results
  output_file <- file.path(outdir, "poverty_rates_adjusted_2016_2025_quarterly.csv")
  readr::write_csv(results_df, output_file)
  message("\n=== SAVED RESULTS TO ", output_file, " ===\n")
  
  # Create visualizations
  message("\n=== CREATING VISUALIZATIONS ===\n")
  
  # Prepare data
  plot_data <- results_df %>%
    mutate(
      scenario = factor(scenario, 
                       levels = c("Original EPH", "SIPA-adjusted", "Fully Adjusted")),
      year_num = year + (quarter - 1) / 4  # Continuous year scale for plotting
    )
  
  # 1. Time series of poverty rates (all quarters)
  p1 <- ggplot(plot_data, aes(x = year_num, y = poverty_rate, 
                               color = scenario, group = scenario)) +
    geom_line(linewidth = 1.0) +
    geom_point(size = 2, alpha = 0.7) +
    scale_color_manual(values = c("Original EPH" = "#2c7bb6",
                                  "SIPA-adjusted" = "#fdae61",
                                  "Fully Adjusted" = "#d7191c")) +
    scale_x_continuous(breaks = 2016:2025, labels = 2016:2025) +
    scale_y_continuous(labels = function(x) paste0(x, "%"), 
                      limits = c(0, max(plot_data$poverty_rate) * 1.1)) +
    labs(
      title = "Poverty Rates: Impact of Income Adjustments (2016-2025, All Quarters)",
      subtitle = "Official CBT (Canasta Básica Total) applied to original vs. adjusted incomes\n(SIPA normalized to 2022=1.0; CEDLAS coefficients from Albina et al. 2024)",
      x = "Year",
      y = "Poverty Rate (%)",
      color = "Measurement Method",
      caption = "Source: EPH & CBT (INDEC), SIPA (OEDE), CEDLAS (Albina et al. 2024)\nCBT = Official poverty line | SIPA = time-varying correction | CEDLAS = percentile-varying adjustments\nNote: Each point represents a quarter"
    ) +
    theme_minimal() +
    theme(
      plot.background = element_rect(fill = "white", color = NA),
      panel.background = element_rect(fill = "white", color = NA),
      plot.title = element_text(size = 14, face = "bold"),
      plot.subtitle = element_text(size = 10, margin = margin(b = 15)),
      axis.text = element_text(size = 10),
      axis.title = element_text(size = 12, face = "bold"),
      legend.position = "bottom",
      legend.title = element_text(face = "bold"),
      panel.grid.minor = element_blank(),
      plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
    )
  
  ggsave(file.path(outdir, "poverty_rates_timeseries_2016_2025.png"),
         p1, width = 12, height = 7, dpi = 300, bg = "white")
  message("Saved: poverty_rates_timeseries_2016_2025.png")
  
  # 2. Bar chart comparison for selected years
  selected_years <- c(2016, 2019, 2023, 2025)
  plot_data_selected <- plot_data %>% filter(year %in% selected_years)
  
  p2 <- ggplot(plot_data_selected, 
               aes(x = factor(year), y = poverty_rate, fill = scenario)) +
    geom_bar(stat = "identity", position = "dodge", width = 0.7) +
    geom_text(aes(label = sprintf("%.1f%%", poverty_rate)),
              position = position_dodge(width = 0.7),
              vjust = -0.5,
              size = 3.5) +
    scale_fill_manual(values = c("Original EPH" = "#2c7bb6",
                                 "SIPA-adjusted" = "#fdae61",
                                 "Fully Adjusted" = "#d7191c")) +
    scale_y_continuous(labels = function(x) paste0(x, "%"), 
                      limits = c(0, max(plot_data_selected$poverty_rate) * 1.15),
                      expand = c(0, 0)) +
    labs(
      title = "Poverty Rate Comparison: Selected Years",
      subtitle = "How income adjustments affect poverty measurement using official CBT",
      x = "Year",
      y = "Poverty Rate (%)",
      fill = "Measurement Method",
      caption = "Source: EPH & CBT (INDEC), SIPA (OEDE), CEDLAS (Albina et al. 2024)"
    ) +
    theme_minimal() +
    theme(
      plot.background = element_rect(fill = "white", color = NA),
      panel.background = element_rect(fill = "white", color = NA),
      plot.title = element_text(size = 14, face = "bold"),
      plot.subtitle = element_text(size = 11, margin = margin(b = 10)),
      axis.text = element_text(size = 10),
      axis.title = element_text(size = 12, face = "bold"),
      legend.position = "bottom",
      legend.title = element_text(face = "bold"),
      panel.grid.major.x = element_blank(),
      panel.grid.minor = element_blank(),
      plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
    )
  
  ggsave(file.path(outdir, "poverty_rates_comparison_selected_years.png"),
         p2, width = 12, height = 7, dpi = 300, bg = "white")
  message("Saved: poverty_rates_comparison_selected_years.png")
  
  # 3. Difference from original (percentage points) - use Q2 only to avoid duplicates
  diff_data <- plot_data %>%
    filter(quarter == 2) %>%
    select(year, scenario, poverty_rate) %>%
    pivot_wider(names_from = scenario, values_from = poverty_rate) %>%
    mutate(
      diff_sipa = `SIPA-adjusted` - `Original EPH`,
      diff_full = `Fully Adjusted` - `Original EPH`
    ) %>%
    select(year, diff_sipa, diff_full) %>%
    pivot_longer(cols = c(diff_sipa, diff_full), 
                 names_to = "adjustment", values_to = "difference") %>%
    mutate(
      adjustment = factor(adjustment,
                         levels = c("diff_sipa", "diff_full"),
                         labels = c("SIPA adjustment", "Full adjustment"))
    )
  
  p3 <- ggplot(diff_data, aes(x = year, y = difference, 
                              color = adjustment, group = adjustment)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "gray50") +
    geom_line(linewidth = 1.2) +
    geom_point(size = 3) +
    scale_color_manual(values = c("SIPA adjustment" = "#fdae61",
                                  "Full adjustment" = "#d7191c")) +
    scale_x_continuous(breaks = 2016:2025) +
    scale_y_continuous(labels = function(x) sprintf("%+.1f pp", x)) +
    labs(
      title = "Change in Poverty Rate from Original EPH (2016-2025)",
      subtitle = "Percentage point difference when applying income adjustments\nNegative = fewer people poor | Positive = more people poor",
      x = "Year",
      y = "Difference in Poverty Rate (percentage points)",
      color = "Adjustment Type",
      caption = "Source: EPH & CBT (INDEC), SIPA (OEDE), CEDLAS (Albina et al. 2024)"
    ) +
    theme_minimal() +
    theme(
      plot.background = element_rect(fill = "white", color = NA),
      panel.background = element_rect(fill = "white", color = NA),
      plot.title = element_text(size = 14, face = "bold"),
      plot.subtitle = element_text(size = 10, margin = margin(b = 15)),
      axis.text = element_text(size = 10),
      axis.title = element_text(size = 12, face = "bold"),
      legend.position = "bottom",
      legend.title = element_text(face = "bold"),
      panel.grid.minor = element_blank(),
      plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
    )
  
  ggsave(file.path(outdir, "poverty_rate_differences_2016_2025.png"),
         p3, width = 12, height = 7, dpi = 300, bg = "white")
  message("Saved: poverty_rate_differences_2016_2025.png")
  
  # Print summary table (Q2 only for readability)
  message("\n=== POVERTY RATE SUMMARY TABLE (Q2 ONLY) ===\n")
  
  summary_wide <- plot_data %>%
    filter(quarter == 2) %>%
    select(year, scenario, poverty_rate) %>%
    pivot_wider(names_from = scenario, values_from = poverty_rate)
  
  message(sprintf("%-6s %12s %15s %17s %12s %12s",
                  "Year", "Original", "SIPA-adj", "Full-adj", 
                  "Diff SIPA", "Diff Full"))
  message(paste(rep("-", 85), collapse = ""))
  
  for (i in seq_len(nrow(summary_wide))) {
    diff_sipa <- summary_wide$`SIPA-adjusted`[i] - summary_wide$`Original EPH`[i]
    diff_full <- summary_wide$`Fully Adjusted`[i] - summary_wide$`Original EPH`[i]
    
    message(sprintf("%-6d %11.2f%% %14.2f%% %16.2f%% %10.2f pp %10.2f pp",
                    summary_wide$year[i],
                    summary_wide$`Original EPH`[i],
                    summary_wide$`SIPA-adjusted`[i],
                    summary_wide$`Fully Adjusted`[i],
                    diff_sipa,
                    diff_full))
  }
  
  # Calculate average impact
  avg_original <- mean(summary_wide$`Original EPH`)
  avg_sipa <- mean(summary_wide$`SIPA-adjusted`)
  avg_full <- mean(summary_wide$`Fully Adjusted`)
  
  message(paste(rep("-", 85), collapse = ""))
  message(sprintf("%-6s %11.2f%% %14.2f%% %16.2f%% %10.2f pp %10.2f pp",
                  "Average",
                  avg_original,
                  avg_sipa,
                  avg_full,
                  avg_sipa - avg_original,
                  avg_full - avg_original))
  
  message("\n=== ANALYSIS COMPLETE ===")
  message("Files created:")
  message("  - ", output_file)
  message("  - outputs/poverty_rates_timeseries_2016_2025.png")
  message("  - outputs/poverty_rates_comparison_selected_years.png")
  message("  - outputs/poverty_rate_differences_2016_2025.png")
  message("\nNote: CSV contains all quarters; visualizations and summary show strategic views")
  
} else {
  message("ERROR: No results to analyze!")
}
