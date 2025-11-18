#!/usr/bin/env Rscript
# =============================================================================
# Visualize Income Composition - Bottom 4 Deciles
# Focus on detecting breakpoint in non-labor income
# =============================================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)

outdir <- "outputs"
input_file <- file.path(outdir, "income_composition_bottom4_deciles.csv")

message("=== INCOME COMPOSITION VISUALIZATION - BOTTOM 4 DECILES ===\n")

if (!file.exists(input_file)) {
  stop("ERROR: Input file not found. Run analyze_income_composition_bottom4_deciles.R first!")
}

# Load data
data <- read_csv(input_file, show_col_types = FALSE)

message("Loaded ", nrow(data), " observations\n")

# ========================================
# PLOT 1: Non-labor income % by decile over time
# ========================================

message("Creating Plot 1: Non-labor income % time series by decile...\n")

p1 <- ggplot(data, aes(x = year_qtr, y = pct_non_labor, 
                       color = factor(decile), group = decile)) +
  geom_line(linewidth = 1.2) +
  geom_point(size = 2.5) +
  geom_vline(xintercept = 2024.75, linetype = "dashed", color = "red", linewidth = 0.8, alpha = 0.7) +
  geom_vline(xintercept = 2025, linetype = "dashed", color = "blue", linewidth = 0.8, alpha = 0.7) +
  annotate("text", x = 2024.75, y = 52, label = "2024 Q4", 
           hjust = -0.1, size = 3, color = "red") +
  annotate("text", x = 2025, y = 49, label = "2025 Q1", 
           hjust = -0.1, size = 3, color = "blue") +
  scale_color_viridis_d(name = "Decile\n(Bottom 40%)", option = "plasma") +
  scale_x_continuous(
    breaks = seq(2023, 2025.5, 0.25),
    labels = function(x) {
      yr <- floor(x)
      qtr <- round((x - yr) * 4 + 1)
      ifelse((x - yr) * 4 + 1 == 1, paste0(yr, "\nQ1"), paste0("Q", qtr))
    }
  ) +
  scale_y_continuous(limits = c(25, 55), breaks = seq(25, 55, 5)) +
  labs(
    title = "Non-Labor Income Share: Bottom 4 Deciles (Poorest 40%)",
    subtitle = "Testing for methodological breakpoint in 2024 Q4 or 2025 Q1",
    x = "Quarter",
    y = "Non-Labor Income (% of Total Income)",
    caption = "Non-labor income = Pensions + Other (transfers, capital income, etc.)\nLabor income = Main occupation earnings (P21, includes annualized aguinaldo)\nSource: EPH-INDEC"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 11, color = "gray40"),
    legend.position = "right",
    panel.grid.minor = element_blank(),
    axis.text.x = element_text(size = 9),
    plot.caption = element_text(hjust = 0, size = 8, color = "gray50")
  )

plot1_file <- file.path(outdir, "income_composition_bottom4_timeseries.png")
ggsave(plot1_file, p1, width = 12, height = 7, dpi = 300, bg = "white")
message("✓ Saved: ", plot1_file)

# ========================================
# PLOT 2: Average across bottom 4 deciles
# ========================================

message("Creating Plot 2: Average non-labor income (combined bottom 4 deciles)...\n")

avg_data <- data %>%
  group_by(year, quarter, year_qtr) %>%
  summarise(
    avg_non_labor = weighted.mean(pct_non_labor, n_households, na.rm = TRUE),
    avg_pension = weighted.mean(pct_pension, n_households, na.rm = TRUE),
    avg_other = weighted.mean(pct_other_non_labor, n_households, na.rm = TRUE),
    .groups = 'drop'
  ) %>%
  mutate(
    period_group = case_when(
      year_qtr < 2024.75 ~ "Pre-2024 Q4",
      year_qtr >= 2024.75 & year_qtr < 2025 ~ "2024 Q4",
      year_qtr >= 2025 ~ "Post-2025 Q1"
    )
  )

# Calculate pre/post means for reference lines
pre_mean <- mean(avg_data$avg_non_labor[avg_data$year_qtr < 2024.75])
post_2024q4_mean <- mean(avg_data$avg_non_labor[avg_data$year_qtr >= 2024.75])
post_2025q1_mean <- mean(avg_data$avg_non_labor[avg_data$year_qtr >= 2025])

p2 <- ggplot(avg_data, aes(x = year_qtr, y = avg_non_labor)) +
  geom_hline(yintercept = pre_mean, linetype = "dotted", color = "gray50", linewidth = 0.8) +
  geom_hline(yintercept = post_2025q1_mean, linetype = "dotted", color = "blue", linewidth = 0.8) +
  geom_line(linewidth = 1.5, color = "#2E86AB") +
  geom_point(aes(fill = period_group), size = 4, shape = 21, color = "white", stroke = 1.5) +
  geom_vline(xintercept = 2024.75, linetype = "dashed", color = "red", linewidth = 0.8, alpha = 0.5) +
  geom_vline(xintercept = 2025, linetype = "dashed", color = "blue", linewidth = 0.8, alpha = 0.5) +
  annotate("text", x = 2023.2, y = pre_mean + 0.5, 
           label = sprintf("Pre-2024 Q4\nMean: %.1f%%", pre_mean), 
           size = 3, color = "gray50", hjust = 0) +
  annotate("text", x = 2025.1, y = post_2025q1_mean + 0.5, 
           label = sprintf("Post-2025 Q1\nMean: %.1f%%", post_2025q1_mean), 
           size = 3, color = "blue", hjust = 0) +
  scale_fill_manual(
    values = c("Pre-2024 Q4" = "gray70", "2024 Q4" = "orange", "Post-2025 Q1" = "#27AE60"),
    name = "Period"
  ) +
  scale_x_continuous(
    breaks = seq(2023, 2025.5, 0.25),
    labels = function(x) {
      yr <- floor(x)
      qtr <- round((x - yr) * 4 + 1)
      paste0(yr, " Q", qtr)
    }
  ) +
  scale_y_continuous(limits = c(30, 42), breaks = seq(30, 42, 2)) +
  labs(
    title = "Average Non-Labor Income: Bottom 4 Deciles Combined",
    subtitle = "Weighted average across poorest 40% of households",
    x = "Quarter",
    y = "Non-Labor Income (% of Total Income)",
    caption = sprintf("Change: Pre-2024Q4 (%.1f%%) → Post-2025Q1 (%.1f%%) = +%.1f pp\nSource: EPH-INDEC",
                     pre_mean, post_2025q1_mean, post_2025q1_mean - pre_mean)
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 11, color = "gray40"),
    legend.position = "bottom",
    panel.grid.minor = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 9),
    plot.caption = element_text(hjust = 0, size = 9, color = "gray50")
  )

plot2_file <- file.path(outdir, "income_composition_bottom4_average.png")
ggsave(plot2_file, p2, width = 12, height = 7, dpi = 300, bg = "white")
message("✓ Saved: ", plot2_file)

# ========================================
# PLOT 3: Decomposition - Pension vs Other Non-Labor
# ========================================

message("Creating Plot 3: Pension vs Other non-labor income...\n")

decomp_data <- avg_data %>%
  select(year_qtr, avg_pension, avg_other) %>%
  pivot_longer(cols = c(avg_pension, avg_other),
               names_to = "income_type",
               values_to = "percentage") %>%
  mutate(
    income_type = recode(income_type,
                         "avg_pension" = "Pensions & Retirement",
                         "avg_other" = "Other Non-Labor\n(Transfers, Capital, etc.)")
  )

p3 <- ggplot(decomp_data, aes(x = year_qtr, y = percentage, 
                               color = income_type, group = income_type)) +
  geom_line(linewidth = 1.2) +
  geom_point(size = 2.5) +
  geom_vline(xintercept = 2024.75, linetype = "dashed", color = "red", linewidth = 0.8, alpha = 0.5) +
  geom_vline(xintercept = 2025, linetype = "dashed", color = "blue", linewidth = 0.8, alpha = 0.5) +
  scale_color_manual(
    values = c("Pensions & Retirement" = "#E74C3C", 
               "Other Non-Labor\n(Transfers, Capital, etc.)" = "#9B59B6"),
    name = "Income Component"
  ) +
  scale_x_continuous(
    breaks = seq(2023, 2025.5, 0.25),
    labels = function(x) {
      yr <- floor(x)
      qtr <- round((x - yr) * 4 + 1)
      paste0(yr, " Q", qtr)
    }
  ) +
  labs(
    title = "Non-Labor Income Decomposition: Bottom 4 Deciles",
    subtitle = "Separating pensions from other non-labor income sources",
    x = "Quarter",
    y = "Percentage of Total Income (%)",
    caption = "Pension income relatively stable (~2.5-3%)\nOther non-labor shows more variation\nSource: EPH-INDEC"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 11, color = "gray40"),
    legend.position = "bottom",
    panel.grid.minor = element_blank(),
    axis.text.x = element_text(angle = 45, hjust = 1, size = 9),
    plot.caption = element_text(hjust = 0, size = 9, color = "gray50")
  )

plot3_file <- file.path(outdir, "income_composition_bottom4_decomposition.png")
ggsave(plot3_file, p3, width = 12, height = 7, dpi = 300, bg = "white")
message("✓ Saved: ", plot3_file)

# ========================================
# SUMMARY
# ========================================

message("\n=== VISUALIZATION COMPLETE ===\n")
message("Generated 3 plots:")
message("  1. ", plot1_file)
message("  2. ", plot2_file)
message("  3. ", plot3_file)

message("\n=== STATISTICAL SUMMARY ===\n")
message(sprintf("Pre-2024 Q4 average:  %.2f%% (SD: %.2f%%)", pre_mean, sd(avg_data$avg_non_labor[avg_data$year_qtr < 2024.75])))
message(sprintf("Post-2025 Q1 average: %.2f%% (SD: %.2f%%)", post_2025q1_mean, sd(avg_data$avg_non_labor[avg_data$year_qtr >= 2025])))
message(sprintf("Change:               +%.2f pp", post_2025q1_mean - pre_mean))
message(sprintf("\nChange as %% of pre-period: +%.1f%%", (post_2025q1_mean - pre_mean) / pre_mean * 100))

message("\n✓ Done!")
