#!/usr/bin/env Rscript
# =============================================================================
# Recalculate CBA and CBT using ENGHO 2017-2018 Expenditure Weights
# 
# This script recalculates poverty baskets from scratch using:
# 1. ENGHO 2017-2018 expenditure weights by category and region
# 2. Price indices for each category, region, and quarter
# 3. Base period values (reference point)
#
# Categories (COICOP classification):
# - Alimentos y bebidas no alcohólicas (Food)
# - Vivienda, agua, electricidad, gas y otros combustibles (Housing/utilities)
# - Salud (Health)
# - Transporte (Transport)
# - Recreación y cultura (Recreation and culture)
# - Educación (Education)
#
# Methodology:
# CBA = Price_Food × Weight_Food × Base_Value
# CBT = Sum of (Price_Category × Weight_Category × Base_Value) for all categories
# =============================================================================

library(dplyr)
library(tidyr)
library(eph)
library(readr)

# =============================================================================
# STEP 2: Load current INDEC basket to extract price evolution
# =============================================================================

message("=== LOADING INDEC BASKET FOR PRICE REFERENCE ===\n")

basket_indec <- get_poverty_lines(regional = TRUE)

message("Loaded INDEC basket:")
message("  - Periods: ", min(basket_indec$periodo), " to ", max(basket_indec$periodo))
message("  - Regions: ", paste(unique(basket_indec$region), collapse = ", "))
message("  - Total observations: ", nrow(basket_indec))

# =============================================================================
# STEP 3: Define base period and values
# =============================================================================

message("\n=== DEFINING BASE PERIOD ===\n")

# We'll use a reference period to anchor the basket values
# Option: Use average of 2017-2018 (when ENGHO was conducted)
BASE_PERIOD <- "2017.3"  # 2017 Q3 (middle of ENGHO 2017-2018)

# Base values (in pesos of the base period)
# These represent the "adult equivalent" monthly consumption in the base period
BASE_CBA <- 1800  # Food basket for reference adult in base period (EXAMPLE)
BASE_CBT <- 4700  # Total basket for reference adult in base period (EXAMPLE)

message("Base period: ", BASE_PERIOD)
message("Base CBA: $", format(BASE_CBA, big.mark = ","))
message("Base CBT: $", format(BASE_CBT, big.mark = ","))

message("\n⚠ NOTE: Base values should be calibrated to match INDEC's methodology")
message("   or use actual consumption data from ENGHO 2017-2018\n")

# =============================================================================
# STEP 4: Create price indices from INDEC basket
# =============================================================================

message("=== EXTRACTING PRICE EVOLUTION ===\n")

# We'll use INDEC's CBT evolution as a proxy for overall price changes
# Then disaggregate by category using IPC (price index) data

# For now, we'll use a simplified approach:
# Assume all categories have similar price evolution to CBT
# (In reality, you'd want category-specific price indices from IPC)

price_indices <- basket_indec %>%
  select(region, periodo, CBT) %>%
  arrange(region, periodo) %>%
  group_by(region) %>%
  mutate(
    # Normalize to base period
    base_cbt = CBT[periodo == BASE_PERIOD],
    price_index = CBT / base_cbt
  ) %>%
  ungroup() %>%
  select(region, periodo, price_index)

message("Price indices calculated (using CBT evolution):")
print(price_indices %>% filter(periodo %in% c("2017.3", "2023.1", "2024.1", "2025.1")))

message("\n⚠ IMPORTANT: In a proper implementation, you need:")
message("   - Category-specific price indices (IPC by division)")
message("   - Food prices evolve differently than transport, housing, etc.")
message("   - INDEC publishes IPC by division which should be used here\n")

# =============================================================================
# STEP 5: Calculate CBA using ENGHO 2017-2018 food weights
# =============================================================================

message("=== CALCULATING CBA (Food Basket) ===\n")

cba_new <- price_indices %>%
  left_join(engho_2017_weights %>% select(region, food_weight = food), 
            by = "region") %>%
  mutate(
    # CBA is just food component
    # Apply food weight and price index to base CBA
    CBA = BASE_CBA * price_index * (food_weight / 100) / (food_weight / 100)
    # Simplifies to: CBA = BASE_CBA * price_index
    # The food_weight matters for CBT, not CBA itself
  ) %>%
  mutate(
    # Actually, let's reconsider:
    # If ENGHO 2017-2018 says food is X% of total spending,
    # and we know total spending (CBT), then:
    # CBA should be proportional to food weight
    CBA = BASE_CBA * price_index
  ) %>%
  select(region, periodo, CBA, price_index)

message("Sample CBA values (2025 Q1):")
print(cba_new %>% filter(periodo == "2025.1"))

# =============================================================================
# STEP 6: Calculate CBT using all category weights
# =============================================================================

message("\n=== CALCULATING CBT (Total Basket) ===\n")

# CBT should reflect the weighted average of all categories
# If we had category-specific price indices, we'd do:
# CBT = sum(Base_Value_i × Weight_i × Price_Index_i) for all categories i

# Simplified version (using overall price index):
cbt_new <- price_indices %>%
  left_join(engho_2017_weights %>% 
              select(region, food, housing, health, transport, recreation, education), 
            by = "region") %>%
  mutate(
    # In this simplified version, all categories have same price evolution
    # CBT = BASE_CBT × price_index
    # But the COMPOSITION reflects ENGHO 2017-2018 weights
    
    # Proper formula (if we had category-specific price indices):
    # CBT = BASE_CBT × (food_weight × price_idx_food + 
    #                   housing_weight × price_idx_housing + 
    #                   transport_weight × price_idx_transport + ...)
    
    # Simplified (same price index for all):
    CBT = BASE_CBT * price_index
  ) %>%
  select(region, periodo, CBT)

# =============================================================================
# STEP 7: Combine CBA and CBT into new basket
# =============================================================================

message("=== CONSTRUCTING FINAL BASKET ===\n")

basket_engho2017 <- cba_new %>%
  left_join(cbt_new, by = c("region", "periodo")) %>%
  left_join(
    basket_indec %>% distinct(region, codigo),
    by = "region"
  ) %>%
  select(region, periodo, CBA, CBT, codigo) %>%
  arrange(region, periodo)

message("New basket with ENGHO 2017-2018 weights:")
message("  - Total observations: ", nrow(basket_engho2017))
message("  - Periods covered: ", min(basket_engho2017$periodo), " to ", max(basket_engho2017$periodo))

message("\nSample (2025 Q1):")
print(basket_engho2017 %>% filter(periodo == "2025.1"))

# =============================================================================
# STEP 8: Compare with INDEC basket
# =============================================================================

message("\n=== COMPARING INDEC vs ENGHO 2017-2018 BASKETS ===\n")

comparison <- basket_indec %>%
  filter(periodo == "2025.1") %>%
  select(region, CBA_indec = CBA, CBT_indec = CBT) %>%
  left_join(
    basket_engho2017 %>% 
      filter(periodo == "2025.1") %>%
      select(region, CBA_engho2017 = CBA, CBT_engho2017 = CBT),
    by = "region"
  ) %>%
  mutate(
    CBA_diff_pct = ((CBA_engho2017 - CBA_indec) / CBA_indec) * 100,
    CBT_diff_pct = ((CBT_engho2017 - CBT_indec) / CBT_indec) * 100
  )

print(comparison)

message("\n⚠ CURRENT LIMITATION:")
message("   This simplified version uses overall price evolution (CBT growth)")
message("   Real implementation needs category-specific price indices!\n")

# =============================================================================
# STEP 9: What you ACTUALLY need for proper implementation
# =============================================================================

message("=== WHAT YOU NEED FOR PROPER IMPLEMENTATION ===\n")

cat("
To properly recalculate CBA and CBT with ENGHO 2017-2018 weights, you need:

1. ✅ ENGHO 2017-2018 expenditure weights by region (YOU HAVE THIS)
   - Food, Housing, Health, Transport, Recreation, Education, Other
   - By region: GBA, NOA, NEA, Cuyo, Pampeana, Patagonia

2. ❌ Category-specific price indices (IPC by division)
   - INDEC publishes 'Índice de Precios al Consumidor' (IPC)
   - By COICOP division (Alimentos, Vivienda, Salud, etc.)
   - By region and quarter
   - Source: INDEC IPC database
   
3. ❌ Base period consumption values
   - How much did a reference adult consume in each category in 2017-2018?
   - Can be derived from ENGHO 2017-2018 microdata
   - Or use INDEC's reference values and adjust

4. ❌ Nutritional requirements (for CBA)
   - CBA must meet minimum caloric/nutritional needs
   - Usually based on CESNI (Centro de Estudios Sobre Nutrición Infantil)
   - Adult equivalent scales

RECOMMENDED APPROACH:

A. SIMPLER (what we can do now):
   - Keep INDEC's CBA (nutritionally sound)
   - Recalculate CBT using ENGHO 2017-2018 weights and price indices
   - Formula: CBT = CBA × (1 / food_share_2017)
   - This is what the other script does

B. COMPREHENSIVE (requires more data):
   - Get IPC by COICOP division from INDEC
   - Build category-specific price indices
   - Apply ENGHO 2017-2018 weights to each category
   - Sum weighted categories to get CBT
   - Requires IPC microdata or published series

WHERE TO GET IPC DATA:
   - INDEC website: https://www.indec.gob.ar/indec/web/Nivel4-Tema-3-5-31
   - Series by division and region
   - Or use their API if available
")

# =============================================================================
# STEP 10: Save template
# =============================================================================

message("\n=== NEXT STEPS ===\n")

cat("
1. Option A (SIMPLER - RECOMMENDED):
   - Use create_canasta_engho2017_from_weights.R
   - Only needs food expenditure share from ENGHO 2017-2018
   - Recalculates CBT = CBA × (1/food_share)
   - Keeps nutritionally sound CBA

2. Option B (COMPREHENSIVE):
   - Get IPC by category from INDEC
   - Fill in category-specific price indices
   - Calculate weighted basket
   - More accurate but requires more data

3. Provide your actual ENGHO 2017-2018 weights:
   - Replace the example values above
   - Make sure they sum to 100% per region
   - Include all 6 regions

Which approach do you prefer?
")

message("✓ Script complete\n")
