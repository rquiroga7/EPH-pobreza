#!/usr/bin/env Rscript
# =============================================================================
# Template for Creating Custom Poverty Basket Based on ENGHO 2017-2018
# 
# This script provides a template to create a custom regional poverty basket
# (Canasta Básica Alimentaria - CBA and Canasta Básica Total - CBT)
# based on ENGHO 2017-2018 consumption patterns instead of ENGHO 2004-2005
#
# The current INDEC baskets are based on ENGHO 2004-2005, which is outdated.
# ENGHO 2017-2018 provides more recent consumption patterns.
# =============================================================================

library(dplyr)
library(tidyr)
library(eph)

# =============================================================================
# STEP 1: Understand current basket structure
# =============================================================================

message("=== CURRENT INDEC BASKET STRUCTURE (ENGHO 2004-2005 based) ===\n")

# Load current official basket
basket_current <- get_poverty_lines(regional = TRUE)

message("Structure of official basket:")
str(basket_current)

message("\nRequired columns:")
message("  - region: Regional name (Cuyo, GBA, Noreste, Noroeste, Pampeana, Patagonia)")
message("  - periodo: Year.Quarter format (e.g., '2023.1' = 2023 Q1)")
message("  - CBA: Canasta Básica Alimentaria (food basket, per adult equivalent)")
message("  - CBT: Canasta Básica Total (total basket = CBA × coeficient, includes non-food)")
message("  - codigo: Region code (1=GBA, 40=Noroeste, 41=Noreste, 42=Cuyo, 43=Pampeana, 44=Patagonia)")

message("\nRegional codes:")
region_codes <- basket_current %>% 
  distinct(region, codigo) %>% 
  arrange(codigo)
print(region_codes)

message("\nSample data (most recent):")
print(basket_current %>% filter(periodo >= "2024.1") %>% head(20))

# =============================================================================
# STEP 2: Calculate current CBT/CBA ratio (ENGHO 2004 coefficients)
# =============================================================================

message("\n=== CURRENT CBT/CBA COEFFICIENTS (from ENGHO 2004-2005) ===\n")

coefficients_current <- basket_current %>%
  mutate(coef_cbt_cba = CBT / CBA) %>%
  group_by(region) %>%
  summarise(
    avg_coefficient = mean(coef_cbt_cba, na.rm = TRUE),
    min_coefficient = min(coef_cbt_cba, na.rm = TRUE),
    max_coefficient = max(coef_cbt_cba, na.rm = TRUE),
    .groups = 'drop'
  ) %>%
  arrange(region)

print(coefficients_current)

message("\nNote: Current coefficients range from ~2.1 to ~2.7")
message("These reflect ENGHO 2004-2005 consumption patterns where food was ~37-47% of total expenses")

# =============================================================================
# STEP 3: TEMPLATE for ENGHO 2017-2018 based basket
# =============================================================================

message("\n=== CREATING TEMPLATE FOR ENGHO 2017-2018 BASKET ===\n")

# YOU NEED TO FILL IN THESE VALUES based on ENGHO 2017-2018 data:
# 
# Option A: If you have NEW CBT/CBA coefficients from ENGHO 2017-2018
# These would come from analyzing household consumption patterns in ENGHO 2017-2018
# and calculating what % of total consumption goes to food vs. non-food items
#
# Option B: Use the same CBA but update CBT coefficients
# Keep INDEC's official CBA (food basket) but adjust CBT using new consumption shares

# EXAMPLE: Hypothetical ENGHO 2017-2018 coefficients
# (You need to replace these with actual ENGHO 2017-2018 derived values)
coefficients_2017 <- tribble(
  ~region,      ~codigo, ~coef_2004, ~coef_2017,
  "GBA",        1,       2.408,      2.200,  # Food share increased (CBT/CBA decreased)
  "Noroeste",   40,      2.236,      2.100,
  "Noreste",    41,      2.256,      2.150,
  "Cuyo",       42,      2.567,      2.350,
  "Pampeana",   43,      2.407,      2.250,
  "Patagonia",  44,      2.734,      2.500
)

message("Hypothetical ENGHO 2017-2018 coefficients (EXAMPLE - REPLACE WITH REAL DATA):")
print(coefficients_2017)

message("\nNote on coefficient interpretation:")
message("  - Lower coefficient = food is larger share of total consumption")
message("  - Higher coefficient = non-food is larger share")
message("  - If ENGHO 2017-2018 shows food is now 45% of consumption, CBT/CBA = 1/0.45 = 2.22")

# =============================================================================
# STEP 4: Create custom basket using ENGHO 2017-2018 coefficients
# =============================================================================

message("\n=== GENERATING CUSTOM BASKET ===\n")

# Take official CBA values but recalculate CBT with new coefficients
basket_custom <- basket_current %>%
  select(region, periodo, CBA, codigo) %>%
  left_join(
    coefficients_2017 %>% select(region, coef_2017),
    by = "region"
  ) %>%
  mutate(
    CBT = CBA * coef_2017,  # NEW CBT using ENGHO 2017-2018 coefficient
    method = "ENGHO_2017"
  ) %>%
  select(region, periodo, CBA, CBT, codigo)

message("Custom basket structure:")
str(basket_custom)

message("\nSample of custom basket (recent periods):")
print(basket_custom %>% filter(periodo >= "2024.1") %>% head(20))

# =============================================================================
# STEP 5: Compare baskets
# =============================================================================

message("\n=== COMPARING BASKETS ===\n")

comparison <- basket_current %>%
  filter(periodo == "2025.1") %>%
  select(region, CBA_indec = CBA, CBT_indec = CBT) %>%
  left_join(
    basket_custom %>% 
      filter(periodo == "2025.1") %>%
      select(region, CBA_custom = CBA, CBT_custom = CBT),
    by = "region"
  ) %>%
  mutate(
    CBT_diff = CBT_custom - CBT_indec,
    CBT_diff_pct = (CBT_custom - CBT_indec) / CBT_indec * 100
  )

message("Comparison for 2025 Q1:")
print(comparison)

message("\nInterpretation:")
message("  - If CBT_custom < CBT_indec: New basket is lower → poverty rate will be LOWER")
message("  - If CBT_custom > CBT_indec: New basket is higher → poverty rate will be HIGHER")

# =============================================================================
# STEP 6: Save custom basket (if you want to use it)
# =============================================================================

# Uncomment to save:
# output_file <- "data/canasta_engho2017_custom.rds"
# saveRDS(basket_custom, output_file)
# message("\n✓ Saved custom basket to: ", output_file)

# =============================================================================
# HOW TO USE THE CUSTOM BASKET
# =============================================================================

message("\n=== HOW TO USE THIS CUSTOM BASKET ===\n")

cat("
To use your custom basket with calculate_poverty():

# Load EPH data
base <- get_microdata(year = 2025, trimester = 1, type = 'individual')

# Load your custom basket
basket_custom <- readRDS('data/canasta_engho2017_custom.rds')

# Calculate poverty with custom basket
result <- calculate_poverty(base, basket_custom, print_summary = TRUE)

# The result will have poverty rates based on ENGHO 2017-2018 consumption patterns
")

# =============================================================================
# DATA SOURCES YOU NEED
# =============================================================================

message("\n=== DATA YOU NEED TO COMPLETE THIS ===\n")

cat("
To create a proper ENGHO 2017-2018 based basket, you need:

1. ENGHO 2017-2018 consumption shares by region:
   - What % of total household consumption goes to FOOD?
   - What % goes to NON-FOOD items (housing, transport, clothing, etc.)?
   - These should vary by region (GBA, Cuyo, Noreste, etc.)

2. Calculate CBT/CBA coefficient:
   - If food is 40% of consumption: CBT/CBA = 1/0.40 = 2.50
   - If food is 45% of consumption: CBT/CBA = 1/0.45 = 2.22
   - If food is 35% of consumption: CBT/CBA = 1/0.35 = 2.86

3. Optional: Update CBA composition
   - INDEC's CBA is based on 2004-2005 food consumption patterns
   - You could also update WHAT foods are in the basket
   - But this requires detailed nutritional and consumption data

Sources:
  - INDEC ENGHO 2017-2018 published tables
  - https://www.indec.gob.ar/indec/web/Nivel4-Tema-4-45-145
  - Look for 'Estructura del gasto' (expenditure structure) by region
")

message("\n=== NEXT STEPS ===\n")

cat("
1. Find ENGHO 2017-2018 consumption structure data by region
2. Calculate food vs. non-food shares
3. Update the coefficients_2017 table above with REAL values
4. Run this script to generate the custom basket
5. Use the custom basket in your poverty analysis
6. Compare results: ENGHO 2004 vs. ENGHO 2017-2018
")

message("\n✓ Template ready. Replace hypothetical coefficients with actual ENGHO 2017-2018 data.")
