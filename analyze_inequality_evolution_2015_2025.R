# Analyze Income Inequality Evolution: Top 1% vs Bottom 50% (2015-2025)
# This script downloads EPH data for Q2 from 2015-2025 and analyzes income concentration

library(eph)
library(dplyr)
library(tidyr)
library(ggplot2)
library(Hmisc)

# Setup
outdir <- "outputs"
if (!dir.exists(outdir)) dir.create(outdir, recursive = TRUE)

# Weighted mean function
w_mean <- function(x, w) {
  weighted.mean(x, w, na.rm = TRUE)
}

# Years to analyze (Q2 for each year)
years <- 2015:2025
results_list <- list()

message("=== ANALYZING INCOME INEQUALITY EVOLUTION 2015-2025 ===\n")

for (year in years) {
  message("\n--- Processing ", year, " Q2 ---")
  
  tryCatch({
    # Download or load cached data
    cache_file <- file.path(outdir, paste0("eph_", year, "q2_individual.rds"))
    
    if (file.exists(cache_file)) {
      message("Loading cached data from ", cache_file)
      base <- readRDS(cache_file)
    } else {
      message("Downloading EPH data for ", year, " Q2...")
      base <- get_microdata(year = year, trimester = 2, type = "individual")
      saveRDS(base, cache_file)
      message("Cached data to ", cache_file)
    }
    
    # Check for required variables
    cols <- names(base)
    
    # Find income variable (IPCF is per capita family income)
    if ("IPCF" %in% cols) {
      income_var <- "IPCF"
    } else if ("ITF" %in% cols) {
      income_var <- "ITF"
      message("IPCF not found, using ITF")
    } else if ("P47T" %in% cols) {
      income_var <- "P47T"
      message("IPCF not found, using P47T (individual income)")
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
    
    # Filter valid data (IPCF >= 0, weight > 0)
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
    
    # Calculate target populations
    target_bottom50pct <- total_pop * 0.50
    target_top1pct <- total_pop * 0.01
    target_top10pct <- total_pop * 0.10
    
    # Assign groups based on cumulative population
    # Bottom 50%: first 50% of population
    sorted_data <- sorted_data %>%
      mutate(
        income_group = case_when(
          cumsum_weight <= target_bottom50pct ~ "bottom_50pct",
          cumsum_weight > (total_pop - target_top1pct) ~ "top_1pct",
          cumsum_weight > (total_pop - target_top10pct) ~ "top_10pct_excl_1pct",
          TRUE ~ "middle_40pct"
        )
      )
    
    # Calculate statistics for each group
    group_stats <- sorted_data %>%
      group_by(income_group) %>%
      summarise(
        population = sum(.data[[weight_var]]),
        mean_income = weighted.mean(.data[[income_var]], .data[[weight_var]]),
        median_income = Hmisc::wtd.quantile(.data[[income_var]], .data[[weight_var]], probs=0.5),
        min_income = min(.data[[income_var]]),
        max_income = max(.data[[income_var]]),
        total_income = sum(.data[[income_var]] * .data[[weight_var]]),
        .groups = 'drop'
      )
    
    # Calculate total income for share calculations
    total_income_all <- sum(sorted_data[[income_var]] * sorted_data[[weight_var]])
    
    group_stats <- group_stats %>%
      mutate(income_share_pct = total_income / total_income_all * 100)
    
    # Extract key metrics
    bottom50_mean <- group_stats %>% filter(income_group == "bottom_50pct") %>% pull(mean_income)
    top1_mean <- group_stats %>% filter(income_group == "top_1pct") %>% pull(mean_income)
    top1_share <- group_stats %>% filter(income_group == "top_1pct") %>% pull(income_share_pct)
    bottom50_share <- group_stats %>% filter(income_group == "bottom_50pct") %>% pull(income_share_pct)
    
    # Calculate ratio
    ratio_top1_to_bottom50 <- top1_mean / bottom50_mean
    
    message("Bottom 50% mean income: ", format(round(bottom50_mean), big.mark=","))
    message("Top 1% mean income: ", format(round(top1_mean), big.mark=","))
    message("Ratio (Top 1% / Bottom 50%): ", sprintf("%.1f", ratio_top1_to_bottom50), "x")
    message("Top 1% income share: ", sprintf("%.2f%%", top1_share))
    message("Bottom 50% income share: ", sprintf("%.2f%%", bottom50_share))
    
    # Store results
    results_list[[as.character(year)]] <- data.frame(
      year = year,
      quarter = 2,
      total_population = total_pop,
      bottom50_mean = bottom50_mean,
      bottom50_median = group_stats %>% filter(income_group == "bottom_50pct") %>% pull(median_income),
      bottom50_share = bottom50_share,
      top1_mean = top1_mean,
      top1_median = group_stats %>% filter(income_group == "top_1pct") %>% pull(median_income),
      top1_share = top1_share,
      ratio_top1_to_bottom50 = ratio_top1_to_bottom50,
      income_var = income_var,
      weight_var = weight_var,
      stringsAsFactors = FALSE
    )
    
  }, error = function(e) {
    message("ERROR processing ", year, ": ", e$message)
  })
}

# Combine all results
if (length(results_list) > 0) {
  results_df <- bind_rows(results_list)
  
  # Save results
  output_file <- file.path(outdir, "inequality_evolution_2015_2025_q2.csv")
  readr::write_csv(results_df, output_file)
  message("\n=== SAVED RESULTS TO ", output_file, " ===\n")
  
  # Print summary table
  message("\n=== INEQUALITY EVOLUTION SUMMARY (2015-2025 Q2) ===\n")
  message(sprintf("%-6s %12s %12s %10s %10s %10s", 
                  "Year", "Bottom 50%", "Top 1%", "Ratio", "Top1 Share", "Bot50 Share"))
  message(sprintf("%s", paste(rep("-", 75), collapse="")))
  
  for (i in 1:nrow(results_df)) {
    message(sprintf("%-6d %12s %12s %9.1fx %9.2f%% %11.2f%%",
                    results_df$year[i],
                    format(round(results_df$bottom50_mean[i]), big.mark=","),
                    format(round(results_df$top1_mean[i]), big.mark=","),
                    results_df$ratio_top1_to_bottom50[i],
                    results_df$top1_share[i],
                    results_df$bottom50_share[i]))
  }
  
  # Create visualizations
  message("\n=== CREATING VISUALIZATIONS ===\n")
  
  # Plot 1: Ratio over time
  p1 <- ggplot(results_df, aes(x=year, y=ratio_top1_to_bottom50)) +
    geom_line(color="#d62728", size=1.5) +
    geom_point(color="#d62728", size=3) +
    geom_text(aes(label=sprintf("%.1fx", ratio_top1_to_bottom50)), 
              vjust=-0.8, size=3.5) +
    labs(
      title="Income Inequality Evolution: Top 1% vs Bottom 50%",
      subtitle="How many times more the top 1% earns compared to the bottom 50% (EPH Q2 data)",
      x="Year",
      y="Ratio (Top 1% mean / Bottom 50% mean)",
      caption="Source: INDEC - EPH Continuous. Analysis based on IPCF (per capita family income) with PONDIH weights."
    ) +
    scale_x_continuous(breaks=years) +
    theme_light() +
    theme(
      plot.background = element_rect(fill = "white", color = NA),
      panel.background = element_rect(fill = "white", color = NA),
      plot.title = element_text(size=14, face="bold"),
      plot.subtitle = element_text(size=11),
      axis.text.x = element_text(angle=45, hjust=1),
      legend.background = element_rect(fill = "white", color = NA),
      panel.grid.minor = element_blank()
    )
  
  ggsave(file.path(outdir, "inequality_ratio_evolution_2015_2025.png"), 
         p1, width=12, height=7, dpi=300, bg = "white")
  message("Saved plot: inequality_ratio_evolution_2015_2025.png")
  
  # Plot 2: Income shares over time
  shares_long <- results_df %>%
    select(year, top1_share, bottom50_share) %>%
    pivot_longer(cols=c(top1_share, bottom50_share), 
                 names_to="group", values_to="share") %>%
    mutate(group = case_when(
      group == "top1_share" ~ "Top 1%",
      group == "bottom50_share" ~ "Bottom 50%"
    ))
  
  p2 <- ggplot(shares_long, aes(x=year, y=share, color=group, group=group)) +
    geom_line(size=1.5) +
    geom_point(size=3) +
    labs(
      title="Income Share Evolution: Top 1% vs Bottom 50%",
      subtitle="Percentage of total income held by each group (EPH Q2 data)",
      x="Year",
      y="Share of Total Income (%)",
      color="Group",
      caption="Source: INDEC - EPH Continuous"
    ) +
    scale_x_continuous(breaks=years) +
    scale_color_manual(values=c("Top 1%"="#d62728", "Bottom 50%"="#1f77b4")) +
    theme_light() +
    theme(
      plot.background = element_rect(fill = "white", color = NA),
      panel.background = element_rect(fill = "white", color = NA),
      plot.title = element_text(size=14, face="bold"),
      plot.subtitle = element_text(size=11),
      axis.text.x = element_text(angle=45, hjust=1),
      legend.background = element_rect(fill = "white", color = NA),
      panel.grid.minor = element_blank(),
      legend.position = "right"
    )
  
  ggsave(file.path(outdir, "income_shares_evolution_2015_2025.png"), 
         p2, width=12, height=7, dpi=300, bg = "white")
  message("Saved plot: income_shares_evolution_2015_2025.png")
  
  # Plot 3: Mean incomes over time (absolute values)
  incomes_long <- results_df %>%
    select(year, bottom50_mean, top1_mean) %>%
    pivot_longer(cols=c(bottom50_mean, top1_mean), 
                 names_to="group", values_to="mean_income") %>%
    mutate(group = case_when(
      group == "top1_mean" ~ "Top 1%",
      group == "bottom50_mean" ~ "Bottom 50%"
    ))
  
  p3 <- ggplot(incomes_long, aes(x=year, y=mean_income, color=group, group=group)) +
    geom_line(size=1.5) +
    geom_point(size=3) +
    labs(
      title="Mean Income Evolution by Group",
      subtitle="Mean per capita family income (IPCF) in current pesos (EPH Q2 data)",
      x="Year",
      y="Mean Income (pesos)",
      color="Group",
      caption="Source: INDEC - EPH Continuous. Note: Values in current pesos, not adjusted for inflation."
    ) +
    scale_x_continuous(breaks=years) +
    scale_y_continuous(labels=scales::comma) +
    scale_color_manual(values=c("Top 1%"="#d62728", "Bottom 50%"="#1f77b4")) +
    theme_light() +
    theme(
      plot.background = element_rect(fill = "white", color = NA),
      panel.background = element_rect(fill = "white", color = NA),
      plot.title = element_text(size=14, face="bold"),
      plot.subtitle = element_text(size=11),
      axis.text.x = element_text(angle=45, hjust=1),
      legend.background = element_rect(fill = "white", color = NA),
      panel.grid.minor = element_blank(),
      legend.position = "right"
    )
  
  ggsave(file.path(outdir, "mean_incomes_evolution_2015_2025.png"), 
         p3, width=12, height=7, dpi=300, bg = "white")
  message("Saved plot: mean_incomes_evolution_2015_2025.png")
  
  message("\n=== ANALYSIS COMPLETE ===")
  message("Results saved to: ", output_file)
  message("Plots saved to outputs/ directory")
  
} else {
  message("ERROR: No results to analyze!")
}
