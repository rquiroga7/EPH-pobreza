# Analyze Income Distribution by Population Segments (2015-2025)
# Stacked bar chart showing total ITF by: Bottom 33%, Middle 33%, Top 33% (excl. top 1%), and Top 1%

library(eph)
library(dplyr)
library(tidyr)
library(ggplot2)
library(scales)

# Setup
outdir <- "outputs"
if (!dir.exists(outdir)) dir.create(outdir, recursive = TRUE)

# Years to analyze (Q2 for each year)
years <- 2015:2025
results_list <- list()

message("=== ANALYZING INCOME DISTRIBUTION BY TERCILES (2015-2025) ===\n")

for (year in years) {
  message("\n--- Processing ", year, " Q2 ---")
  
  tryCatch({
    # Load cached data
    cache_file <- file.path(outdir, paste0("eph_", year, "q2_individual.rds"))
    
    if (!file.exists(cache_file)) {
      message("Data not found for ", year, ", skipping...")
      next
    }
    
    message("Loading cached data from ", cache_file)
    base <- readRDS(cache_file)
    
    # Check for required variables
    cols <- names(base)
    
    # Find income variable (prefer IPCF for per capita)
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
    
    # Find appropriate weight variable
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
    
    # Sort by income and calculate cumulative weights
    sorted_data <- valid_data %>%
      arrange(.data[[income_var]], CODUSU, NRO_HOGAR) %>%
      mutate(cumsum_weight = cumsum(.data[[weight_var]]))
    
    # Calculate target populations for each segment
    target_bottom33pct <- total_pop * 0.33
    target_middle67pct <- total_pop * 0.67  # Up to 67% (middle 33% is between 33% and 67%)
    target_top1pct <- total_pop * 0.01
    target_top34pct <- total_pop * 0.34  # Top 33% + top 1%
    
    # Assign groups based on cumulative population
    sorted_data <- sorted_data %>%
      mutate(
        income_group = case_when(
          # Top 1%: last 1% of population
          cumsum_weight > (total_pop - target_top1pct) ~ "Top 1%",
          # Top 33% (excluding top 1%): from 67% to 99%
          cumsum_weight > target_middle67pct ~ "Top 33% (excl. top 1%)",
          # Middle 33%: from 33% to 67%
          cumsum_weight > target_bottom33pct ~ "Middle 33%",
          # Bottom 33%: first 33%
          TRUE ~ "Bottom 33%"
        )
      )
    
    # Calculate total income for each group
    group_stats <- sorted_data %>%
      group_by(income_group) %>%
      summarise(
        population = sum(.data[[weight_var]]),
        total_income = sum(.data[[income_var]] * .data[[weight_var]]),
        mean_income = weighted.mean(.data[[income_var]], .data[[weight_var]]),
        .groups = 'drop'
      )
    
    # Calculate total income across all groups
    total_income_all <- sum(group_stats$total_income)
    
    # Add income share
    group_stats <- group_stats %>%
      mutate(
        income_share_pct = total_income / total_income_all * 100,
        year = year
      )
    
    # Reorder factor levels for proper stacking (bottom to top)
    group_stats$income_group <- factor(group_stats$income_group,
                                        levels = c("Bottom 33%", "Middle 33%", 
                                                   "Top 33% (excl. top 1%)", "Top 1%"))
    
    message("\nIncome distribution:")
    for (i in 1:nrow(group_stats)) {
      message(sprintf("  %-25s: Pop=%10s (%5.1f%%), Income share=%6.2f%%, Mean=%s",
                      group_stats$income_group[i],
                      format(round(group_stats$population[i]), big.mark=","),
                      group_stats$population[i] / total_pop * 100,
                      group_stats$income_share_pct[i],
                      format(round(group_stats$mean_income[i]), big.mark=",")))
    }
    
    # Store results
    results_list[[as.character(year)]] <- group_stats
    
  }, error = function(e) {
    message("ERROR processing ", year, ": ", e$message)
  })
}

# Combine all results
if (length(results_list) > 0) {
  results_df <- bind_rows(results_list)
  
  # Save results
  output_file <- file.path(outdir, "income_distribution_terciles_2015_2025.csv")
  readr::write_csv(results_df, output_file)
  message("\n=== SAVED RESULTS TO ", output_file, " ===\n")
  
  # Create stacked bar chart - Total Income by Segment
  message("\n=== CREATING STACKED BAR CHART ===\n")
  
  # Calculate total income in billions for better readability
  results_df <- results_df %>%
    mutate(total_income_billions = total_income / 1e9)
  
  # Reverse factor levels to stack from top to bottom
  results_df$income_group <- factor(results_df$income_group, 
                                     levels = c("Top 1%", 
                                               "Top 33% (excl. top 1%)", 
                                               "Middle 33%", 
                                               "Bottom 33%"))
  
  # Color palette
  colors <- c("Bottom 33%" = "#3182bd",
              "Middle 33%" = "#9ecae1", 
              "Top 33% (excl. top 1%)" = "#fdae6b",
              "Top 1%" = "#d62728")
  
  # Create stacked bar chart
  p1 <- ggplot(results_df, aes(x = factor(year), y = total_income_billions, fill = income_group)) +
    geom_bar(stat = "identity", width = 0.7) +
    geom_text(aes(label = sprintf("%.1f%%", income_share_pct)),
              position = position_stack(vjust = 0.5),
              color = "white",
              fontface = "bold",
              size = 3.5) +
    scale_fill_manual(values = colors) +
    scale_y_continuous(labels = comma, expand = c(0, 0)) +
    labs(
      title = "Total Income Distribution by Population Segment (2015-2025)",
      subtitle = "Stacked bar chart showing total ITF (family income) held by each segment\nPercentages show share of total income",
      x = "Year",
      y = "Total Income (billions of pesos)",
      fill = "Population Segment",
      caption = "Source: INDEC - EPH Continuous (Q2 data). Based on IPCF with PONDIH weights."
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
      legend.position = "right",
      legend.title = element_text(face = "bold"),
      legend.background = element_rect(fill = "white", color = NA),
      panel.grid.major.x = element_blank(),
      panel.grid.minor = element_blank(),
      plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
    )
  
  ggsave(file.path(outdir, "income_distribution_stacked_bars_2015_2025.png"),
         p1, width = 14, height = 8, dpi = 300, bg = "white")
  message("Saved: income_distribution_stacked_bars_2015_2025.png")
  
  # Create percentage-normalized stacked bar chart (100% stacked)
  p2 <- ggplot(results_df, aes(x = factor(year), y = income_share_pct, fill = income_group)) +
    geom_bar(stat = "identity", width = 0.7) +
    geom_text(aes(label = sprintf("%.1f%%", income_share_pct)),
              position = position_stack(vjust = 0.5),
              color = "white",
              fontface = "bold",
              size = 3.5) +
    scale_fill_manual(values = colors) +
    scale_y_continuous(labels = function(x) paste0(x, "%"), expand = c(0, 0)) +
    labs(
      title = "Income Distribution Shares by Population Segment (2015-2025)",
      subtitle = "100% stacked bar chart showing percentage of total income held by each segment",
      x = "Year",
      y = "Share of Total Income (%)",
      fill = "Population Segment",
      caption = "Source: INDEC - EPH Continuous (Q2 data). Based on IPCF with PONDIH weights."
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
      legend.position = "right",
      legend.title = element_text(face = "bold"),
      legend.background = element_rect(fill = "white", color = NA),
      panel.grid.major.x = element_blank(),
      panel.grid.minor = element_blank(),
      plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
    )
  
  ggsave(file.path(outdir, "income_distribution_100pct_stacked_2015_2025.png"),
         p2, width = 14, height = 8, dpi = 300, bg = "white")
  message("Saved: income_distribution_100pct_stacked_2015_2025.png")
  
  # Print summary table
  message("\n=== INCOME SHARE SUMMARY BY YEAR ===\n")
  
  summary_wide <- results_df %>%
    select(year, income_group, income_share_pct) %>%
    pivot_wider(names_from = income_group, values_from = income_share_pct)
  
  message(sprintf("%-6s %12s %12s %12s %12s",
                  "Year", "Bottom 33%", "Middle 33%", "Top 33%*", "Top 1%"))
  message(sprintf("%s", paste(rep("-", 65), collapse = "")))
  
  for (i in 1:nrow(summary_wide)) {
    message(sprintf("%-6d %11.2f%% %11.2f%% %11.2f%% %11.2f%%",
                    summary_wide$year[i],
                    summary_wide$`Bottom 33%`[i],
                    summary_wide$`Middle 33%`[i],
                    summary_wide$`Top 33% (excl. top 1%)`[i],
                    summary_wide$`Top 1%`[i]))
  }
  message("\n* Top 33% excludes the top 1% (shown separately)")
  
  message("\n=== ANALYSIS COMPLETE ===")
  message("Files created:")
  message("  - ", output_file)
  message("  - outputs/income_distribution_stacked_bars_2015_2025.png")
  message("  - outputs/income_distribution_100pct_stacked_2015_2025.png")
  
} else {
  message("ERROR: No results to analyze!")
}
