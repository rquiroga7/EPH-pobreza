#!/usr/bin/env Rscript
# =============================================================================
# Visualize Poverty Comparison Across Three Baskets
# =============================================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)
library(scales)

# Load results
poverty_data <- read_csv("data/poverty_three_baskets_comparison.csv", 
                         show_col_types = FALSE,
                         col_types = cols(periodo = col_character()))  # Force periodo as character

# Create output directory
if (!dir.exists("outputs")) dir.create("outputs")

# Prepare data for plotting
plot_data <- poverty_data %>%
  mutate(
    # Convert periodo "2023.1" to numeric: year + (quarter-1)/4
    # So 2023.1 -> 2023.0, 2023.2 -> 2023.25, 2023.3 -> 2023.5, 2023.4 -> 2023.75
    year = as.integer(sub("\\..*", "", periodo)),
    quarter = as.integer(sub(".*\\.", "", periodo)),
    year_quarter = year + (quarter - 1) / 4,
    method = ifelse(adjusted, "Adjusted (SIPA+CEDLAS)", "Raw EPH"),
    basket_label = case_when(
      basket == "INDEC" ~ "INDEC",
      basket == "ENGHO 2004" ~ "ENGHO 2004",
      basket == "ENGHO 2017" ~ "ENGHO 2017"
    )
  )

# Color palette
colors <- c(
  "INDEC" = "#4d4d4d",
  "ENGHO 2004" = "#fdae61",
  "ENGHO 2017" = "#d7191c"
)

# =============================================================================
# 1. Time series - INDEC and ENGHO 2017 only
# =============================================================================

# Filter data from 2018q2 onwards, exclude ENGHO 2004
plot_data_2018 <- plot_data %>%
  filter(year_quarter >= 2018.25, basket != "ENGHO 2004") %>%
  mutate(
    basket_method = paste(basket_label, method, sep = " - ")
  )

p1 <- ggplot(plot_data_2018, 
             aes(x = year_quarter, y = poverty_rate, 
                 color = basket_label,
                 group = basket_method)) +
  geom_line(linewidth = 1.1) +
  geom_point(aes(shape = method, fill = ifelse(adjusted, "white", basket_label)), 
             size = 3.5, stroke = 1.2) +
  scale_color_manual(values = colors) +
  scale_fill_manual(values = c(colors, "white" = "white"), na.value = NA) +
  scale_shape_manual(
    values = c("Raw EPH" = 21, "Adjusted (SIPA+CEDLAS)" = 21),
    labels = c("Raw EPH" = "Ingresos EPH", "Adjusted (SIPA+CEDLAS)" = "Ingresos EPH corregidos por subdeclaración")
  ) +
  scale_x_continuous(breaks = seq(2018.25, 2025.75, 0.5),
                    labels = function(x) {
                      year <- floor(x)
                      quarter <- round((x - year) * 4) + 1
                      ifelse(quarter == 1 | quarter == 3,
                             paste0(year, " T", quarter),
                             paste0("T", quarter))
                    }) +
  scale_y_continuous(labels = function(x) paste0(x, "%"),
                    limits = c(20, 70),
                    breaks = seq(20, 70, 10)) +
  labs(
    title = "Tasas de Pobreza: INDEC vs ENGHO 2017 (2018T2-2025)",
    subtitle = "Metodología EPH con y sin ajuste por subdeclaración de ingresos",
    x = "Período",
    y = "Tasa de Pobreza (%)",
    color = "Canasta de Pobreza",
    fill = "Canasta de Pobreza",
    shape = "Método",
    caption = "Fuente: EPH (INDEC), canastas reconstruidas a partir de IPC y datos ENGHO. ENGHO 2017 utiliza patrones de consumo 2017-2018.\nAjuste por subdeclaración de ingresos: Corrección móvil basada en comparación de salarios formales EPH vs. SIPA (OEDE)\ny coeficientes CEDLAS de Albina et al. (2024), siguiendo metodología de Equilibra DT8. Corrige subdeclaración de ingresos laborales."
  ) +
  theme_light(base_size=16) +
  theme(
    plot.title = element_text(size = 16, face = "bold"),
    plot.subtitle = element_text(size = 11, margin = margin(b = 15)),
    axis.text = element_text(size = 10),
    axis.text.x = element_text(angle = 45, hjust = 1),
    axis.title = element_text(size = 13, face = "bold"),
    legend.position = "bottom",
    legend.box = "vertical",
    legend.title = element_text(face = "bold", size = 11),
    legend.text = element_text(size = 10),
    panel.grid.minor = element_blank(),
    plot.caption = element_text(size = 8, hjust = 0, margin = margin(t = 10))
  ) +
  guides(
    color = guide_legend(order = 1, nrow = 1, override.aes = list(shape = 21, size = 4)),
    fill = "none",
    shape = guide_legend(
      order = 2, 
      nrow = 1, 
      override.aes = list(
        size = 4, 
        shape = 21,
        fill = c("Ingresos EPH corregidos" = "white", "Ingresos EPH" = "black"),
        color = "black"
      )
    )
  )

ggsave("outputs/poverty_three_baskets_timeseries.png",
       p1, width = 14, height = 8, dpi = 300, bg = "white")
message("✓ Saved: outputs/poverty_three_baskets_timeseries.png")

# =============================================================================
# 2. Focus on raw data only - cleaner comparison
# =============================================================================

p2 <- plot_data %>%
  filter(!adjusted) %>%
  ggplot(aes(x = year_quarter, y = poverty_rate, 
            color = basket_label, group = basket_label)) +
  geom_line(linewidth = 1.3) +
  geom_point(size = 3, alpha = 0.8) +
  scale_color_manual(values = colors) +
  scale_x_continuous(breaks = seq(2023, 2025.75, 0.25),
                    labels = function(x) {
                      year <- floor(x)
                      quarter <- round((x - year) * 4) + 1
                      paste0(year, " Q", quarter)
                    }) +
  scale_y_continuous(labels = function(x) paste0(x, "%"),
                    limits = c(25, 65)) +
  labs(
    title = "Poverty Rates by Basket Choice (Raw EPH Data, 2023-2025)",
    subtitle = "ENGHO 2017 basket shows 8 pp higher poverty on average vs INDEC/ENGHO 2004",
    x = "Period",
    y = "Poverty Rate (%)",
    color = "Poverty Basket",
    caption = "Source: EPH (INDEC), reconstructed baskets from IPC and ENGHO data\nNo income adjustments applied (raw survey data)"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(size = 16, face = "bold"),
    plot.subtitle = element_text(size = 12, margin = margin(b = 15)),
    axis.text = element_text(size = 11),
    axis.title = element_text(size = 13, face = "bold"),
    legend.position = "bottom",
    legend.title = element_text(face = "bold", size = 11),
    legend.text = element_text(size = 10),
    panel.grid.minor = element_blank(),
    plot.caption = element_text(size = 9, hjust = 0, margin = margin(t = 10)),
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA)
  )

ggsave("outputs/poverty_three_baskets_raw_only.png",
       p2, width = 12, height = 7, dpi = 300, bg = "white")
message("✓ Saved: outputs/poverty_three_baskets_raw_only.png")

# =============================================================================
# 3. Bar chart - Most recent period (2025.2)
# =============================================================================

p3 <- plot_data %>%
  filter(periodo == "2025.2") %>%
  ggplot(aes(x = basket_label, y = poverty_rate, fill = method)) +
  geom_bar(stat = "identity", position = "dodge", width = 0.7) +
  geom_text(aes(label = sprintf("%.1f%%", poverty_rate)),
           position = position_dodge(width = 0.7),
           vjust = -0.5, size = 4) +
  scale_fill_manual(values = c("Raw EPH" = "#2c7bb6", 
                               "Adjusted (SIPA+CEDLAS)" = "#fdae61")) +
  scale_y_continuous(labels = function(x) paste0(x, "%"),
                    limits = c(0, 50),
                    expand = c(0, 0)) +
  labs(
    title = "Poverty Rates: 2025 Q2 (Most Recent)",
    subtitle = "Comparison of basket choice and income adjustment methods",
    x = "Poverty Basket",
    y = "Poverty Rate (%)",
    fill = "Method",
    caption = "Source: EPH (INDEC), reconstructed baskets, SIPA (OEDE), CEDLAS methodology"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(size = 16, face = "bold"),
    plot.subtitle = element_text(size = 12, margin = margin(b = 15)),
    axis.text = element_text(size = 11),
    axis.text.x = element_text(angle = 15, hjust = 1),
    axis.title = element_text(size = 13, face = "bold"),
    legend.position = "bottom",
    legend.title = element_text(face = "bold", size = 11),
    legend.text = element_text(size = 10),
    panel.grid.major.x = element_blank(),
    panel.grid.minor = element_blank(),
    plot.caption = element_text(size = 9, hjust = 0, margin = margin(t = 10)),
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA)
  )

ggsave("outputs/poverty_three_baskets_2025q2.png",
       p3, width = 10, height = 7, dpi = 300, bg = "white")
message("✓ Saved: outputs/poverty_three_baskets_2025q2.png")

# =============================================================================
# 4. Smoothed semestral (2-quarter average) time series with labels
# =============================================================================

# Create semestral averages (rolling 2-quarter average)
# Exclude ENGHO 2004 from this plot, start from 2018q2
semestral_data <- plot_data %>%
  filter(year_quarter >= 2018.25, basket != "ENGHO 2004") %>%
  arrange(basket, adjusted, year, quarter) %>%
  group_by(basket, adjusted) %>%
  mutate(
    # Calculate 2-quarter rolling average (current + next quarter) / 2
    poverty_rate_smooth = (poverty_rate + lead(poverty_rate, 1)) / 2,
    year_quarter_smooth = year_quarter + 0.125  # Center between two quarters
  ) %>%
  ungroup() %>%
  filter(!is.na(poverty_rate_smooth)) %>%  # Remove last quarter which has no next
  mutate(
    method = ifelse(adjusted, "Adjusted (SIPA+CEDLAS)", "Raw EPH"),
    basket_label = case_when(
      basket == "INDEC" ~ "INDEC",
      basket == "ENGHO 2004" ~ "ENGHO 2004",
      basket == "ENGHO 2017" ~ "ENGHO 2017"
    ),
    basket_method = paste(basket_label, method, sep = " - ")
  )

# Define label points: 2019q2-q3, 2023q2-q3, 2024q1-q2, 2024q4-2025q1, 2025q1-q2 (last point)
# For INDEC Raw and ENGHO 2017 Adjusted
label_points <- semestral_data %>%
  filter(
    (basket == "INDEC" & !adjusted) |
    (basket == "ENGHO 2017" & adjusted)
  ) %>%
  filter(
    (year == 2019 & quarter == 2) |   # 2019q2-q3 average
    (year == 2023 & quarter == 2) |   # 2023q2-q3 average
    (year == 2024 & quarter == 1) |   # 2024q1-q2 average
    (year == 2024 & quarter == 4) |   # 2024q4-2025q1 average
    (year == 2025 & quarter == 1)     # 2025q1-q2 average (last point)
  ) %>%
  mutate(
    label_text = sprintf("%.1f", poverty_rate_smooth),
    # INDEC labels below, ENGHO 2017 labels above
    # Move 2024 INDEC labels further down (vjust=3.5) to avoid overlap
    label_vjust = case_when(
      basket == "INDEC" & year == 2024 & quarter == 1 ~ 4.5,  # 2024q1-q2 label even lower
      basket == "INDEC" ~ 2.2,
      TRUE ~ -1.2  # ENGHO 2017 labels above
    ),
    # Create period label for better context
    period_label = case_when(
      year == 2019 & quarter == 2 ~ "2019 S2",
      year == 2023 & quarter == 2 ~ "2023 S2",
      year == 2024 & quarter == 1 ~ "2024 S1",
      year == 2024 & quarter == 4 ~ "2025 S1",
      year == 2025 & quarter == 1 ~ "2025 S2"
    )
  )

p4_smooth <- ggplot(semestral_data, 
                    aes(x = year_quarter_smooth, y = poverty_rate_smooth,
                        color = basket_label,
                        group = basket_method)) +
  geom_line(linewidth = 1.1) +
  geom_point(aes(shape = method, fill = ifelse(adjusted, "white", basket_label)), 
             size = 3.5, stroke = 1.2) +
  # Add labels for specific points with vjust based on basket
  geom_text(data = label_points,
            aes(label = label_text, vjust = label_vjust),
            size = 3.5,
            fontface = "bold",
            show.legend = FALSE) +
  scale_color_manual(values = colors) +
  scale_fill_manual(values = c(colors, "white" = "white"), na.value = NA) +
  scale_shape_manual(
    values = c("Raw EPH" = 21, "Adjusted (SIPA+CEDLAS)" = 21),
    labels = c("Raw EPH" = "Ingresos EPH", "Adjusted (SIPA+CEDLAS)" = "Ingresos EPH corregidos")
  ) +
  scale_x_continuous(breaks = seq(2018, 2025, 1),
                    labels = function(x) as.character(as.integer(x))) +
  scale_y_continuous(labels = function(x) paste0(x, "%"),
                    limits = c(20, 70),
                    breaks = seq(20, 70, 10)) +
  labs(
    title = "Tasas de Pobreza: Promedios Semestrales Suavizados (2018T2-2025)",
    subtitle = "Promedio móvil de 2 trimestres. Metodología EPH con y sin ajuste por subdeclaración",
    x = "Año",
    y = "Tasa de Pobreza (%)",
    color = "Canasta de Pobreza",
    fill = "Canasta de Pobreza",
    shape = "Método",
    caption = "Fuente: EPH (INDEC), canastas reconstruidas a partir de IPC y datos ENGHO. Cada punto representa el promedio de dos trimestres consecutivos.\nEtiquetas muestran INDEC (sin ajustar) y ENGHO 2017 (ajustado) en períodos clave. Ajuste por subdeclaración: Corrección móvil basada\nen comparación de salarios formales EPH vs. SIPA (OEDE) y coeficientes CEDLAS de Albina et al. (2024), siguiendo metodología de Equilibra DT8."
  ) +
  theme_light(base_size=16) +
  theme(
    plot.title = element_text(size = 16, face = "bold"),
    plot.subtitle = element_text(size = 12, margin = margin(b = 15)),
    axis.text = element_text(size = 12),
    axis.title = element_text(size = 14, face = "bold"),
    legend.position = "bottom",
    legend.box = "vertical",
    legend.title = element_text(face = "bold", size = 13),
    legend.text = element_text(size = 12),
    panel.grid.minor = element_blank(),
    plot.caption = element_text(size = 10, hjust = 0, margin = margin(t = 10))
  ) +
  guides(
    color = guide_legend(order = 1, nrow = 1, override.aes = list(shape = 21, size = 4)),
    fill = "none",
    shape = guide_legend(
      order = 2, 
      nrow = 1, 
      override.aes = list(
        size = 4, 
        shape = 21,
        fill = c("Ingresos EPH corregidos" = "white", "Ingresos EPH" = "black"),
        color = "black"
      )
    )
  )

ggsave("outputs/poverty_three_baskets_semestral_smooth.png",
       p4_smooth, width = 12, height = 8, dpi = 300, bg = "white")
message("✓ Saved: outputs/poverty_three_baskets_semestral_smooth.png")

# =============================================================================
# 5. Difference plot - ENGHO 2017 vs INDEC
# =============================================================================

diff_data <- plot_data %>%
  select(periodo, year_quarter, basket_label, method, poverty_rate) %>%
  filter(basket_label %in% c("INDEC", "ENGHO 2017")) %>%
  pivot_wider(names_from = basket_label, values_from = poverty_rate) %>%
  mutate(
    difference = `ENGHO 2017` - `INDEC`
  )

p5 <- ggplot(diff_data, aes(x = year_quarter, y = difference, 
                            color = method, group = method)) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "gray40", linewidth = 0.8) +
  geom_line(linewidth = 1.2) +
  geom_point(size = 3, alpha = 0.8) +
  scale_color_manual(values = c("Raw EPH" = "#2c7bb6", 
                               "Adjusted (SIPA+CEDLAS)" = "#fdae61")) +
  scale_x_continuous(breaks = seq(2023, 2025.75, 0.25),
                    labels = function(x) {
                      year <- floor(x)
                      quarter <- round((x - year) * 4) + 1
                      paste0(year, " Q", quarter)
                    }) +
  scale_y_continuous(labels = function(x) sprintf("%+.1f pp", x),
                    breaks = seq(0, 12, 2)) +
  labs(
    title = "Basket Sensitivity: ENGHO 2017 vs INDEC",
    subtitle = "Percentage point difference in poverty rate (positive = ENGHO 2017 shows more poverty)",
    x = "Period",
    y = "Difference in Poverty Rate (pp)",
    color = "Method",
    caption = "Source: EPH (INDEC), reconstructed baskets\nENGHO 2017 uses 2017-2018 consumption patterns; INDEC uses 2004-2005 patterns"
  ) +
  theme_minimal() +
  theme(
    plot.title = element_text(size = 16, face = "bold"),
    plot.subtitle = element_text(size = 12, margin = margin(b = 15)),
    axis.text = element_text(size = 11),
    axis.title = element_text(size = 13, face = "bold"),
    legend.position = "bottom",
    legend.title = element_text(face = "bold", size = 11),
    legend.text = element_text(size = 10),
    panel.grid.minor = element_blank(),
    plot.caption = element_text(size = 9, hjust = 0, margin = margin(t = 10)),
    plot.background = element_rect(fill = "white", color = NA),
    panel.background = element_rect(fill = "white", color = NA)
  )

ggsave("outputs/poverty_basket_difference.png",
       p5, width = 12, height = 7, dpi = 300, bg = "white")
message("✓ Saved: outputs/poverty_basket_difference.png")

# =============================================================================
# 6. Summary statistics table
# =============================================================================

summary_stats <- plot_data %>%
  group_by(basket_label, method) %>%
  summarise(
    mean_poverty = mean(poverty_rate),
    sd_poverty = sd(poverty_rate),
    min_poverty = min(poverty_rate),
    max_poverty = max(poverty_rate),
    .groups = "drop"
  )

cat("\n=== SUMMARY STATISTICS ===\n\n")
print(summary_stats, n = Inf)

# Calculate basket differences
basket_impact <- plot_data %>%
  filter(!adjusted) %>%
  select(periodo, basket_label, poverty_rate) %>%
  pivot_wider(names_from = basket_label, values_from = poverty_rate) %>%
  mutate(
    diff_2017_vs_indec = `ENGHO 2017` - `INDEC`,
    diff_2017_vs_2004 = `ENGHO 2017` - `ENGHO 2004`,
    diff_2004_vs_indec = `ENGHO 2004` - `INDEC`
  )

cat("\n=== BASKET COMPARISON (Raw Data) ===\n\n")
cat(sprintf("ENGHO 2017 vs INDEC (mean): %+.1f pp\n", 
            mean(basket_impact$diff_2017_vs_indec)))
cat(sprintf("ENGHO 2017 vs INDEC (range): %.1f to %.1f pp\n", 
            min(basket_impact$diff_2017_vs_indec), 
            max(basket_impact$diff_2017_vs_indec)))
cat(sprintf("\nENGHO 2017 vs ENGHO 2004 (mean): %+.1f pp\n", 
            mean(basket_impact$diff_2017_vs_2004)))
cat(sprintf("\nENGHO 2004 vs INDEC (mean): %+.1f pp\n", 
            mean(basket_impact$diff_2004_vs_indec)))

cat("\n=== VISUALIZATION COMPLETE ===\n")
cat("Created 5 plots:\n")
cat("  1. outputs/poverty_three_baskets_timeseries.png (faceted by method)\n")
cat("  2. outputs/poverty_three_baskets_raw_only.png (raw data only)\n")
cat("  3. outputs/poverty_three_baskets_2025q2.png (latest period bar chart)\n")
cat("  4. outputs/poverty_three_baskets_semestral_smooth.png (smoothed semestral with labels)\n")
cat("  5. outputs/poverty_basket_difference.png (ENGHO 2017 vs INDEC)\n")
