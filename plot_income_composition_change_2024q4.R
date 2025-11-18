#!/usr/bin/env Rscript
# =============================================================================
# Visualize Income Composition Changes (2024 Q4 Methodological Change)
# =============================================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)

outdir <- "outputs"
input_file <- file.path(outdir, "income_composition_by_quarter_decile.csv")

message("=== INCOME COMPOSITION VISUALIZATION ===\n")

if (!file.exists(input_file)) {
  stop("ERROR: Input file not found. Run analyze_income_composition_change_2024q4.R first!")
}

# Load data
data <- read_csv(input_file, show_col_types = FALSE)

message("Loaded ", nrow(data), " observations\n")

# Add pre/post 2024 Q4 indicator
data <- data %>%
  mutate(
    year_qtr = year + (quarter - 1) / 4,
    period_group = ifelse(year < 2024 | (year == 2024 & quarter < 4), 
                          "Pre-2024 Q4", "Post-2024 Q4")
  )

# ========================================
# PLOT 1: Time series by decile
# ========================================

message("Creating Plot 1: Time series of non-labor income %...\n")

p1 <- ggplot(data, aes(x = year_qtr, y = pct_non_labor, 
                       color = factor(decile), group = decile)) +
  geom_line(linewidth = 0.8) +
  geom_point(size = 1.5) +
  geom_vline(xintercept = 2024.75, linetype = "dashed", color = "red", linewidth = 1) +
  annotate("text", x = 2024.75, y = 50, label = "2024 Q4\nMethodology\nChange",
           hjust = -0.1, size = 3.5, color = "red") +
  scale_color_viridis_d(name = "Decile") +
  scale_x_continuous(breaks = seq(2023, 2025.5, 0.25),
                     labels = function(x) {
                       yr <- floor(x)
                       qtr <- round((x - yr) * 4 + 1)
                       paste0(yr, "\nQ", qtr)
                     }) +
  labs(
    title = "Non-Labor Income as % of Total Income by Decile",
    subtitle = "2024 Q4 methodological change: improved capture of non-job income",
    x = "Period",
    y = "Non-Labor Income (%)",
    caption = "Source: EPH-INDEC. Non-labor income = Total income - Main occupation income (P47T - P21)"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 11, color = "gray40"),
    legend.position = "right",
    panel.grid.minor = element_blank(),
    axis.text.x = element_text(size = 8),
    plot.caption = element_text(hjust = 0, size = 9, color = "gray50")
  )

plot1_file <- file.path(outdir, "income_composition_nonlabor_timeseries_by_decile.png")
ggsave(plot1_file, p1, width = 14, height = 8, dpi = 300, bg = "white")
message("✓ Saved: ", plot1_file)

# ========================================
# PLOT 2: Before vs After comparison
# ========================================

message("Creating Plot 2: Before vs After 2024 Q4...\n")

comparison_data <- data %>%
  group_by(decile, period_group) %>%
  summarise(
    mean_pct_labor = mean(pct_labor, na.rm = TRUE),
    mean_pct_non_labor = mean(pct_non_labor, na.rm = TRUE),
    .groups = 'drop'
  ) %>%
  pivot_longer(cols = c(mean_pct_labor, mean_pct_non_labor),
               names_to = "income_type",
               values_to = "percentage") %>%
  mutate(
    income_type = recode(income_type,
                         "mean_pct_labor" = "Labor Income",
                         "mean_pct_non_labor" = "Non-Labor Income")
  )

p2 <- ggplot(comparison_data, aes(x = factor(decile), y = percentage, 
                                   fill = income_type)) +
  geom_col(position = "stack", width = 0.8) +
  facet_wrap(~period_group, nrow = 1) +
  scale_fill_manual(
    values = c("Labor Income" = "#2E86AB", "Non-Labor Income" = "#F18F01"),
    name = "Income Source"
  ) +
  scale_y_continuous(limits = c(0, 100), breaks = seq(0, 100, 20)) +
  labs(
    title = "Income Composition: Before vs After 2024 Q4",
    subtitle = "Stacked: Labor + Non-Labor = 100%",
    x = "Income Decile",
    y = "Percentage of Total Income (%)",
    caption = "Source: EPH-INDEC"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 11, color = "gray40"),
    legend.position = "bottom",
    panel.grid.major.x = element_blank(),
    strip.text = element_text(face = "bold", size = 12),
    plot.caption = element_text(hjust = 0, size = 9, color = "gray50")
  )

plot2_file <- file.path(outdir, "income_composition_before_after_2024q4.png")
ggsave(plot2_file, p2, width = 12, height = 6, dpi = 300, bg = "white")
message("✓ Saved: ", plot2_file)

# ========================================
# PLOT 3: Change in non-labor income
# ========================================

message("Creating Plot 3: Change in non-labor income by decile...\n")

change_data <- data %>%
  group_by(decile, period_group) %>%
  summarise(mean_pct_non_labor = mean(pct_non_labor, na.rm = TRUE),
            .groups = 'drop') %>%
  pivot_wider(names_from = period_group, values_from = mean_pct_non_labor) %>%
  mutate(
    change = `Post-2024 Q4` - `Pre-2024 Q4`
  )

p3 <- ggplot(change_data, aes(x = factor(decile), y = change, fill = change > 0)) +
  geom_col(width = 0.7) +
  geom_hline(yintercept = 0, linetype = "solid", color = "black") +
  scale_fill_manual(
    values = c("TRUE" = "#27AE60", "FALSE" = "#E74C3C"),
    labels = c("TRUE" = "Increase", "FALSE" = "Decrease"),
    name = "Direction"
  ) +
  labs(
    title = "Change in Non-Labor Income Share (Post vs Pre 2024 Q4)",
    subtitle = "Percentage point difference in non-labor income as % of total income",
    x = "Income Decile",
    y = "Change (percentage points)",
    caption = "Positive = higher non-labor income share after 2024 Q4\nSource: EPH-INDEC"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 11, color = "gray40"),
    legend.position = "bottom",
    panel.grid.major.x = element_blank(),
    plot.caption = element_text(hjust = 0, size = 9, color = "gray50")
  )

plot3_file <- file.path(outdir, "income_composition_change_nonlabor_by_decile.png")
ggsave(plot3_file, p3, width = 10, height = 6, dpi = 300, bg = "white")
message("✓ Saved: ", plot3_file)

# ========================================
# SUMMARY
# ========================================

message("\n=== VISUALIZATION COMPLETE ===\n")
message("Generated 3 plots:")
message("  1. ", plot1_file)
message("  2. ", plot2_file)
message("  3. ", plot3_file)

message("\n=== KEY FINDINGS ===\n")
print(change_data %>% select(decile, `Pre-2024 Q4`, `Post-2024 Q4`, change))

message("\n✓ Done!")
