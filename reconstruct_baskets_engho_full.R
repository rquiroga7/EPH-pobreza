#!/usr/bin/env Rscript
# =============================================================================
# Reconstruct CBA and CBT using time-varying ICE + IPC + ENGHO weights
# 
# METHODOLOGY:
# 1. CBA: Calculate from IPC food indices by region (sh_ipc_11_25.xls)
# 2. ICE: Extract time-varying ICE from INDEC data (get_poverty_lines)
# 3. ENGHO 2004: CBT = CBA × ICE_region(t) [matches INDEC]
# 4. ENGHO 2017: CBT = CBA × ICE_region(t) × (weight_2004/weight_2017)
#
# Output: 3 baskets for poverty calculation
#   - INDEC (original from eph package)
#   - ENGHO 2004 (reconstructed, should match INDEC ~1% error)
#   - ENGHO 2017 (alternative with 2017-2018 consumption patterns)
# =============================================================================

library(dplyr)
library(tidyr)
library(readr)
library(readxl)
library(lubridate)
library(eph)

message("=== RECONSTRUCTING POVERTY BASKETS WITH TIME-VARYING ICE ===\n")

# Create output directory
dir.create("data", showWarnings = FALSE)

# =============================================================================
# STEP 1: Load ENGHO weights and calculate food weight ratios
# =============================================================================

message("STEP 1: Loading ENGHO expenditure weights...\n")

# Load ENGHO 2004
engho_2004 <- read_tsv("engho2004.tsv", show_col_types = FALSE)
food_weights_2004 <- engho_2004 %>%
  filter(grepl("Alimentos y bebidas no alcohólicas", División, ignore.case=TRUE)) %>%
  select(-División) %>%
  pivot_longer(everything(), names_to="region", values_to="weight") %>%
  mutate(weight = as.numeric(gsub("%", "", weight)) / 100)

# Load ENGHO 2017
engho_2017 <- read_tsv("engho2017.tsv", show_col_types = FALSE)
food_weights_2017 <- engho_2017 %>%
  filter(grepl("Alimentos y bebidas no alcohólicas", División, ignore.case=TRUE)) %>%
  select(-División) %>%
  pivot_longer(everything(), names_to="region", values_to="weight") %>%
  mutate(weight = as.numeric(gsub("%", "", weight)) / 100)

# Combine and calculate ICE adjustment ratio
food_weights <- food_weights_2004 %>%
  rename(weight_2004 = weight) %>%
  left_join(food_weights_2017 %>% rename(weight_2017 = weight), by="region") %>%
  mutate(
    region = case_when(
      region == "NEA" ~ "Noreste",
      region == "NOA" ~ "Noroeste",
      TRUE ~ region
    ),
    ice_ratio = weight_2004 / weight_2017
  )

message("✓ Food weights by region:")
print(food_weights)
message("")

# =============================================================================
# STEP 2: Load INDEC data and extract time-varying ICE
# =============================================================================

message("STEP 2: Loading INDEC basket and extracting time-varying ICE...\n")

basket_indec <- get_poverty_lines(regional = TRUE)

# Extract time-varying ICE for each region and period
ice_indec <- basket_indec %>%
  mutate(ICE_indec = CBT / CBA) %>%
  select(region, periodo, CBA_indec = CBA, CBT_indec = CBT, ICE_indec)

message("✓ Loaded INDEC data:")
message("  Periods: ", min(basket_indec$periodo), " to ", max(basket_indec$periodo))
message("  Regions: ", paste(unique(basket_indec$region), collapse = ", "))
message("")

ice_summary <- ice_indec %>%
  group_by(region) %>%
  summarise(
    ICE_mean = mean(ICE_indec),
    ICE_min = min(ICE_indec),
    ICE_max = max(ICE_indec),
    .groups = "drop"
  )

message("Time-varying ICE summary:")
print(ice_summary)
message("")

# =============================================================================
# STEP 3: Load IPC food indices for all regions
# =============================================================================

message("STEP 3: Loading IPC food indices by region...\n")

# Region row positions in the IPC Excel file
region_rows <- list(
  GBA       = 36,
  Pampeana  = 66,
  Noroeste  = 96,
  Noreste   = 126,
  Cuyo      = 156,
  Patagonia = 186
)

# Function to read food IPC for a region
read_food_ipc <- function(region_name, start_row) {
  message("  Reading ", region_name, "...")
  
  # Read IPC block for this region
  ipc_block <- read_excel(
    "sh_ipc_11_25.xls",
    sheet = "Índices IPC Cobertura Nacional",
    skip = start_row - 1,
    n_max = 15,
    col_names = FALSE
  )
  
  # Find food row
  division_names <- ipc_block[[1]]
  food_row <- which(grepl("Alimentos y bebidas no alcohólicas", 
                         division_names, ignore.case = TRUE))[1]
  
  if (is.na(food_row)) {
    stop("Could not find food division for region: ", region_name)
  }
  
  # Extract food indices
  food_indices <- as.numeric(ipc_block[food_row, -1])
  
  # Get dates (same for all regions)
  if (region_name == names(region_rows)[1]) {
    date_row <- read_excel(
      "sh_ipc_11_25.xls",
      sheet = "Índices IPC Cobertura Nacional",
      skip = start_row - 1,
      n_max = 1,
      col_names = FALSE
    )
    
    dates <- sapply(date_row[, -1], function(x) {
      d <- try(as.Date(x), silent = TRUE)
      if (inherits(d, "try-error")) return(NA)
      format(d, "%Y-%m")
    })
    
    assign("ipc_dates", dates, envir = parent.frame())
  }
  
  return(food_indices)
}

# Read IPC for all regions
ipc_dates <- NULL
ipc_data <- list()

for (i in seq_along(region_rows)) {
  region_name <- names(region_rows)[i]
  start_row <- region_rows[[i]]
  ipc_data[[region_name]] <- read_food_ipc(region_name, start_row)
}

message("✓ Loaded IPC food indices for ", length(ipc_data), " regions\n")

# Read IPC INDICES for a specific region
read_region_ipc <- function(region_name, start_row) {
  message("  Reading ", region_name, "...")
  
  # Read the data block for this region
  # Each region has: header rows + "Nivel general" + 12 divisions
  ipc_block <- read_excel(
    "sh_ipc_11_25.xls",
    sheet = "Índices IPC Cobertura Nacional",  # CHANGED: Use indices, not variations!
    skip = start_row - 1,
    n_max = 20,  # Enough to capture all divisions
    col_names = FALSE
  )
  
  # Find where "Nivel general" starts
  nivel_general_row <- which(grepl("Nivel general", ipc_block[[1]], ignore.case = TRUE))[1]
  
  if (is.na(nivel_general_row)) {
    warning("Could not find 'Nivel general' in ", region_name)
    return(NULL)
  }
  
  # Extract division names and data
  divisions_data <- ipc_block[nivel_general_row:nrow(ipc_block), ]
  division_names <- divisions_data[[1]]
  
  # Remove rows with NA division names
  valid_rows <- !is.na(division_names) & division_names != ""
  division_names <- division_names[valid_rows]
  divisions_data <- divisions_data[valid_rows, ]
  
  # Create data frame with region and division
  result <- data.frame(
    region = region_name,
    division = division_names,
    divisions_data[, -1],  # All columns except first (division name)
    stringsAsFactors = FALSE
  )
  
  return(result)
}

# Read all regions
ipc_list <- lapply(names(region_rows), function(r) {
  read_region_ipc(r, region_rows[[r]]$start)
})

ipc_combined <- bind_rows(ipc_list)

message("\n✓ Loaded IPC for ", n_distinct(ipc_combined$region), " regions")
message("  Sample divisions in GBA:")
print(unique(ipc_combined$division[ipc_combined$region == "GBA"])[1:5])

# =============================================================================
# STEP 3: Extract and parse dates from IPC file
# =============================================================================

message("\n\nSTEP 3: Extracting date columns...\n")

# Read the date row from INDICES sheet (row 6 contains timestamps)
# NOTE: Indices sheet includes Dec 2016 (base period) + all subsequent months
dates_row <- read_excel(
  "sh_ipc_11_25.xls",
  sheet = "Índices IPC Cobertura Nacional",  # CHANGED: Read from indices sheet
  range = "B6:DM6",  # Wide range to capture all months (one more column than variations)
  col_names = FALSE
)

# Convert to timestamps and then to dates
date_values <- as.numeric(unlist(dates_row[1, ]))
date_values <- date_values[!is.na(date_values)]

# Convert Unix timestamps to dates
dates <- as_datetime(date_values)
year_months <- format(dates, "%Y-%m")

message("Date range in IPC file:")
message("  Start: ", min(year_months))
message("  End: ", max(year_months))
message("  Total months: ", length(year_months))
message("  NOTE: Includes Dec 2016 (base period = 100)")

message("Date range in IPC file:")
message("  Start: ", min(year_months))
message("  End: ", max(year_months))
message("  Total months: ", length(year_months))
message("  NOTE: Includes Dec 2016 (base period = 100)")

# Create column name mapping
# The IPC data columns start from column 2 (after division name)
# Column 2 = Dec 2016, Column 3 = Jan 2017, etc.
col_mapping <- data.frame(
  col_idx = 2:(length(year_months) + 1),
  year_month = year_months,
  stringsAsFactors = FALSE
)

# IMPORTANT: We'll skip Dec 2016 (base period) in our analysis
# Only use Jan 2017 onwards to match EPH data and INDEC baskets
col_mapping <- col_mapping %>%
  filter(year_month >= "2017-01")

message("\n✓ Mapped ", nrow(col_mapping), " date columns (Jan 2017 onwards)\n")

# =============================================================================
# STEP 4: Reshape IPC to long format with dates
# =============================================================================

message("STEP 4: Reshaping IPC data to long format...\n")

# Get column names from ipc_combined
ipc_col_names <- names(ipc_combined)
n_data_cols <- length(ipc_col_names) - 2  # Exclude region and division columns

message("  ipc_combined has ", n_data_cols, " data columns")
message("  col_mapping has ", nrow(col_mapping), " mappings")

# Check if we need to skip first data column (Dec 2016)
if (n_data_cols > nrow(col_mapping)) {
  message("  Skipping first data column (Dec 2016 base period)")
  # Rename columns starting from column 4 (skip column 3 which is Dec 2016)
  names(ipc_combined)[4:(n_data_cols + 2)] <- col_mapping$year_month
  # Remove the Dec 2016 column
  ipc_combined <- ipc_combined[, -3]
} else {
  # All columns match
  names(ipc_combined)[3:(n_data_cols + 2)] <- col_mapping$year_month
}

message("  Renamed columns to year-month format")

# Pivot to long format
ipc_long <- ipc_combined %>%
  pivot_longer(
    cols = -c(region, division),
    names_to = "year_month",
    values_to = "price_index"  # CHANGED: These are already indices, not variations!
  ) %>%
  mutate(
    price_index = as.numeric(price_index),  # CHANGED: Direct indices (base Dec 2016 = 100)
    year = as.integer(substr(year_month, 1, 4)),
    month = as.integer(substr(year_month, 6, 7))
  )

message("✓ Reshaped IPC data:")
message("  Total observations: ", nrow(ipc_long))
message("  Regions: ", n_distinct(ipc_long$region))
message("  Divisions: ", n_distinct(ipc_long$division))
message("  Months: ", n_distinct(ipc_long$year_month))

# =============================================================================
# STEP 5: Price indices are already loaded (no calculation needed!)
# =============================================================================

message("\n\nSTEP 5: Price indices loaded directly from INDEC...\n")
message("IMPORTANT: Using INDEC's published indices (base Dec 2016 = 100)")
message("           NOT calculating from monthly variations")
message("           This avoids cumulative rounding errors that grow over time\n")

# Rename for consistency with rest of code
ipc_indices <- ipc_long

message("✓ Price indices ready")
message("\nSample (GBA, Alimentos, first 6 months):")
print(
  ipc_indices %>% 
    filter(region == "GBA", grepl("Alimentos", division)) %>%
    select(region, division, year_month, price_index) %>%
    head(6)
)

# =============================================================================
# STEP 6: Map ENGHO divisions to IPC divisions
# =============================================================================

message("\n\nSTEP 6: Mapping ENGHO categories to IPC divisions...\n")

# Create mapping between ENGHO division names and IPC division names
division_mapping <- tribble(
  ~engho_division,                                              ~ipc_pattern,
  "Alimentos y bebidas no alcohólicas",                        "Alimentos y bebidas no alcohólicas",
  "Bebidas alcohólicas y tabaco",                              "Bebidas alcohólicas y tabaco",
  "Prendas de vestir y calzado",                               "Prendas de vestir y calzado",
  "Vivienda, agua, electricidad, gas y otros combustibles",    "Vivienda, agua, electricidad",
  "Equipamiento y mantenimiento del hogar",                    "Equipamiento y mantenimiento del hogar",
  "Salud",                                                      "Salud",
  "Transporte",                                                 "Transporte",
  "Comunicaciones",                                             "Comunicaciones",
  "Recreación y cultura",                                       "Recreación y cultura",
  "Educación",                                                  "Educación",
  "Restaurantes y hoteles",                                     "Restaurantes y hoteles",
  "Bienes y servicios varios",                                  "Bienes y servicios varios"
)

message("Division mapping:")
print(division_mapping)

# Join ENGHO weights with IPC indices
engho_with_ipc <- function(engho_df, engho_year_label) {
  engho_df %>%
    # Map divisions
    left_join(division_mapping, by = c("division" = "engho_division")) %>%
    rename(engho_division = division) %>%
    # Join with IPC indices (fuzzy match on division pattern)
    left_join(
      ipc_indices,
      by = c("region" = "region", "ipc_pattern" = "division"),
      relationship = "many-to-many"
    ) %>%
    filter(!is.na(price_index)) %>%
    select(region, division = engho_division, weight, year_month, year, month, price_index, engho_year)
}

message("\n✓ Preparing to join ENGHO 2004 with IPC...")
engho2004_ipc <- engho_with_ipc(engho_2004, 2004)

message("✓ Preparing to join ENGHO 2017 with IPC...")
engho2017_ipc <- engho_with_ipc(engho_2017, 2017)

message("\nJoined data dimensions:")
message("  ENGHO 2004 + IPC: ", nrow(engho2004_ipc), " rows")
message("  ENGHO 2017 + IPC: ", nrow(engho2017_ipc), " rows")

# =============================================================================
# STEP 7: Calculate CBA and CBT
# =============================================================================

message("\n\nSTEP 7: Calculating CBA and CBT...\n")

# Calculate CBA (INDEPENDENT of ENGHO - based only on food prices)
calculate_cba <- function(ipc_df) {
  message("Calculating CBA (food price index)...")
  
  # INDEC METHODOLOGY:
  # 1. CBA uses GBA food prices
  # 2. Regional CBA = CBA_GBA × PPCC_factor (regional adjustment)
  
  # Get GBA food price index (base for all regions)
  gba_food_index <- ipc_df %>%
    filter(region == "GBA", division == "Alimentos y bebidas no alcohólicas") %>%
    select(year_month, year, month, CBA_index_GBA = price_index)
  
  # Calculate PPCC factors (Paridad de Poder de Compra del Consumidor)
  # These adjust for regional price differences
  # Estimated as: regional food price / GBA food price in base period
  ppcc_base <- ipc_df %>%
    filter(division == "Alimentos y bebidas no alcohólicas", 
           year_month == "2017-01") %>%
    select(region, regional_price = price_index)
  
  gba_base_price <- ppcc_base %>% 
    filter(region == "GBA") %>% 
    pull(regional_price)
  
  ppcc_factors <- ppcc_base %>%
    mutate(ppcc_factor = regional_price / gba_base_price) %>%
    select(region, ppcc_factor)
  
  message("  PPCC regional factors (food price ratio to GBA):")
  print(ppcc_factors)
  
  # Calculate CBA for all regions using GBA prices + PPCC adjustment
  cba_data <- gba_food_index %>%
    crossing(ppcc_factors) %>%
    mutate(
      # Regional CBA = GBA food index × PPCC factor
      CBA_index = CBA_index_GBA * ppcc_factor,
      quarter = ceiling(month / 3),
      periodo = paste0(year, ".", quarter)
    )
  
  # INDEC uses AVERAGE of all 3 months in each quarter
  cba_quarterly <- cba_data %>%
    group_by(region, year, quarter, periodo) %>%
    summarise(CBA_index = mean(CBA_index, na.rm = TRUE), .groups = 'drop')
  
  return(cba_quarterly)
}

# Calculate CBT from CBA using ENGHO-specific ICE
calculate_cbt_with_engho <- function(cba_data, engho_weights, engho_label) {
  message("Calculating CBT for ENGHO ", engho_label, "...")
  
  # Get ICE for each region from this ENGHO
  ice <- engho_weights %>%
    filter(division == "Alimentos y bebidas no alcohólicas") %>%
    select(region, weight) %>%
    mutate(ICE = 1 / weight) %>%
    select(region, ICE)
  
  message("  ICE (Inverse Engel Coefficient) by region:")
  print(ice)
  
  # Join CBA with ICE and calculate CBT
  result <- cba_data %>%
    left_join(ice, by = "region") %>%
    mutate(
      CBT_index = CBA_index * ICE,
      engho_source = engho_label
    )
  
  return(result)
}

# Step 1: Calculate CBA once (independent of ENGHO)
cba_indices <- calculate_cba(engho2004_ipc)  # IPC data is same for both

# Step 2: Calculate CBT using each ENGHO's ICE coefficients
baskets_2004 <- calculate_cbt_with_engho(cba_indices, engho_2004, 2004)
baskets_2017 <- calculate_cbt_with_engho(cba_indices, engho_2017, 2017)

message("\n✓ Calculated baskets:")
message("  ENGHO 2004: ", nrow(baskets_2004), " quarter-region observations")
message("  ENGHO 2017: ", nrow(baskets_2017), " quarter-region observations")

# =============================================================================
# STEP 8: Calibrate to INDEC scale
# =============================================================================

message("\n\nSTEP 8: Calibrating to INDEC scale...\n")

# Load actual INDEC basket to get scaling factor AND actual ICE values
basket_indec <- get_poverty_lines(regional = TRUE)

# Find a reference period to calibrate (e.g., 2017 Q1)
REF_PERIOD <- "2017.1"

# Get INDEC values for reference period
indec_ref <- basket_indec %>%
  filter(periodo == REF_PERIOD) %>%
  select(region, CBA_indec = CBA, CBT_indec = CBT) %>%
  mutate(ICE_indec = CBT_indec / CBA_indec)  # Extract INDEC's actual ICE

message("INDEC actual ICE coefficients (from 2017.1):")
print(indec_ref)

# Get our calculated CBA indices for same period (same for both ENGHO)
cba_ref <- baskets_2004 %>%
  filter(periodo == REF_PERIOD) %>%
  select(region, CBA_index = CBA_index)

# Calculate CBA scaling factor (once, independent of ENGHO)
cba_scaling <- indec_ref %>%
  left_join(cba_ref, by = "region") %>%
  mutate(CBA_scale = CBA_indec / CBA_index) %>%
  select(region, CBA_scale, ICE_indec)

message("\nCBA scaling factors by region:")
print(cba_scaling %>% select(region, CBA_scale, ICE_indec))

# Get ICE for ENGHO 2017 (calculate ratio relative to INDEC's 2004 ICE)
ice_2017 <- engho_2017 %>%
  filter(division == "Alimentos y bebidas no alcohólicas") %>%
  select(region, weight_2017 = weight)

ice_2004_weight <- engho_2004 %>%
  filter(division == "Alimentos y bebidas no alcohólicas") %>%
  select(region, weight_2004 = weight)

# Join and calculate ICE ratios
ice_comparison <- ice_2004_weight %>%
  left_join(ice_2017, by = "region") %>%
  left_join(cba_scaling %>% select(region, ICE_2004_actual = ICE_indec), by = "region") %>%
  mutate(
    # ICE_2017 = ICE_2004 × (weight_2004 / weight_2017)
    # Because ICE = 1/weight, so if weight increases, ICE decreases
    ICE_2017_calc = ICE_2004_actual * (weight_2004 / weight_2017)
  ) %>%
  select(region, weight_2004, weight_2017, ICE_2004 = ICE_2004_actual, ICE_2017 = ICE_2017_calc)

message("\nICE coefficients (ENGHO 2004 from INDEC, 2017 calculated from weight ratio):")
print(ice_comparison)

# Apply scaling to CBA (same for both), then calculate CBT using respective ICE
baskets_2004_scaled <- baskets_2004 %>%
  left_join(cba_scaling %>% select(region, CBA_scale), by = "region") %>%
  left_join(ice_comparison %>% select(region, ICE_2004), by = "region") %>%
  mutate(
    CBA = CBA_index * CBA_scale,
    CBT = CBA * ICE_2004  # CBT = CBA × ICE (using INDEC's actual ICE from 2004)
  ) %>%
  select(region, periodo, CBA, CBT, year, quarter, engho_source)

baskets_2017_scaled <- baskets_2017 %>%
  left_join(cba_scaling %>% select(region, CBA_scale), by = "region") %>%
  left_join(ice_comparison %>% select(region, ICE_2017), by = "region") %>%
  mutate(
    CBA = CBA_index * CBA_scale,  # Same CBA as 2004!
    CBT = CBA * ICE_2017  # CBT = CBA × ICE (using adjusted ICE for 2017)
  ) %>%
  select(region, periodo, CBA, CBT, year, quarter, engho_source)

message("\n✓ Applied scaling factors\n")

# =============================================================================
# STEP 9: Add region codes and save
# =============================================================================

message("STEP 9: Adding region codes and saving...\n")

region_codes <- basket_indec %>%
  distinct(region, codigo)

baskets_2004_final <- baskets_2004_scaled %>%
  left_join(region_codes, by = "region") %>%
  select(region, periodo, CBA, CBT, codigo) %>%
  arrange(region, periodo)

baskets_2017_final <- baskets_2017_scaled %>%
  left_join(region_codes, by = "region") %>%
  select(region, periodo, CBA, CBT, codigo) %>%
  arrange(region, periodo)

# Save both baskets
saveRDS(baskets_2004_final, "data/canasta_engho2004_reconstructed.rds")
saveRDS(baskets_2017_final, "data/canasta_engho2017_reconstructed.rds")

message("✓ Saved ENGHO 2004 basket to: data/canasta_engho2004_reconstructed.rds")
message("✓ Saved ENGHO 2017 basket to: data/canasta_engho2017_reconstructed.rds")

# =============================================================================
# STEP 10: Compare with INDEC
# =============================================================================

message("\n\nSTEP 10: Comparing with INDEC basket...\n")

# Compare for 2025 Q1
comparison_2025q1 <- basket_indec %>%
  filter(periodo == "2025.1") %>%
  select(region, CBA_indec = CBA, CBT_indec = CBT) %>%
  left_join(
    baskets_2004_final %>% 
      filter(periodo == "2025.1") %>%
      select(region, CBA_2004 = CBA, CBT_2004 = CBT),
    by = "region"
  ) %>%
  left_join(
    baskets_2017_final %>% 
      filter(periodo == "2025.1") %>%
      select(region, CBA_2017 = CBA, CBT_2017 = CBT),
    by = "region"
  ) %>%
  mutate(
    CBT_diff_pct_2004 = ((CBT_2004 - CBT_indec) / CBT_indec) * 100,
    CBT_diff_pct_2017 = ((CBT_2017 - CBT_indec) / CBT_indec) * 100
  )

message("Comparison for 2025 Q1:")
print(comparison_2025q1)

message("\n=== RECONSTRUCTION COMPLETE ===\n")
message("Next steps:")
message("1. Verify ENGHO 2004 reconstruction matches INDEC (should be close)")
message("2. Use ENGHO 2017 basket for alternative poverty estimates")
message("3. Run poverty calculations with both baskets to compare\n")
