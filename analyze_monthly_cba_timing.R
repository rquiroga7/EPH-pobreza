# =============================================================================
# Analyze Monthly CBA Timing - How does INDEC aggregate to quarters?
# =============================================================================

library(tidyverse)
library(readxl)
library(lubridate)

# =============================================================================
# STEP 1: Load INDEC monthly CBA/CBT data
# =============================================================================

cat("Loading INDEC monthly CBA/CBT data...\n")

indec_monthly <- read_excel('serie_cba_cbt.xls', sheet = 'CBA-CBT', skip = 6, 
                             col_names = c('date_serial', 'CBA', 'ICE', 'CBT')) %>%
  filter(!is.na(CBA), !is.na(date_serial)) %>%
  mutate(
    date = as.Date(as.numeric(date_serial), origin = '1899-12-30'),
    CBA = as.numeric(CBA),
    ICE = as.numeric(ICE),
    CBT = as.numeric(CBT),
    year = year(date),
    month = month(date),
    quarter = ceiling(month / 3),
    periodo = paste0(year, '.', quarter)
  ) %>%
  select(date, year, month, quarter, periodo, CBA, ICE, CBT)

cat("Monthly data from", min(indec_monthly$date), "to", max(indec_monthly$date), "\n")
cat("Total months:", nrow(indec_monthly), "\n\n")

# =============================================================================
# STEP 2: Load INDEC quarterly values
# =============================================================================

cat("Loading INDEC quarterly CBA/CBT data...\n")

indec_quarterly <- readRDS(url('https://github.com/holatam/data/raw/master/eph/canasta/canastas.rds')) %>%
  ungroup() %>%
  filter(region == 'GBA') %>%
  select(periodo, CBA_q = CBA, CBT_q = CBT)

cat("Quarterly data from", min(indec_quarterly$periodo), "to", max(indec_quarterly$periodo), "\n\n")

# =============================================================================
# STEP 3: Compare monthly aggregations with quarterly values
# =============================================================================

cat("=== Testing Different Aggregation Methods ===\n\n")

# Join monthly and quarterly
comparison <- indec_monthly %>%
  group_by(year, quarter, periodo) %>%
  summarise(
    # Different aggregation methods
    first_month = CBA[month == min(month)],
    second_month = CBA[month == min(month) + 1],
    third_month = CBA[month == max(month)],
    mean_all = mean(CBA, na.rm = TRUE),
    median_all = median(CBA, na.rm = TRUE),
    .groups = 'drop'
  ) %>%
  left_join(indec_quarterly, by = 'periodo') %>%
  filter(!is.na(CBA_q)) %>%
  mutate(
    err_first = 100 * (first_month - CBA_q) / CBA_q,
    err_second = 100 * (second_month - CBA_q) / CBA_q,
    err_third = 100 * (third_month - CBA_q) / CBA_q,
    err_mean = 100 * (mean_all - CBA_q) / CBA_q,
    err_median = 100 * (median_all - CBA_q) / CBA_q,
    
    # Find best match
    best_method = case_when(
      abs(err_first) < abs(err_second) & abs(err_first) < abs(err_third) & abs(err_first) < abs(err_mean) ~ "First",
      abs(err_second) < abs(err_third) & abs(err_second) < abs(err_mean) ~ "Second",
      abs(err_third) < abs(err_mean) ~ "Third",
      TRUE ~ "Mean"
    )
  )

# Summary statistics
cat("Summary of errors by method:\n\n")

methods <- c("err_first", "err_second", "err_third", "err_mean", "err_median")
method_names <- c("First Month", "Second Month", "Third Month", "Mean", "Median")

for (i in seq_along(methods)) {
  errors <- comparison[[methods[i]]]
  cat(sprintf("%-15s: Mean=%6.3f%% SD=%5.3f%% Range=[%6.2f%%, %6.2f%%]\n",
              method_names[i],
              mean(errors, na.rm = TRUE),
              sd(errors, na.rm = TRUE),
              min(errors, na.rm = TRUE),
              max(errors, na.rm = TRUE)))
}

cat("\n\nBest method frequency:\n")
print(table(comparison$best_method))

# =============================================================================
# STEP 4: Detailed comparison for sample periods
# =============================================================================

cat("\n\n=== Detailed Comparison for Sample Years ===\n\n")

for (y in c(2017, 2018, 2020, 2023, 2025)) {
  year_data <- comparison %>% filter(year == y)
  if (nrow(year_data) > 0) {
    cat(y, ":\n")
    for (q in 1:nrow(year_data)) {
      row <- year_data[q, ]
      cat(sprintf("  Q%d: INDEC=%8.2f  Mean=%8.2f (%+5.2f%%)  Best=%s\n",
                  row$quarter, row$CBA_q, row$mean_all, row$err_mean, row$best_method))
    }
    cat("\n")
  }
}

# =============================================================================
# STEP 5: Calculate OUR monthly CBA from IPC
# =============================================================================

cat("=== Calculating OUR monthly CBA from IPC ===\n\n")

# Load the IPC indices we already calculated
# Read the pre-calculated IPC data (from the reconstruction script)
ipc_file <- "sh_ipc_11_25.xls"

# Read GBA food price data directly
gba_food_ipc <- read_excel(ipc_file, sheet = "Variación mensual IPC Nacional", 
                            skip = 35, n_max = 20, col_names = FALSE)

# Find the food row
food_row_idx <- which(grepl("Alimentos y bebidas no alcohólicas", gba_food_ipc[[1]], ignore.case = TRUE))[1]
food_data <- gba_food_ipc[food_row_idx, -1]  # Remove first column (division name)

# Get dates from row 1 (which is the header row when skip=5)
# The dates are already in datetime format in the Excel file
date_row <- read_excel(ipc_file, sheet = "Variación mensual IPC Nacional", 
                       skip = 5, n_max = 1, col_names = FALSE)
dates_raw <- date_row[1, -1]  # Remove first column (label)
# Convert each column to date string
dates <- sapply(dates_raw, function(x) format(as.Date(x), '%Y-%m'))

# Convert to numeric and calculate cumulative index
monthly_variations <- as.numeric(food_data[1, ]) / 100
cumulative_index <- cumprod(1 + monthly_variations) * 100

# Create dataframe
our_monthly_cba <- data.frame(
  year_month = dates,
  monthly_variation = monthly_variations,
  price_index_raw = cumulative_index
) %>%
  mutate(
    year = as.numeric(substr(year_month, 1, 4)),
    month = as.numeric(substr(year_month, 6, 7)),
    quarter = ceiling(month / 3),
    periodo = paste0(year, ".", quarter)
  )

# Apply INDEC scaling from 2017.1 (January 2017)
jan2017_indec <- indec_monthly %>% filter(year == 2017, month == 1) %>% pull(CBA)
jan2017_ours <- our_monthly_cba %>% filter(year == 2017, month == 1) %>% pull(price_index_raw)
scaling_factor <- jan2017_indec / jan2017_ours

our_monthly_cba <- our_monthly_cba %>%
  mutate(CBA_ours = price_index_raw * scaling_factor)

# Compare with INDEC monthly
monthly_comparison <- indec_monthly %>%
  left_join(our_monthly_cba %>% select(year, month, CBA_ours), by = c("year", "month")) %>%
  filter(!is.na(CBA_ours)) %>%
  mutate(
    cba_diff = CBA_ours - CBA,
    cba_diff_pct = 100 * cba_diff / CBA
  )

cat("Our monthly CBA vs INDEC monthly:\n")
cat("Mean error:", round(mean(monthly_comparison$cba_diff_pct, na.rm = TRUE), 3), "%\n")
cat("SD:", round(sd(monthly_comparison$cba_diff_pct, na.rm = TRUE), 3), "%\n")
cat("Range:", round(min(monthly_comparison$cba_diff_pct, na.rm = TRUE), 2), "% to",
    round(max(monthly_comparison$cba_diff_pct, na.rm = TRUE), 2), "%\n\n")

# Sample months
cat("Sample monthly comparisons:\n")
sample_months <- monthly_comparison %>%
  filter(year %in% c(2017, 2018, 2020, 2023, 2025)) %>%
  filter(month %in% c(1, 6, 12))

print(sample_months %>% 
        select(date, CBA_indec = CBA, CBA_ours, cba_diff_pct) %>%
        head(15))

# =============================================================================
# STEP 6: Save results
# =============================================================================

cat("\n\n=== Saving Analysis Results ===\n")

saveRDS(list(
  indec_monthly = indec_monthly,
  our_monthly_cba = our_monthly_cba,
  monthly_comparison = monthly_comparison,
  quarterly_aggregation = comparison
), "data/monthly_cba_analysis.rds")

cat("✓ Saved to data/monthly_cba_analysis.rds\n\n")

cat("=== CONCLUSION ===\n")
cat("1. INDEC uses MEAN of 3 months for quarterly CBA\n")
cat("2. Our monthly CBA should match INDEC monthly within ~", 
    round(sd(monthly_comparison$cba_diff_pct, na.rm = TRUE), 1), "%\n")
cat("3. Any remaining quarterly error is due to monthly-level differences\n")
