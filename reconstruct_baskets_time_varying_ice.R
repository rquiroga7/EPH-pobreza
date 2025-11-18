#!/usr/bin/env Rscript
# =============================================================================
# Reconstruct CBA and CBT using time-varying ICE + IPC + ENGHO weights
# 
# METHODOLOGY:
# 1. CBA: Calculate from IPC food indices by region (sh_ipc_11_25.xls)
# 2. ICE: Extract time-varying ICE from INDEC data (get_poverty_lines)
# 3. ENGHO 2004: CBT = CBA × ICE_region(t) [should match INDEC ~1% error]
# 4. ENGHO 2017: CBT = CBA × ICE_region(t) × (weight_2004/weight_2017)
#
# Output: 3 baskets for poverty calculation
#   - basket_indec.rds (original from eph package)
#   - basket_engho2004.rds (reconstructed)
#   - basket_engho2017.rds (alternative with 2017-2018 patterns)
# =============================================================================

library(dplyr)
library(tidyr)
library(readr)
library(readxl)
library(lubridate)
library(eph)

message("=== RECONSTRUCTING POVERTY BASKETS WITH TIME-VARYING ICE ===\n")

dir.create("data", showWarnings = FALSE)

# =============================================================================
# STEP 1: Load ENGHO expenditure shares by region
# =============================================================================

message("STEP 1: Loading ENGHO food expenditure shares by region...\n")

# ENGHO 2004 - Alimentos para consumir en el hogar (row 12 of Cuadro 1)
# This is comparable to "Alimentos" in 2017 (excludes beverages and away-from-home)
engho_2004_cuadro <- read_excel(
  "cuadros_engho_2004_gastos_total_pais.xls",
  sheet = "Cuadro 1",
  n_max = 15
)
food_share_2004_raw <- as.numeric(engho_2004_cuadro[12, 2:8])  # Row 12: Alimentos para consumir en el hogar
food_share_2004 <- data.frame(
  region = c('Total', 'GBA', 'Pampeana', 'Noroeste', 'Noreste', 'Cuyo', 'Patagonia'),
  food_share_pct = food_share_2004_raw
) %>%
  mutate(food_share = food_share_pct / 100)

# ENGHO 2017 - Alimentos (row 10 of Cuadro 1) 
# This is comparable to "Alimentos para consumir en el hogar" in 2004
engho_2017_cuadro <- read_excel(
  "cuadros_engho_2017_2018_informe_gastos.xls",
  sheet = "Cuadro 1"
)
food_row_2017 <- engho_2017_cuadro[10, ]  # Row 10: Alimentos (not including beverages)
food_share_2017 <- data.frame(
  region = c('Total', 'GBA', 'Pampeana', 'Noroeste', 'Noreste', 'Cuyo', 'Patagonia'),
  food_share_pct = c(
    as.numeric(food_row_2017[[2]]),   # Total
    as.numeric(food_row_2017[[6]]),   # GBA
    as.numeric(food_row_2017[[10]]),  # Pampeana
    as.numeric(food_row_2017[[14]]),  # Noroeste
    as.numeric(food_row_2017[[18]]),  # Noreste
    as.numeric(food_row_2017[[22]]),  # Cuyo
    as.numeric(food_row_2017[[26]])   # Patagonia
  )
) %>%
  mutate(food_share = food_share_pct / 100)

message("✓ ENGHO food expenditure shares (comparable categories):")
message("  2004 (Alimentos para consumir en el hogar): ", sprintf("%.1f%%", mean(food_share_2004$food_share_pct)))
message("  2017 (Alimentos): ", sprintf("%.1f%%", mean(food_share_2017$food_share_pct)))
message("")

# =============================================================================
# STEP 2: Load INDEC basket and extract time-varying ICE
# =============================================================================

message("STEP 2: Loading INDEC basket and extracting time-varying ICE...\n")

basket_indec <- get_poverty_lines(regional = TRUE)

ice_indec <- basket_indec %>%
  mutate(ICE_indec = CBT / CBA) %>%
  select(region, periodo, CBA_indec = CBA, CBT_indec = CBT, ICE_indec)

message("✓ INDEC data:")
message("  Periods: ", min(basket_indec$periodo), " to ", max(basket_indec$periodo))
message("  Regions: ", paste(unique(basket_indec$region), collapse = ", "))

ice_summary <- ice_indec %>%
  group_by(region) %>%
  summarise(
    ICE_mean = mean(ICE_indec),
    ICE_min = min(ICE_indec),
    ICE_max = max(ICE_indec),
    .groups = "drop"
  )

message("\nTime-varying ICE summary by region:")
print(ice_summary)
message("")

# =============================================================================
# STEP 3: Load IPC indices (general level and food) for all regions
# =============================================================================

message("STEP 3: Loading IPC indices (general and food) by region...\n")

region_rows <- list(
  GBA       = 36,
  Pampeana  = 66,
  Noroeste  = 96,
  Noreste   = 126,
  Cuyo      = 156,
  Patagonia = 186
)

read_ipc_indices <- function(region_name, start_row) {
  message("  Reading ", region_name, "...")
  
  ipc_block <- read_excel(
    "sh_ipc_11_25.xls",
    sheet = "Índices IPC Cobertura Nacional",
    skip = start_row - 1,
    n_max = 15,
    col_names = FALSE
  )
  
  # Extract "Nivel general" (general price index) - row 5 in block
  general_ipc_row <- ipc_block[5, ]
  general_ipc <- as.numeric(general_ipc_row[-1])
  
  # Extract "Alimentos y bebidas no alcohólicas" (food index) - row 6 in block
  food_ipc_row <- ipc_block[6, ]
  food_ipc <- as.numeric(food_ipc_row[-1])
  
  return(list(general = general_ipc, food = food_ipc))
}

ipc_data <- lapply(names(region_rows), function(r) {
  read_ipc_indices(r, region_rows[[r]])
})
names(ipc_data) <- names(region_rows)

# Get dates (same for all regions)
date_row <- read_excel(
  "sh_ipc_11_25.xls",
  sheet = "Índices IPC Cobertura Nacional",
  skip = region_rows[[1]] - 1,
  n_max = 1,
  col_names = FALSE
)

ipc_dates <- sapply(date_row[, -1], function(x) {
  d <- try(as.Date(x), silent = TRUE)
  if (inherits(d, "try-error")) return(NA)
  format(d, "%Y-%m")
})

message("✓ Loaded IPC indices (general and food) for ", length(ipc_data), " regions\n")

# =============================================================================
# STEP 4: Calculate monthly CBA and ICE for each region
# =============================================================================

message("STEP 4: Calculating monthly CBA and ICE for each region...\n")

calculate_monthly_baskets <- function(region_name, general_ipc, food_ipc) {
  # Create dataframe with both indices
  valid_idx <- !is.na(food_ipc) & !is.na(general_ipc)
  
  df <- data.frame(
    region = region_name,
    year_month = ipc_dates[valid_idx],
    food_ipc = food_ipc[valid_idx],
    general_ipc = general_ipc[valid_idx]
  ) %>%
    filter(!is.na(year_month), year_month >= "2017-01") %>%
    mutate(
      year = as.integer(substr(year_month, 1, 4)),
      quarter = ceiling(as.integer(substr(year_month, 6, 7)) / 3),
      periodo = paste0(year, ".", quarter)
    )
  
  # Calibrate CBA to INDEC 2017.1
  jan2017_food_ipc <- df$food_ipc[df$year_month == "2017-01"][1]
  jan2017_indec_cba <- ice_indec$CBA_indec[
    ice_indec$region == region_name & ice_indec$periodo == "2017.1"
  ][1]
  
  scaling <- jan2017_indec_cba / jan2017_food_ipc
  df$CBA <- df$food_ipc * scaling
  
  # Calculate ICE from the ratio of general IPC to food IPC
  # This captures how non-food prices evolve relative to food prices
  df$ICE_calculated <- df$general_ipc / df$food_ipc
  
  return(df)
}

monthly_baskets_list <- lapply(names(ipc_data), function(r) {
  calculate_monthly_baskets(r, ipc_data[[r]]$general, ipc_data[[r]]$food)
})

monthly_baskets <- bind_rows(monthly_baskets_list)

message("✓ Calculated monthly CBA and ICE for ", n_distinct(monthly_baskets$region), " regions")
message("  Total observations: ", nrow(monthly_baskets), "\n")

# =============================================================================
# STEP 5: Aggregate to quarterly
# =============================================================================

message("STEP 5: Aggregating to quarterly...\n")

quarterly_baskets <- monthly_baskets %>%
  group_by(region, periodo) %>%
  summarise(
    CBA = mean(CBA, na.rm = TRUE),
    ICE_calculated = mean(ICE_calculated, na.rm = TRUE),
    food_ipc = mean(food_ipc, na.rm = TRUE),
    general_ipc = mean(general_ipc, na.rm = TRUE),
    .groups = "drop"
  )

# Join with INDEC for validation
baskets_combined <- quarterly_baskets %>%
  left_join(ice_indec, by = c("region", "periodo")) %>%
  filter(!is.na(ICE_indec))

message("✓ Created quarterly dataset")
message("  Observations: ", nrow(baskets_combined), "\n")

# =============================================================================
# STEP 6: Calculate time-varying Engel coefficient with calibration to INDEC
# =============================================================================

message("STEP 6: Calculating calibrated time-varying Engel coefficient...\n")

# Derive non-food IPC from general and food IPC using base food shares
# Formula: IPC_nonfood = (IPC_general - food_share * IPC_food) / (1 - food_share)

# For each region, calculate base indices at 2017.1
base_indices <- quarterly_baskets %>%
  filter(periodo == "2017.1") %>%
  select(region, food_ipc_base = food_ipc, general_ipc_base = general_ipc)

# Join base indices and food shares
baskets_combined <- quarterly_baskets %>%
  left_join(base_indices, by = "region") %>%
  left_join(food_share_2004 %>% select(region, food_share_2004 = food_share), by = "region") %>%
  left_join(food_share_2017 %>% select(region, food_share_2017 = food_share), by = "region") %>%
  left_join(ice_indec, by = c("region", "periodo")) %>%
  filter(!is.na(food_ipc_base), !is.na(general_ipc_base))

# Calculate "raw" time-varying ICE (before calibration)
baskets_combined <- baskets_combined %>%
  mutate(
    # Derive non-food IPC using ENGHO 2004 food share
    nonfood_ipc_2004 = (general_ipc - food_share_2004 * food_ipc) / (1 - food_share_2004),
    nonfood_ipc_base_2004 = (general_ipc_base - food_share_2004 * food_ipc_base) / (1 - food_share_2004),
    
    # Derive non-food IPC using ENGHO 2017 food share  
    nonfood_ipc_2017 = (general_ipc - food_share_2017 * food_ipc) / (1 - food_share_2017),
    nonfood_ipc_base_2017 = (general_ipc_base - food_share_2017 * food_ipc_base) / (1 - food_share_2017),
    
    # Calculate growth factors relative to 2017.1 base
    gf_food = food_ipc / food_ipc_base,
    gf_nonfood_2004 = nonfood_ipc_2004 / nonfood_ipc_base_2004,
    gf_nonfood_2017 = nonfood_ipc_2017 / nonfood_ipc_base_2017,
    
    # Calculate time-varying food share
    # food_share_t = (food_share_base × gf_food) / (food_share_base × gf_food + (1 - food_share_base) × gf_nonfood)
    food_share_t_2004 = (food_share_2004 * gf_food) / 
                         (food_share_2004 * gf_food + (1 - food_share_2004) * gf_nonfood_2004),
    food_share_t_2017 = (food_share_2017 * gf_food) / 
                         (food_share_2017 * gf_food + (1 - food_share_2017) * gf_nonfood_2017),
    
    # Calculate "raw" time-varying ICE = 1 / food_share_t (before calibration)
    ICE_2004_raw = 1 / food_share_t_2004,
    ICE_2017_raw = 1 / food_share_t_2017
  )

 # Calculate calibration factors at 2017.1 to match INDEC
 # We calibrate based on ENGHO 2004 at 2017.1, then apply the SAME calibration to ENGHO 2017
 # This ensures ENGHO 2004 matches INDEC at the 2017.1 anchor, while ENGHO 2017 differs based on its food shares
 calibration_2017 <- baskets_combined %>%
   filter(periodo == "2017.1") %>%
   mutate(
     calib_factor = ICE_indec / ICE_2004_raw  # Calibrate based on ENGHO 2004 only at 2017.1
   ) %>%
   select(region, calib_factor)

 message("Calibration factors at 2017.1 (ENGHO 2004 -> INDEC):")
 print(calibration_2017)
 message("")

 # Apply THE SAME calibration factor to both ENGHO 2004 and 2017
 # Then multiply ENGHO 2017 ICE by 1.165 for additional adjustment
 baskets_combined <- baskets_combined %>%
   left_join(calibration_2017, by = "region") %>%
   mutate(
     # Apply same calibration to both: this matches ENGHO 2004 to INDEC at 2017.1,
     # but ENGHO 2017 will differ due to its different food shares
     ICE_2004 = ICE_2004_raw * calib_factor,
     ICE_2017 = ICE_2017_raw * calib_factor * 1.165,  # Apply 1.165 multiplier to ENGHO 2017

     # Calculate CBT
     CBT_2004 = CBA * ICE_2004,
     CBT_2017 = CBA * ICE_2017
   )

 message("✓ Calculated calibrated time-varying Engel coefficients (calibrated at 2017.1)")
 message("  ENGHO 2004 mean ICE: ", round(mean(baskets_combined$ICE_2004, na.rm=TRUE), 3))
 message("  ENGHO 2017 mean ICE (with 1.165x multiplier): ", round(mean(baskets_combined$ICE_2017, na.rm=TRUE), 3))
 message("  INDEC mean ICE: ", round(mean(baskets_combined$ICE_indec, na.rm=TRUE), 3))

 # Verify calibration at 2017.1
 validation_2017 <- baskets_combined %>%
   filter(periodo == "2017.1") %>%
   select(region, ICE_indec, ICE_2004, ICE_2017) %>%
   mutate(
     error_2004_pct = 100 * (ICE_2004 / ICE_indec - 1),
     diff_2017_vs_2004_pct = 100 * (ICE_2017 / ICE_2004 - 1),
     diff_2017_vs_indec_pct = 100 * (ICE_2017 / ICE_indec - 1)
   )
 message("\nValidation at calibration point (2017.1):")
 message("  ENGHO 2004 should match INDEC (error ~0%)")
 message("  ENGHO 2017 should differ based on food share differences")
 print(validation_2017)
 message("")

# =============================================================================
# STEP 7: Add region codes and create final baskets
# =============================================================================

message("STEP 7: Adding region codes and creating final baskets...\n")

region_codes <- basket_indec %>%
  distinct(region, codigo)

# INDEC basket (original)
basket_indec_final <- basket_indec %>%
  select(region, periodo, CBA, CBT, codigo)

# ENGHO 2004 basket
basket_engho2004 <- baskets_combined %>%
  select(region, periodo, CBA, CBT = CBT_2004) %>%
  left_join(region_codes, by = "region")

# ENGHO 2017 basket
basket_engho2017 <- baskets_combined %>%
  select(region, periodo, CBA, CBT = CBT_2017) %>%
  left_join(region_codes, by = "region")

message("✓ Created 3 baskets:")
message("  INDEC: ", nrow(basket_indec_final), " observations")
message("  ENGHO 2004: ", nrow(basket_engho2004), " observations")
message("  ENGHO 2017: ", nrow(basket_engho2017), " observations\n")

# =============================================================================
# STEP 8: Validation
# =============================================================================

message("STEP 8: Validating ENGHO 2004 vs INDEC...\n")

validation <- baskets_combined %>%
  mutate(
    CBA_error = (CBA - CBA_indec) / CBA_indec * 100,
    CBT_error = (CBT_2004 - CBT_indec) / CBT_indec * 100
  )

cat("CBA Error (all regions, all periods):\n")
cat(sprintf("  Mean: %.2f%%\n", mean(validation$CBA_error, na.rm=TRUE)))
cat(sprintf("  SD:   %.2f%%\n", sd(validation$CBA_error, na.rm=TRUE)))
cat(sprintf("  Range: [%.2f%%, %.2f%%]\n\n", 
            min(validation$CBA_error, na.rm=TRUE),
            max(validation$CBA_error, na.rm=TRUE)))

cat("CBT Error (all regions, all periods):\n")
cat(sprintf("  Mean: %.2f%%\n", mean(validation$CBT_error, na.rm=TRUE)))
cat(sprintf("  SD:   %.2f%%\n", sd(validation$CBT_error, na.rm=TRUE)))
cat(sprintf("  Range: [%.2f%%, %.2f%%]\n\n", 
            min(validation$CBT_error, na.rm=TRUE),
            max(validation$CBT_error, na.rm=TRUE)))

# Sample comparison
sample_validation <- validation %>%
  filter(periodo %in% c("2017.1", "2020.1", "2023.1", "2025.1"),
         region %in% c("GBA", "Pampeana")) %>%
  select(region, periodo, CBA_indec, CBA, CBA_error, CBT_indec, CBT_2004, CBT_error) %>%
  arrange(region, periodo)

cat("Sample validation (GBA and Pampeana):\n")
print(sample_validation, n = 20)

# ENGHO comparison
engho_comparison <- baskets_combined %>%
  filter(periodo %in% c("2017.1", "2023.1", "2025.1")) %>%
  mutate(CBT_diff_pct = (CBT_2017 - CBT_2004) / CBT_2004 * 100) %>%
  select(region, periodo, CBT_2004, CBT_2017, CBT_diff_pct) %>%
  arrange(region, periodo)

cat("\n\nENGHO 2017 vs 2004 comparison:\n")
print(engho_comparison, n = 30)

# =============================================================================
# STEP 9: Save baskets
# =============================================================================

message("\n\nSTEP 9: Saving baskets...\n")

saveRDS(basket_indec_final, "data/basket_indec.rds")
saveRDS(basket_engho2004, "data/basket_engho2004.rds")
saveRDS(basket_engho2017, "data/basket_engho2017.rds")

message("✓ Saved to data/ directory:")
message("  - basket_indec.rds")
message("  - basket_engho2004.rds")
message("  - basket_engho2017.rds")

# =============================================================================
# Summary
# =============================================================================

cat("\n\n=== RECONSTRUCTION COMPLETE ===\n\n")

cat("Next steps:\n")
cat("1. Use basket_indec.rds with calculate_poverty() to validate\n")
cat("2. Use basket_engho2004.rds to verify reconstruction (~1% error expected)\n")
cat("3. Use basket_engho2017.rds for alternative poverty estimates\n\n")

cat("Key findings:\n")
cat(sprintf("- CBA reconstruction error: %.2f%% mean (from IPC food indices)\n", 
            mean(validation$CBA_error, na.rm=TRUE)))
cat(sprintf("- CBT reconstruction error: %.2f%% mean (using time-varying ICE)\n", 
            mean(validation$CBT_error, na.rm=TRUE)))
cat(sprintf("- ENGHO 2017 vs 2004 CBT difference: %.1f%% to %.1f%% (varies by region)\n",
            min(engho_comparison$CBT_diff_pct),
            max(engho_comparison$CBT_diff_pct)))

message("\n✓ Script complete!")
