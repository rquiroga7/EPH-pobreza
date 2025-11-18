#!/usr/bin/env Rscript
# =============================================================================
# Reconstruct CBA and CBT using ENGHO 2004 and ENGHO 2017-2018 weights
# 
# This script:
# 1. Loads ENGHO 2004 and 2017-2018 expenditure weights
# 2. Loads monthly IPC (price index) data by division and region
# 3. Reconstructs INDEC's CBA/CBT series using ENGHO 2004 (validation)
# 4. Creates new CBA/CBT series using ENGHO 2017-2018 (alternative basket)
# 5. Saves both series for poverty analysis
# =============================================================================

library(dplyr)
library(tidyr)
library(readr)
library(readxl)
library(lubridate)

message("=== RECONSTRUCTING POVERTY BASKETS FROM ENGHO WEIGHTS AND IPC ===\n")

# =============================================================================
# STEP 1: Load ENGHO weights
# =============================================================================

message("STEP 1: Loading ENGHO expenditure weights...\n")

# Load ENGHO 2004
engho_2004_raw <- read_tsv("engho2004.tsv", show_col_types = FALSE)
message("✓ Loaded ENGHO 2004 weights")

# Load ENGHO 2017-2018
engho_2017_raw <- read_tsv("engho2017.tsv", show_col_types = FALSE)
message("✓ Loaded ENGHO 2017-2018 weights")

# Clean and reshape ENGHO data
clean_engho <- function(df, year) {
  df %>%
    # Remove the last row (regional weights)
    filter(!grepl("Peso de cada región", División, na.rm = TRUE)) %>%
    # Convert percentages to numeric (remove %)
    mutate(across(-División, ~as.numeric(gsub("%", "", .)))) %>%
    # Rename columns to standard region names
    rename(
      division = División,
      GBA = GBA,
      Pampeana = Pampeana,
      Noreste = NEA,
      Noroeste = NOA,
      Cuyo = Cuyo,
      Patagonia = Patagonia
    ) %>%
    # Pivot to long format
    pivot_longer(cols = -division, names_to = "region", values_to = "weight") %>%
    mutate(
      engho_year = year,
      weight = weight / 100  # Convert to decimal
    )
}

engho_2004 <- clean_engho(engho_2004_raw, 2004)
engho_2017 <- clean_engho(engho_2017_raw, 2017)

message("\nENGHO 2004 structure:")
print(engho_2004 %>% filter(region == "GBA") %>% head(10))

message("\nENGHO 2017 structure:")
print(engho_2017 %>% filter(region == "GBA") %>% head(10))

# Verify weights sum to ~1.0 for each region
check_weights <- function(df, name) {
  sums <- df %>%
    group_by(region, engho_year) %>%
    summarise(total_weight = sum(weight), .groups = 'drop')
  
  message("\n", name, " - Weight sums by region:")
  print(sums)
  
  if (!all(abs(sums$total_weight - 1.0) < 0.01)) {
    warning("⚠ Some regions don't sum to 100%")
  } else {
    message("✓ All regions sum to ~100%")
  }
}

check_weights(engho_2004, "ENGHO 2004")
check_weights(engho_2017, "ENGHO 2017-2018")

# =============================================================================
# STEP 2: Load IPC data by division and region
# =============================================================================

message("\n\nSTEP 2: Loading IPC monthly variation data...\n")

# Region-specific row ranges in the Excel file
region_rows <- list(
  GBA       = 36:52,
  Pampeana  = 66:82,
  Noroeste  = 96:112,
  Noreste   = 126:142,
  Cuyo      = 156:172,
  Patagonia = 186:202
)

# Read IPC data for each region
read_ipc_region <- function(region_name, rows) {
  message("  Reading ", region_name, " (rows ", min(rows), "-", max(rows), ")...")
  
  ipc_raw <- read_excel(
    "sh_ipc_11_25.xls", 
    sheet = "Variación mensual IPC Nacional",
    skip = min(rows) - 1,
    n_max = length(rows),
    col_names = FALSE
  )
  
  # First column is division names, rest are monthly variations
  # First row should be "Nivel general y divisiones COICOP" or similar header
  # We need to find where the actual data starts
  
  # Get division names from first column
  divisions <- ipc_raw[[1]]
  
  # Remove header rows and get actual data
  # Look for "Nivel general" as the start
  start_row <- which(grepl("Nivel general", divisions, ignore.case = TRUE))[1]
  
  if (is.na(start_row)) {
    warning("Could not find 'Nivel general' in ", region_name)
    return(NULL)
  }
  
  # Extract data starting from "Nivel general"
  ipc_data <- ipc_raw[start_row:nrow(ipc_raw), ]
  
  # Set first column as division names
  division_names <- ipc_data[[1]]
  
  # Remove first column and convert to matrix
  ipc_values <- ipc_data[, -1]
  
  # Create a data frame
  result <- data.frame(
    region = region_name,
    division = division_names,
    ipc_values,
    stringsAsFactors = FALSE
  )
  
  return(result)
}

# Read all regions
ipc_list <- list()
for (region in names(region_rows)) {
  ipc_list[[region]] <- read_ipc_region(region, region_rows[[region]])
}

# Combine all regions
ipc_combined <- bind_rows(ipc_list)

message("\n✓ Loaded IPC data for ", length(unique(ipc_combined$region)), " regions")
message("  Total rows: ", nrow(ipc_combined))
message("  Divisions per region: ", n_distinct(ipc_combined$division[ipc_combined$region == "GBA"]))

# Show structure
message("\nIPC data structure (GBA sample):")
print(ipc_combined %>% filter(region == "GBA") %>% select(1:8) %>% head(10))

# =============================================================================
# STEP 3: Process IPC data - convert monthly variations to indices
# =============================================================================

message("\n\nSTEP 3: Converting monthly variations to price indices...\n")

# The IPC file has monthly variations (%) in columns
# We need to:
# 1. Identify which columns are which months
# 2. Convert variations to cumulative indices
# 3. Match with year-quarter periods for EPH

# First, we need to figure out the date structure
# Let's check the header row for dates

ipc_header <- read_excel(
  "sh_ipc_11_25.xls", 
  sheet = "Variación mensual IPC Nacional",
  skip = 4,  # Skip to where dates might be
  n_max = 1
)

message("Examining date structure in IPC file...")
message("First few column names:")
print(names(ipc_header)[1:20])

# The dates should be in row 5 (Excel row, 0-indexed in R after skip)
ipc_dates_raw <- read_excel(
  "sh_ipc_11_25.xls", 
  sheet = "Variación mensual IPC Nacional",
  skip = 4,
  n_max = 1,
  col_names = FALSE
)

message("\nDate row values:")
print(as.character(ipc_dates_raw[1, 1:20]))

message("\n⚠ NOTE: Manual inspection needed to determine exact date column mapping")
message("   The Excel file structure needs to be examined manually first")
message("\n   For now, creating a template that can be filled in...\n")

# =============================================================================
# TEMPLATE: Complete this section once date structure is understood
# =============================================================================

cat("
=== NEXT STEPS ===

To complete this script, we need to:

1. Determine the exact structure of the IPC Excel file:
   - Which column corresponds to which year-month?
   - What is the starting date?
   - Are dates in row 5 or elsewhere?

2. Map IPC divisions to ENGHO categories:
   - 'Alimentos y bebidas no alcohólicas' → CBA component
   - 'Vivienda, agua, electricidad...' → Housing component
   - 'Salud' → Health component
   - 'Transporte' → Transport component
   - 'Recreación y cultura' → Recreation component
   - 'Educación' → Education component

3. Set a base period:
   - Typically December 2016 (when current IPC series started)
   - Or use a specific ENGHO period (e.g., 2017 Q3 for ENGHO 2017-2018)

4. Calculate weighted indices:
   - For each region and period:
   - CBA = Price_Food × Weight_Food (ENGHO 2004 or 2017)
   - CBT = Σ(Price_i × Weight_i) for all divisions

Please provide:
1. What is the starting month/year in the IPC file?
2. Are the columns in chronological order?
3. What is the last month/year available?

Then I can complete the reconstruction.
")

message("\n=== SCRIPT PAUSED FOR MANUAL INSPECTION ===")
message("Please examine sh_ipc_11_25.xls manually to determine:")
message("  1. Starting date (first data column)")
message("  2. Ending date (last data column)")
message("  3. Date format in header row")
message("\nThen update this script with the correct column mapping.\n")

# Save intermediate data for inspection
saveRDS(list(
  engho_2004 = engho_2004,
  engho_2017 = engho_2017,
  ipc_raw = ipc_combined
), "data/intermediate_basket_data.rds")

message("✓ Saved intermediate data to: data/intermediate_basket_data.rds\n")
