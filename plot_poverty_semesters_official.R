#!/usr/bin/env Rscript
# =============================================================================
# Poverty Visualization - Rolling Semesters (2016-2025)
# Official INDEC Methodology with Adult Equivalent Scales
# 
# Reads: outputs/poverty_rates_semesters_official_2016_2025.csv
# Creates: 3 PNG plots in outputs/ folder
# =============================================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)

# Setup
outdir <- "outputs"
input_file <- file.path(outdir, "poverty_rates_semesters_official_2016_2025.csv")

message("=== POVERTY VISUALIZATION - ROLLING SEMESTERS ===\n")

# Check if input file exists
if (!file.exists(input_file)) {
  stop("ERROR: Input file not found: ", input_file, 
       "\nPlease run analyze_poverty_semesters_official.R first!")
}

# Load data
message("Loading data from: ", input_file)
results_df <- read_csv(input_file, show_col_types = FALSE)

message("Loaded ", nrow(results_df), " records (", 
        nrow(results_df)/3, " semesters × 3 scenarios)\n")

# Prepare data for plotting
plot_data <- results_df %>%
  mutate(
    year_num = year + (semester - 1) * 0.25,  # Spread semesters within year
    scenario = factor(scenario, levels = c("Original EPH", "SIPA-adjusted", "Fully Adjusted"))
  )

# ========================================
# PLOT 1: TIME SERIES OF POVERTY RATES
# ========================================

message("Creating Plot 1: Time series of poverty rates...")

p1 <- ggplot(plot_data, aes(x = year_num, y = poverty_rate_pct, 
                             color = scenario, group = scenario)) +
  geom_line(linewidth = 1) +
  geom_point(size = 2, alpha = 0.7) +
  scale_color_manual(
    values = c("Original EPH" = "#2E86AB", 
               "SIPA-adjusted" = "#A23B72", 
               "Fully Adjusted" = "#F18F01"),
    name = "Scenario"
  ) +
  scale_x_continuous(
    breaks = seq(2016, 2025, 1),
    labels = seq(2016, 2025, 1)
  ) +
  scale_y_continuous(
    breaks = seq(0, 60, 5),
    limits = c(15, 60)
  ) +
  labs(
    title = "Poverty Rates by Semester (Official INDEC Methodology)",
    subtitle = "Rolling 6-month periods with adult equivalent scales",
    x = "Year",
    y = "Poverty Rate (%)",
    caption = "Source: EPH-INDEC. Original = official baskets; SIPA-adjusted = SIPA income correction;\nFully Adjusted = SIPA × CEDLAS top-coding coefficients"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 11, color = "gray40"),
    legend.position = "bottom",
    panel.grid.minor = element_blank(),
    panel.grid.major.x = element_line(color = "gray90"),
    plot.caption = element_text(hjust = 0, size = 9, color = "gray50")
  )

plot1_file <- file.path(outdir, "poverty_rates_semesters_timeseries_2016_2025.png")
ggsave(plot1_file, p1, width = 12, height = 7, dpi = 300, bg = "white")
message("✓ Saved: ", plot1_file)

# ========================================
# PLOT 2: DIFFERENCES FROM ORIGINAL EPH
# ========================================

message("Creating Plot 2: Differences from original EPH...")

diff_data <- results_df %>%
  select(year, semester, semester_label, scenario, poverty_rate_pct) %>%
  pivot_wider(names_from = scenario, values_from = poverty_rate_pct) %>%
  mutate(
    diff_sipa = `SIPA-adjusted` - `Original EPH`,
    diff_full = `Fully Adjusted` - `Original EPH`,
    year_num = year + (semester - 1) * 0.25
  ) %>%
  select(year, semester, semester_label, year_num, diff_sipa, diff_full) %>%
  pivot_longer(cols = c(diff_sipa, diff_full), 
               names_to = "adjustment", 
               values_to = "difference")

p2 <- ggplot(diff_data, aes(x = year_num, y = difference, 
                             color = adjustment, group = adjustment)) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "gray50") +
  geom_line(linewidth = 1) +
  geom_point(size = 2, alpha = 0.7) +
  scale_color_manual(
    values = c("diff_sipa" = "#A23B72", "diff_full" = "#F18F01"),
    labels = c("diff_sipa" = "SIPA-adjusted vs Original", 
               "diff_full" = "Fully Adjusted vs Original"),
    name = "Comparison"
  ) +
  scale_x_continuous(
    breaks = seq(2016, 2025, 1),
    labels = seq(2016, 2025, 1)
  ) +
  labs(
    title = "Poverty Rate Adjustments (Difference from Official EPH)",
    subtitle = "Percentage point differences by semester",
    x = "Year",
    y = "Difference (percentage points)",
    caption = "Positive values = higher poverty than official EPH; Negative = lower poverty"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 11, color = "gray40"),
    legend.position = "bottom",
    panel.grid.minor = element_blank(),
    panel.grid.major.x = element_line(color = "gray90"),
    plot.caption = element_text(hjust = 0, size = 9, color = "gray50")
  )

plot2_file <- file.path(outdir, "poverty_rates_semesters_differences_2016_2025.png")
ggsave(plot2_file, p2, width = 12, height = 7, dpi = 300, bg = "white")
message("✓ Saved: ", plot2_file)

# ========================================
# PLOT 3: SELECTED YEARS COMPARISON
# ========================================

message("Creating Plot 3: Selected years comparison...")

selected_years <- c(2016, 2019, 2020, 2021, 2024, 2025)
plot_data_selected <- plot_data %>%
  filter(year %in% selected_years) %>%
  mutate(
    semester_label_short = paste0("S", semester, " ", year)
  )

p3 <- ggplot(plot_data_selected, 
             aes(x = semester_label_short, y = poverty_rate_pct, 
                 fill = scenario)) +
  geom_col(position = "dodge", width = 0.7) +
  scale_fill_manual(
    values = c("Original EPH" = "#2E86AB", 
               "SIPA-adjusted" = "#A23B72", 
               "Fully Adjusted" = "#F18F01"),
    name = "Scenario"
  ) +
  facet_wrap(~year, scales = "free_x", nrow = 2) +
  labs(
    title = "Poverty Rates: Selected Years Comparison",
    subtitle = "Official INDEC methodology with different income adjustments",
    x = "Semester",
    y = "Poverty Rate (%)"
  ) +
  theme_minimal(base_size = 11) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 11, color = "gray40"),
    legend.position = "bottom",
    panel.grid.major.x = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1),
    strip.text = element_text(face = "bold", size = 12)
  )

plot3_file <- file.path(outdir, "poverty_rates_semesters_selected_years.png")
ggsave(plot3_file, p3, width = 14, height = 8, dpi = 300, bg = "white")
message("✓ Saved: ", plot3_file)

# ========================================
# SUMMARY
# ========================================

message("\n=== VISUALIZATION COMPLETE ===\n")
message("Generated 3 plots:")
message("  1. ", plot1_file)
message("  2. ", plot2_file)
message("  3. ", plot3_file)

# Print key statistics
message("\n=== KEY STATISTICS ===")

key_periods <- results_df %>%
  filter((year == 2025 & semester %in% c(1, 2)) | 
         (year == 2024 & semester == 4)) %>%
  select(year, semester, semester_label, scenario, poverty_rate_pct) %>%
  pivot_wider(names_from = scenario, values_from = poverty_rate_pct) %>%
  arrange(year, semester)

if (nrow(key_periods) > 0) {
  message("\nRecent semesters:")
  for (i in seq_len(nrow(key_periods))) {
    message(sprintf("  %s:", key_periods$semester_label[i]))
    message(sprintf("    Original EPH:     %5.2f%%", key_periods$`Original EPH`[i]))
    message(sprintf("    SIPA-adjusted:    %5.2f%%", key_periods$`SIPA-adjusted`[i]))
    message(sprintf("    Fully Adjusted:   %5.2f%%", key_periods$`Fully Adjusted`[i]))
  }
}

message("\n✓ Done!")
