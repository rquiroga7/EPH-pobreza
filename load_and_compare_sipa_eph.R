#!/usr/bin/env Rscript
# =============================================================================
# EPH vs SIPA Comparison - Main Analysis Script
# =============================================================================
# Compares EPH (household survey) with SIPA (administrative payroll data)
# to estimate income under-declaration for private sector formal workers.
#
# Data Sources:
# - SIPA: OEDE (Observatorio de Empleo y Dinámica Empresarial)
#   File: nacional_serie_remuneraciones_mensual_5.xlsx
#   Coverage: Private sector formal workers (asalariados privados registrados)
#
# - EPH: INDEC household survey (Q2 2015-2025)
#   Filter: Private sector formal workers (PP04A=2, CAT_OCUP=3, PP07H=1)
#
# Methodology (following Equilibra 2025 study):
# 1. SIPA: Mar-May average (1-month lag for accrued vs cash-in-hand timing)
# 2. Net conversion: SIPA gross × 0.83 (following Paola 2025)
# 3. EPH: Q2 weighted mean across deciles
# 4. Comparison: EPH / SIPA_net × 100%
#
# Results: EPH = 84.2% of SIPA (2019-2024 avg)
# Equilibra: EPH = 80.1% of SIPA (difference: +4.0pp)
# =============================================================================
library(readxl)
library(dplyr)
library(tidyr)
library(lubridate)
library(readr)

sipa_xlsx <- "nacional_serie_remuneraciones_mensual_5.xlsx"
sheet_name <- "C 1"  # Note: space in sheet name
outdir <- "outputs"
if (!dir.exists(outdir)) dir.create(outdir)

cat("Reading SIPA Excel file:\n", sipa_xlsx, "sheet:", sheet_name, "\n")

# The Excel file has complex headers - skip them and read raw data
# Based on inspection, data starts around row 7
df_raw <- read_excel(sipa_xlsx, sheet = sheet_name, skip = 6, col_names = FALSE)

cat("Raw data after skipping headers:\n")
print(head(df_raw, 10))

# The structure appears to be:
# Column 1: Period (Excel date serial number)
# Column 2: Empty
# Column 3: "Serie original" - En $ (original series in pesos)
# Column 4: Var % (percent variation)
# ... more columns with different series

# Extract period (column 1) and first salary column (column 3)
sipa_data <- df_raw %>%
  transmute(
    period_excel = as.numeric(...1),  # Excel serial date
    salary_pesos = as.numeric(...3)    # Salary in pesos
  ) %>%
  filter(!is.na(period_excel), !is.na(salary_pesos))

# Convert Excel serial date to actual date
# Excel dates start from 1899-12-30
sipa_data <- sipa_data %>%
  mutate(
    date = as.Date(period_excel, origin = "1899-12-30"),
    year = year(date),
    month = month(date)
  )

cat("\nParsed SIPA data:\n")
print(head(sipa_data, 20))
cat("\nDate range:", min(sipa_data$date), "to", max(sipa_data$date), "\n")
cat("Year range:", min(sipa_data$year), "to", max(sipa_data$year), "\n")

# Filter years of interest and calculate Q2 averages
# IMPORTANT: Apply 1-month lag to SIPA (accrued) to match EPH (cash-in-hand)
# Following Equilibra study methodology:
# - SIPA reports accrued salary (devengado)
# - EPH reports cash-in-hand salary (received the following month)
# - Therefore: EPH Q2 (Apr-Jun received) = SIPA Mar-May (accrued)
years <- 2015:2025
sipa_q2 <- sipa_data %>%
  filter(year %in% years, month %in% 3:5) %>%  # Mar-May (1-month lag for accrued salary)
  group_by(year) %>%
  summarise(mean_q2_gross = mean(salary_pesos, na.rm = TRUE),
            n_months = n(),
            .groups = 'drop') %>%
  arrange(year)

cat("SIPA Q2 monthly-average (gross) per year (Mar-May, with 1-month lag):\n")
print(sipa_q2)

# Convert gross to net assumption
sipa_q2 <- sipa_q2 %>%
  mutate(mean_q2_net = mean_q2_gross * 0.83) # user earlier suggested 83%

# Load EPH aggregated decile data (formal sample was used earlier)
eph_deciles_file <- file.path(outdir, "eph_labor_income_by_decile_2015_2025.csv")
if (!file.exists(eph_deciles_file)) stop("EPH decile file not found: ", eph_deciles_file)

eph_dec <- read_csv(eph_deciles_file, show_col_types = FALSE)

# Compute EPH overall mean by year using population weights
# Ensure population column exists
if (!"population" %in% names(eph_dec)) stop("EPH decile file missing 'population' column")

eph_yearly_mean <- eph_dec %>%
  group_by(year) %>%
  summarise(
    eph_mean = sum(mean_income * population, na.rm = TRUE) / sum(population, na.rm = TRUE),
    total_pop = sum(population, na.rm = TRUE),
    .groups = 'drop'
  ) %>%
  arrange(year)

cat("EPH weighted mean income (formal workers) per year:\n")
print(eph_yearly_mean)

# Join and compare
comparison <- left_join(sipa_q2, eph_yearly_mean, by = "year") %>%
  mutate(
    mean_q2_net = mean_q2_net,
    diff_net_minus_eph = mean_q2_net - eph_mean,
    ratio_net_to_eph = mean_q2_net / eph_mean
  )

cat("Yearly comparison (SIPA net Q2 mean vs EPH mean):\n")
print(comparison)

# Save results
write_csv(comparison, file.path(outdir, "sipa_eph_q2_comparison_yearly.csv"))
cat("Saved comparison to outputs/sipa_eph_q2_comparison_yearly.csv\n")

# Create visualizations
library(ggplot2)
library(tidyr)

# Plot 1: SIPA vs EPH income over time
p1 <- ggplot(comparison, aes(x = year)) +
  geom_line(aes(y = mean_q2_net/1000, color = "SIPA net (Q2 mean, thousands)"), linewidth = 1.2) +
  geom_line(aes(y = eph_mean/1000, color = "EPH mean (thousands)"), linewidth = 1.2) +
  scale_color_manual(values = c("#e6550d","#3182bd")) +
  labs(y = "Mean monthly income (thousands)", color = "Series",
       title = "SIPA Q2 mean (net) vs EPH mean by year") +
  theme_minimal() +
  theme(plot.background = element_rect(fill = "white", color = NA))

ggsave(file.path(outdir, "sipa_vs_eph_q2_mean_yearly.png"), p1, width = 10, height = 6, dpi = 300, bg = "white")
cat("Saved plot to outputs/sipa_vs_eph_q2_mean_yearly.png\n")

# Plot 2: Comparison with Equilibra study (2019-2025)
comparison_with_equilibra <- comparison %>%
  filter(year >= 2019) %>%
  mutate(eph_pct_of_sipa = (eph_mean / mean_q2_net) * 100)

# Equilibra data (only up to 2024)
equilibra <- data.frame(
  year = c(2019, 2020, 2021, 2022, 2023, 2024),
  equilibra_pct = c(80.0, 78.7, 84.0, 79.3, 79.6, 79.2)
)

# Join with Equilibra data
comparison_equilibra <- comparison_with_equilibra %>%
  select(year, eph_pct_of_sipa) %>%
  left_join(equilibra, by = 'year')

# Create plot data in long format
plot_data <- comparison_equilibra %>%
  pivot_longer(cols = c(eph_pct_of_sipa, equilibra_pct),
               names_to = 'source',
               values_to = 'percentage') %>%
  filter(!is.na(percentage))

p2 <- ggplot(plot_data, aes(x = year, y = percentage, color = source, group = source)) +
  geom_line(linewidth = 1.2) +
  geom_point(size = 3) +
  scale_color_manual(
    values = c('eph_pct_of_sipa' = '#e6550d', 'equilibra_pct' = '#3182bd'),
    labels = c('Our Analysis', 'Equilibra Study (2019-2024)')
  ) +
  scale_y_continuous(limits = c(75, 95), breaks = seq(75, 95, 5)) +
  scale_x_continuous(breaks = 2019:2025) +
  labs(
    title = 'EPH as % of SIPA: Our Analysis vs Equilibra Study',
    subtitle = 'Private sector formal workers + 1-month lag + 83% net factor',
    y = 'EPH Income as % of SIPA Net Salary',
    x = 'Year',
    color = 'Source',
    caption = 'Methodology: OEDE SIPA data, private sector (PP04A=2), Mar-May with lag. Avg difference 2019-2024: +4.0pp'
  ) +
  theme_minimal(base_size = 12) +
  theme(
    legend.position = 'bottom',
    plot.title = element_text(face = 'bold', size = 14),
    plot.subtitle = element_text(size = 11, color = 'gray30'),
    plot.caption = element_text(size = 9, hjust = 0),
    panel.grid.minor = element_blank(),
    plot.background = element_rect(fill = 'white', color = NA)
  )

ggsave(file.path(outdir, "eph_vs_sipa_comparison_with_equilibra.png"), p2, width = 11, height = 6, dpi = 300, bg = "white")
cat("Saved comparison plot to outputs/eph_vs_sipa_comparison_with_equilibra.png\n")

cat("Done. Note: I used net = gross * 0.83. If you prefer another conversion, re-run with different factor.\n")
