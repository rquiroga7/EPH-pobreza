# Analyze Income Distribution with Dual Adjustments (2015-2025)
# 
# This script applies TWO correction factors to EPH income data:
# 1. SIPA/EPH ratio: Accounts for aggregate under-reporting in EPH surveys
#    Source: load_and_compare_sipa_eph.R results (OEDE SIPA vs EPH comparison)
# 2. CEDLAS percentile coefficients: Accounts for differential under-reporting by income level
#    Source: Albina, Laguinge, Gasparini, Tornarolli, Cruces y Afonso (2024)
#    URL: https://www.cedlas.econo.unlp.edu.ar/wp/estadisticas/ingresoajustado/
#
# Methodology:
# - For each person in year Y at percentile P:
#   Adjusted_Income = EPH_Income × SIPA_EPH_Ratio[Y] × CEDLAS_Coef[P]
# 
# Results compared:
# - Original EPH income shares (unadjusted)
# - SIPA-adjusted only (accounting for aggregate under-reporting)
# - Fully adjusted (SIPA + CEDLAS percentile adjustments)

library(eph)
library(dplyr)
library(tidyr)
library(ggplot2)
library(scales)
library(readxl)

# Setup
outdir <- "outputs"
datadir <- "data"
if (!dir.exists(outdir)) dir.create(outdir, recursive = TRUE)
if (!dir.exists(datadir)) dir.create(datadir, recursive = TRUE)

message("=== LOADING ADJUSTMENT COEFFICIENTS ===\n")

# 1. Load SIPA/EPH ratios by year
message("Loading SIPA/EPH ratios...")
sipa_eph <- read.csv(file.path(outdir, "sipa_eph_q2_comparison_yearly.csv"))

# Calculate adjustment factor
# ratio_net_to_eph = SIPA/EPH (e.g., 1.19 means SIPA is 19% higher)
# To correct EPH to SIPA levels: multiply EPH by ratio (increase incomes)
# IMPORTANT: Normalize to 2022 = 1.0 (CEDLAS coefficients already capture 2022 under-reporting)
sipa_2022_ratio <- sipa_eph$ratio_net_to_eph[sipa_eph$year == 2022]

sipa_eph <- sipa_eph %>%
  mutate(
    sipa_adjustment = ratio_net_to_eph / sipa_2022_ratio  # Normalize to 2022 = 1.0
  ) %>%
  select(year, ratio_net_to_eph, sipa_adjustment)

message("\nSIPA/EPH adjustment factors by year (normalized to 2022 = 1.0):")
message("(CEDLAS coefficients already capture 2022 under-reporting)")
message("(Values > 1 mean worse under-reporting than 2022, < 1 means better)")
print(sipa_eph)

# 2. Load CEDLAS percentile adjustment coefficients
message("\nLoading CEDLAS percentile coefficients from coef_ajuste.xlsx...")
cedlas_coef <- read_excel("coef_ajuste.xlsx", sheet = "coef_p", skip = 3)
names(cedlas_coef) <- c("percentile", "cedlas_coef")

message(sprintf("Loaded %d percentile coefficients (range: %.2f to %.2f)",
                nrow(cedlas_coef),
                min(cedlas_coef$cedlas_coef, na.rm = TRUE),
                max(cedlas_coef$cedlas_coef, na.rm = TRUE)))

# Years and quarters to analyze
years <- 2015:2025
quarters <- 1:4
results_original <- list()
results_full_adjusted <- list()

message("\n=== ANALYZING INCOME DISTRIBUTION WITH ADJUSTMENTS (2015-2025, ALL QUARTERS) ===\n")
message("Note: SIPA adjustment alone does not change income shares (uniform scaling).")
message("We compare: Original EPH vs. Fully Adjusted (SIPA × CEDLAS).\n")

for (year in years) {
  for (quarter in quarters) {
    message("\n--- Processing ", year, " Q", quarter, " ---")
    
    tryCatch({
      # Load cached data
      cache_file <- file.path(datadir, paste0("eph_", year, "q", quarter, "_individual.rds"))
      
      if (!file.exists(cache_file)) {
        message("Data not found for ", year, " Q", quarter, ", skipping...")
        next
      }
      
      message("Loading cached data from ", cache_file)
      base <- readRDS(cache_file)
    
    # Get SIPA adjustment for this year
    sipa_adj <- sipa_eph %>% filter(year == !!year) %>% pull(sipa_adjustment)
    if (length(sipa_adj) == 0) {
      message("WARNING: No SIPA adjustment for ", year, ", using 1.0")
      sipa_adj <- 1.0
    } else {
      message(sprintf("SIPA adjustment factor for %d: %.4f (EPH is %.1f%% of SIPA)",
                      year, sipa_adj, 100/sipa_adj))
    }
    
    # Find income and weight variables
    cols <- names(base)
    
    if ("IPCF" %in% cols) {
      income_var <- "IPCF"
    } else if ("ITF" %in% cols) {
      income_var <- "ITF"
    } else if ("P47T" %in% cols) {
      income_var <- "P47T"
    } else {
      message("ERROR: No income variable found for ", year)
      next
    }
    
    if (income_var %in% c("IPCF", "ITF") && "PONDIH" %in% cols) {
      weight_var <- "PONDIH"
    } else if (income_var == "P47T" && "PONDII" %in% cols) {
      weight_var <- "PONDII"
    } else if ("PONDERA" %in% cols) {
      weight_var <- "PONDERA"
    } else {
      message("ERROR: No weight variable found for ", year)
      next
    }
    
    message("Using income variable: ", income_var, ", weight: ", weight_var)
    
    # Filter valid data
    valid_data <- base %>%
      filter(!is.na(.data[[income_var]]), 
             !is.na(.data[[weight_var]]), 
             .data[[weight_var]] > 0,
             .data[[income_var]] >= 0)
    
    total_pop <- sum(valid_data[[weight_var]])
    message("Total population: ", format(round(total_pop), big.mark=","))
    
    # Sort by income and calculate percentiles
    sorted_data <- valid_data %>%
      arrange(.data[[income_var]], CODUSU, NRO_HOGAR) %>%
      mutate(
        cumsum_weight = cumsum(.data[[weight_var]]),
        percentile = pmin(100, ceiling(cumsum_weight / total_pop * 100))
      )
    
    # Join with CEDLAS coefficients
    sorted_data <- sorted_data %>%
      left_join(cedlas_coef, by = "percentile")
    
    # Replace missing CEDLAS coefficients with 1.0 (no adjustment)
    sorted_data <- sorted_data %>%
      mutate(cedlas_coef = ifelse(is.na(cedlas_coef), 1.0, cedlas_coef))
    
    # Calculate adjusted incomes
    sorted_data <- sorted_data %>%
      mutate(
        income_original = .data[[income_var]],
        income_full_adjusted = income_original * sipa_adj * cedlas_coef
      )
    
    # Assign income groups based on percentiles (using original income ranking)
    sorted_data <- sorted_data %>%
      mutate(
        income_group = case_when(
          percentile >= 100 ~ "Top 1%",
          percentile >= 67 ~ "Top 33% (excl. top 1%)",
          percentile >= 34 ~ "Middle 33%",
          TRUE ~ "Bottom 33%"
        )
      )
    
    # Helper function to calculate group stats for a given income column
    calc_group_stats <- function(data, income_col_name, label) {
      group_stats <- data %>%
        group_by(income_group) %>%
        summarise(
          population = sum(.data[[weight_var]]),
          total_income = sum(.data[[income_col_name]] * .data[[weight_var]]),
          mean_income = weighted.mean(.data[[income_col_name]], .data[[weight_var]]),
          .groups = 'drop'
        )
      
      total_income_all <- sum(group_stats$total_income)
      
      group_stats <- group_stats %>%
        mutate(
          income_share_pct = total_income / total_income_all * 100,
          year = year,
          adjustment_type = label
        )
      
      group_stats$income_group <- factor(group_stats$income_group,
                                          levels = c("Bottom 33%", "Middle 33%", 
                                                     "Top 33% (excl. top 1%)", "Top 1%"))
      
      return(group_stats)
    }
    
    # Calculate stats for both scenarios
    stats_original <- calc_group_stats(sorted_data, "income_original", "Original EPH")
    stats_full <- calc_group_stats(sorted_data, "income_full_adjusted", "Fully Adjusted")
    
    # Add quarter information
    stats_original$quarter <- quarter
    stats_full$quarter <- quarter
    
    # Print comparison
    message("\nIncome distribution comparison:")
    message(sprintf("%-25s %10s %10s", "Group", "Original", "Adjusted"))
    message(paste(rep("-", 50), collapse = ""))
    
    for (i in 1:4) {
      message(sprintf("%-25s %9.2f%% %9.2f%%",
                      stats_original$income_group[i],
                      stats_original$income_share_pct[i],
                      stats_full$income_share_pct[i]))
    }
    
    # Store results with year-quarter key
    key <- paste0(year, "_Q", quarter)
    results_original[[key]] <- stats_original
    results_full_adjusted[[key]] <- stats_full
    
  }, error = function(e) {
    message("ERROR processing ", year, " Q", quarter, ": ", e$message)
  })
  }  # End quarter loop
}  # End year loop

# Combine all results
if (length(results_original) > 0) {
  
  # Combine both scenarios
  results_combined <- bind_rows(
    bind_rows(results_original),
    bind_rows(results_full_adjusted)
  )
  
  # Save combined results
  output_file <- file.path(outdir, "income_distribution_adjusted_2015_2025_quarterly.csv")
  readr::write_csv(results_combined, output_file)
  message("\n=== SAVED RESULTS TO ", output_file, " ===\n")
  
  # Create comparison visualization
  message("\n=== CREATING COMPARISON VISUALIZATIONS ===\n")
  
  # Prepare data for plotting
  plot_data <- results_combined %>%
    mutate(
      adjustment_type = factor(adjustment_type, 
                               levels = c("Original EPH", "Fully Adjusted")),
      year_quarter = paste0(year, "-Q", quarter),
      year_num = year + (quarter - 1) / 4  # Continuous year scale for plotting
    )
  
  # Reverse factor levels for proper stacking (top to bottom)
  plot_data$income_group <- factor(plot_data$income_group, 
                                    levels = c("Top 1%", 
                                              "Top 33% (excl. top 1%)", 
                                              "Middle 33%", 
                                              "Bottom 33%"))
  
  # Color palette
  colors <- c("Bottom 33%" = "#3182bd",
              "Middle 33%" = "#9ecae1", 
              "Top 33% (excl. top 1%)" = "#fdae6b",
              "Top 1%" = "#d62728")
  
  # 1. Faceted comparison plot (100% stacked bars) - Q2 only for clarity
  plot_data_q2 <- plot_data %>% filter(quarter == 2)
  
  p1 <- ggplot(plot_data_q2, aes(x = factor(year), y = income_share_pct, fill = income_group)) +
    geom_bar(stat = "identity", width = 0.7) +
    geom_text(aes(label = sprintf("%.1f%%", income_share_pct)),
              position = position_stack(vjust = 0.5),
              color = "white",
              fontface = "bold",
              size = 3) +
    facet_wrap(~ adjustment_type, ncol = 1) +
    scale_fill_manual(values = colors) +
    scale_y_continuous(labels = function(x) paste0(x, "%"), expand = c(0, 0)) +
    labs(
      title = "Income Distribution: Original vs. Adjusted (2015-2025, Q2)",
      subtitle = "EPH income shares with SIPA under-reporting correction and CEDLAS percentile adjustments\n(SIPA normalized to 2022=1.0; CEDLAS coefficients from Albina et al. 2024)",
      x = "Year",
      y = "Share of Total Income (%)",
      fill = "Population Segment",
      caption = "Source: EPH (INDEC), SIPA (OEDE), CEDLAS adjustment coefficients\nFully Adjusted = EPH × SIPA_ratio[year]/SIPA_ratio[2022] × CEDLAS[percentile]"
    ) +
    theme_minimal() +
    theme(
      plot.background = element_rect(fill = "white", color = NA),
      panel.background = element_rect(fill = "white", color = NA),
      plot.title = element_text(size = 14, face = "bold"),
      plot.subtitle = element_text(size = 10, margin = margin(b = 10)),
      axis.text.x = element_text(size = 8, angle = 45, hjust = 1),
      axis.text.y = element_text(size = 9),
      axis.title = element_text(size = 11, face = "bold"),
      legend.position = "right",
      legend.title = element_text(face = "bold", size = 10),
      legend.text = element_text(size = 9),
      strip.text = element_text(face = "bold", size = 10),
      panel.grid.major.x = element_blank(),
      panel.grid.minor = element_blank(),
      plot.caption = element_text(size = 7, hjust = 0, margin = margin(t = 10))
    )
  
  ggsave(file.path(outdir, "income_distribution_comparison_faceted_2015_2025.png"),
         p1, width = 14, height = 10, dpi = 300, bg = "white")
  message("Saved: income_distribution_comparison_faceted_2015_2025.png")
  
  # 2. Side-by-side comparison for selected years
  selected_years <- c(2015, 2019, 2023, 2025)
  plot_data_selected <- plot_data %>% filter(year %in% selected_years)
  
  p2 <- ggplot(plot_data_selected, 
               aes(x = adjustment_type, y = income_share_pct, fill = income_group)) +
    geom_bar(stat = "identity", width = 0.7, position = "stack") +
    geom_text(aes(label = sprintf("%.1f%%", income_share_pct)),
              position = position_stack(vjust = 0.5),
              color = "white",
              fontface = "bold",
              size = 3.5) +
    facet_wrap(~ year, ncol = 4) +
    scale_fill_manual(values = colors) +
    scale_y_continuous(labels = function(x) paste0(x, "%"), expand = c(0, 0)) +
    labs(
      title = "Impact of Income Adjustments on Distribution (Selected Years)",
      subtitle = "Effect of SIPA under-reporting correction combined with CEDLAS percentile coefficients\n(Only percentile-varying adjustments change the distribution)",
      x = "Adjustment Method",
      y = "Share of Total Income (%)",
      fill = "Population Segment",
      caption = "Source: EPH (INDEC), SIPA (OEDE), CEDLAS (Albina et al. 2024)"
    ) +
    theme_minimal() +
    theme(
      plot.background = element_rect(fill = "white", color = NA),
      panel.background = element_rect(fill = "white", color = NA),
      plot.title = element_text(size = 14, face = "bold"),
      plot.subtitle = element_text(size = 10, margin = margin(b = 10)),
      axis.text.x = element_text(size = 9, angle = 20, hjust = 1),
      axis.text.y = element_text(size = 9),
      axis.title = element_text(size = 11, face = "bold"),
      legend.position = "bottom",
      legend.title = element_text(face = "bold"),
      strip.text = element_text(face = "bold", size = 11),
      panel.grid.major.x = element_blank(),
      panel.grid.minor = element_blank(),
      plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
    )
  
  ggsave(file.path(outdir, "income_distribution_comparison_selected_years.png"),
         p2, width = 14, height = 7, dpi = 300, bg = "white")
  message("Saved: income_distribution_comparison_selected_years.png")
  
  # 3. Time series of top 1% share under different adjustments (all quarters)
  top1_data <- plot_data %>%
    filter(income_group == "Top 1%") %>%
    select(year, quarter, year_num, year_quarter, adjustment_type, income_share_pct)
  
  p3 <- ggplot(top1_data, aes(x = year_num, y = income_share_pct, 
                               color = adjustment_type, group = adjustment_type)) +
    geom_line(linewidth = 1.2) +
    geom_point(size = 2, alpha = 0.7) +
    scale_color_manual(values = c("Original EPH" = "#2c7bb6",
                                  "Fully Adjusted" = "#d7191c")) +
    scale_x_continuous(breaks = 2015:2025, labels = 2015:2025) +
    scale_y_continuous(labels = function(x) paste0(x, "%"), limits = c(0, 18)) +
    labs(
      title = "Top 1% Income Share: Impact of Adjustments (2015-2025, All Quarters)",
      subtitle = "How accounting for under-reporting changes inequality measurement\n(SIPA normalized to 2022=1.0; CEDLAS coefficients from Albina et al. 2024)",
      x = "Year",
      y = "Share of Total Income (%)",
      color = "Measurement Method",
      caption = "Source: EPH (INDEC), SIPA (OEDE), CEDLAS (Albina et al. 2024)\nAdjustments more than double measured Top 1% share, revealing extreme concentration\nNote: Each point represents a quarter"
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
  
  ggsave(file.path(outdir, "top1_share_adjustments_timeseries_2015_2025_quarterly.png"),
         p3, width = 12, height = 7, dpi = 300, bg = "white")
  message("Saved: top1_share_adjustments_timeseries_2015_2025_quarterly.png")
  
  # Print summary comparison table (Q2 only for clarity)
  message("\n=== INCOME SHARE COMPARISON: TOP 1% (Q2 ONLY) ===\n")
  
  summary_top1_q2 <- top1_data %>%
    filter(quarter == 2) %>%
    pivot_wider(names_from = adjustment_type, values_from = income_share_pct)
  
  message(sprintf("%-6s %15s %15s %15s",
                  "Year", "Original", "Fully Adjusted", "Difference"))
  message(paste(rep("-", 70), collapse = ""))
  
  for (i in seq_len(nrow(summary_top1_q2))) {
    diff <- summary_top1_q2$`Fully Adjusted`[i] - summary_top1_q2$`Original EPH`[i]
    message(sprintf("%-6d %14.2f%% %14.2f%% %13.2f pp",
                    summary_top1_q2$year[i],
                    summary_top1_q2$`Original EPH`[i],
                    summary_top1_q2$`Fully Adjusted`[i],
                    diff))
  }
  
  message("\n=== ANALYSIS COMPLETE ===")
  message("Files created:")
  message("  - ", output_file)
  message("  - outputs/income_distribution_comparison_faceted_2015_2025.png")
  message("  - outputs/income_distribution_comparison_selected_years.png")
  message("  - outputs/top1_share_adjustments_timeseries_2015_2025_quarterly.png")
  
} else {
  message("ERROR: No results to analyze!")
}
