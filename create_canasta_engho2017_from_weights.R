#!/usr/bin/env Rscript
# =============================================================================
# Construct CBA and CBT from ENGHO 2017-2018 Expenditure Weights
# 
# This script shows how to build poverty baskets using ENGHO 2017-2018
# expenditure weights by "finalidad del gasto" (expenditure purpose) and region.
#
# Methodology:
# 1. ENGHO provides expenditure shares by category (food, housing, transport, etc.)
# 2. We calculate the food share for each region
# 3. We derive CBT/CBA ratio from: CBT/CBA = 1 / food_share
# 4. We apply this ratio to INDEC's official CBA to get updated CBT
#
# Alternative: We could also recalculate CBA itself using ENGHO 2017-2018 
# food consumption patterns, but that requires detailed nutritional data.
# =============================================================================

library(dplyr)
library(tidyr)
library(eph)
library(readr)

# =============================================================================
# STEP 1: Current INDEC basket (ENGHO 2004-2005 based)
# =============================================================================

message("=== LOADING CURRENT INDEC BASKET ===\n")

basket_indec <- get_poverty_lines(regional = TRUE)

current_ratios <- basket_indec %>%
  filter(periodo == "2025.1") %>%
  select(region, CBA, CBT) %>%
  mutate(
    CBT_CBA_ratio = CBT / CBA,
    food_share_pct = (CBA / CBT) * 100
  ) %>%
  arrange(region)

message("Current INDEC ratios (ENGHO 2004-2005 based):")
print(current_ratios)

message("\n✓ Food share ranges from 39% (Patagonia) to 48% (Noroeste)")
message("✓ CBT/CBA ratio ranges from 2.09 (Noroeste) to 2.56 (Patagonia)\n")

# =============================================================================
# STEP 2: TEMPLATE - Your ENGHO 2017-2018 expenditure weights
# =============================================================================

message("=== ENGHO 2017-2018 EXPENDITURE WEIGHTS (TEMPLATE) ===\n")

cat("
You mentioned you have 'ponderation weights of each finalidad del gasto for each region'.

ENGHO typically divides household expenditure into these categories:
1. Alimentos y bebidas (Food and beverages) - THIS IS WHAT WE NEED FOR CBA
2. Indumentaria y calzado (Clothing and footwear)
3. Vivienda, agua, electricidad, gas (Housing, utilities)
4. Equipamiento y mantenimiento del hogar (Home equipment and maintenance)
5. Atención médica y gastos de salud (Healthcare)
6. Transporte y comunicaciones (Transport and communications)
7. Esparcimiento, educación y cultura (Recreation, education, culture)
8. Bienes y servicios diversos (Other goods and services)

The weights should sum to 100% for each region.

Please provide the weights in this format:
")

# =============================================================================
# EXAMPLE TEMPLATE - REPLACE WITH YOUR ACTUAL ENGHO 2017-2018 DATA
# =============================================================================

# REPLACE THESE VALUES with your actual ENGHO 2017-2018 regional weights!
engho_2017_weights <- tribble(
  ~region,      ~food_weight, ~clothing, ~housing, ~health, ~transport, ~education, ~other,
  #------------ Food%         Cloth%     Housing%  Health%  Transport%  Educat%     Other%
  "GBA",        35.2,         5.8,       22.1,     8.3,     15.4,       7.2,        6.0,   # EXAMPLE
  "Noroeste",   42.5,         6.2,       18.5,     7.8,     12.3,       6.7,        6.0,   # EXAMPLE
  "Noreste",    41.8,         6.0,       19.2,     7.5,     13.0,       6.5,        6.0,   # EXAMPLE
  "Cuyo",       38.4,         5.9,       20.8,     8.1,     14.2,       6.8,        5.8,   # EXAMPLE
  "Pampeana",   36.7,         5.7,       21.5,     8.2,     14.8,       7.1,        6.0,   # EXAMPLE
  "Patagonia",  32.1,         5.5,       24.3,     8.8,     16.2,       7.3,        5.8    # EXAMPLE
) %>%
  mutate(
    total_check = food_weight + clothing + housing + health + transport + education + other,
    # Verify totals sum to 100%
    total_ok = abs(total_check - 100) < 0.1
  )

message("EXAMPLE ENGHO 2017-2018 weights (REPLACE WITH YOUR ACTUAL DATA):")
print(engho_2017_weights)

if (!all(engho_2017_weights$total_ok)) {
  warning("Some region weights don't sum to 100%! Check your data.")
}

# =============================================================================
# STEP 3: Calculate CBT/CBA ratio from food weights
# =============================================================================

message("\n=== CALCULATING CBT/CBA RATIOS FROM FOOD WEIGHTS ===\n")

# The logic:
# - If food is 40% of total consumption, then CBT/CBA = 100/40 = 2.50
# - If food is 35% of total consumption, then CBT/CBA = 100/35 = 2.86
# - Lower food share → higher CBT/CBA ratio (non-food is larger portion)

engho_2017_ratios <- engho_2017_weights %>%
  select(region, food_weight) %>%
  mutate(
    food_share_decimal = food_weight / 100,
    CBT_CBA_ratio_2017 = 1 / food_share_decimal
  )

message("CBT/CBA ratios derived from ENGHO 2017-2018:")
print(engho_2017_ratios)

# =============================================================================
# STEP 4: Compare ENGHO 2004 vs ENGHO 2017-2018
# =============================================================================

message("\n=== COMPARING ENGHO 2004 vs ENGHO 2017-2018 ===\n")

comparison <- current_ratios %>%
  select(region, food_share_2004 = food_share_pct, CBT_CBA_2004 = CBT_CBA_ratio) %>%
  left_join(
    engho_2017_ratios %>% 
      select(region, food_share_2017 = food_weight, CBT_CBA_2017 = CBT_CBA_ratio_2017),
    by = "region"
  ) %>%
  mutate(
    food_share_change = food_share_2017 - food_share_2004,
    ratio_change = CBT_CBA_2017 - CBT_CBA_2004,
    interpretation = case_when(
      food_share_change > 0 ~ "Food share INCREASED → poverty line will be LOWER",
      food_share_change < 0 ~ "Food share DECREASED → poverty line will be HIGHER",
      TRUE ~ "No change"
    )
  )

print(comparison)

message("\nInterpretation:")
message("  - If food share increased: Households spend MORE on food (relative to income)")
message("    → CBT/CBA ratio decreases → CBT becomes lower → poverty rate DECREASES")
message("  - If food share decreased: Households spend LESS on food (richer, more diverse consumption)")
message("    → CBT/CBA ratio increases → CBT becomes higher → poverty rate INCREASES")

# =============================================================================
# STEP 5: Construct new basket using ENGHO 2017-2018 ratios
# =============================================================================

message("\n=== CONSTRUCTING NEW BASKET WITH ENGHO 2017-2018 RATIOS ===\n")

# Option A: Keep INDEC's CBA, recalculate CBT with new ratios
basket_engho2017_option_a <- basket_indec %>%
  left_join(
    engho_2017_ratios %>% select(region, CBT_CBA_ratio_2017),
    by = "region"
  ) %>%
  mutate(
    CBT_original = CBT,
    CBT = CBA * CBT_CBA_ratio_2017,  # NEW CBT using ENGHO 2017-2018 ratio
    method = "ENGHO_2017_Option_A"
  ) %>%
  select(region, periodo, CBA, CBT, codigo)

message("Option A: Keep INDEC CBA, recalculate CBT with ENGHO 2017-2018 ratios")
message("Sample (2025 Q1):")
print(basket_engho2017_option_a %>% filter(periodo == "2025.1"))

# Compare 2025 Q1 values
message("\n=== IMPACT ON POVERTY LINE (2025 Q1) ===\n")

impact_2025q1 <- basket_indec %>%
  filter(periodo == "2025.1") %>%
  select(region, CBT_indec = CBT) %>%
  left_join(
    basket_engho2017_option_a %>% 
      filter(periodo == "2025.1") %>%
      select(region, CBT_engho2017 = CBT),
    by = "region"
  ) %>%
  mutate(
    CBT_diff = CBT_engho2017 - CBT_indec,
    CBT_diff_pct = (CBT_diff / CBT_indec) * 100,
    expected_poverty_impact = case_when(
      CBT_diff_pct < 0 ~ paste0("↓ Lower by ", round(abs(CBT_diff_pct), 1), "% → poverty rate will DECREASE"),
      CBT_diff_pct > 0 ~ paste0("↑ Higher by ", round(CBT_diff_pct, 1), "% → poverty rate will INCREASE"),
      TRUE ~ "No change"
    )
  )

print(impact_2025q1)

# =============================================================================
# STEP 6: Save the new basket (if satisfied with the weights)
# =============================================================================

message("\n=== READY TO SAVE ===\n")

cat("
To save and use this basket:

1. First, REPLACE the example weights above with your ACTUAL ENGHO 2017-2018 data
2. Re-run this script to verify the calculations
3. Uncomment the saveRDS line below to save
4. Use in poverty calculations with calculate_poverty()

Example code to save:
")

# Uncomment when ready:
# saveRDS(basket_engho2017_option_a, "data/canasta_engho2017.rds")
# message("✓ Saved to: data/canasta_engho2017.rds")

# =============================================================================
# STEP 7: How to use in poverty analysis
# =============================================================================

message("\n=== HOW TO USE THE NEW BASKET ===\n")

cat("
# Load EPH data
base <- get_microdata(year = 2025, trimester = 1, type = 'individual')

# Load your ENGHO 2017-2018 basket
basket_2017 <- readRDS('data/canasta_engho2017.rds')

# Calculate poverty with new basket
result <- calculate_poverty(base, basket_2017, print_summary = TRUE)

# Compare with official INDEC poverty
basket_indec <- get_poverty_lines(regional = TRUE)
result_indec <- calculate_poverty(base, basket_indec, print_summary = TRUE)

# The difference shows the impact of using ENGHO 2017-2018 vs ENGHO 2004-2005
")

# =============================================================================
# ADDITIONAL NOTES
# =============================================================================

message("\n=== IMPORTANT METHODOLOGICAL NOTES ===\n")

cat("
1. FOOD BASKET (CBA):
   - We're keeping INDEC's official CBA (based on nutritional requirements)
   - CBA should theoretically not change much between ENGHO 2004 and 2017
   - It's based on minimum calories/nutrients needed, not consumption patterns
   
2. TOTAL BASKET (CBT):
   - CBT = CBA × (1 / food_share)
   - This captures how much total income is needed if food_share% goes to food
   - ENGHO 2017-2018 food shares reflect more recent consumption patterns
   
3. ALTERNATIVE APPROACH (more complex):
   - Recalculate CBA itself using ENGHO 2017-2018 food consumption
   - This requires detailed data on: 
     * Which foods households consume (kg of bread, liters of milk, etc.)
     * Nutritional content of each food
     * Prices by region
   - Much more data-intensive
   
4. WHAT YOU NEED FROM ENGHO 2017-2018:
   - 'Cuadro de estructura del gasto por región'
   - Percentage of total household expenditure on 'Alimentos y bebidas'
   - By region: GBA, NOA, NEA, Cuyo, Pampeana, Patagonia
   
5. WHERE TO FIND IT:
   - INDEC website: https://www.indec.gob.ar/indec/web/Nivel4-Tema-4-45-145
   - Publication: 'Encuesta Nacional de Gastos de los Hogares 2017-2018'
   - Look for: 'Estructura del gasto de los hogares' tables
")

message("\n✓ Template ready!")
message("✓ Replace example weights with your ENGHO 2017-2018 data and re-run\n")
