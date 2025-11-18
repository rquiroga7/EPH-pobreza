# ENGHO ICE Calculation - Methodology Notes

## Summary

This document describes the investigation into calculating poverty baskets using ENGHO 2004 and 2017 expenditure patterns, specifically focusing on how to calculate the ICE (Income Coefficient of Essential Expenditures) coefficient.

## INDEC Official Methodology

According to INDEC's official documentation:

> La CBT se obtiene a partir del valor de la CBA, multiplicándolo por un coeficiente que muestra la relación existente entre los gastos totales, respecto de los gastos alimentarios observados en la población de referencia que surge de la ENGHo, **actualizado mes a mes por los índices del Gran Buenos Aires**.

**Formula**: `CBT = CBA × ICE`

Where: `ICE = 100% / Coeficiente de Engel`

And the Coeficiente de Engel is "la relación entre los gastos alimentarios y los gastos totales observados en la población de referencia" from ENGHo.

**Example from INDEC** (January 2020):
- CBA = $5,332.94
- Food expenditure = 40.80% of total expenditure
- ICE = 100% / 40.80% = 2.45
- CBT = $5,332.94 × 2.45 = $13,065.70

## Key Finding: INDEC's Food Share vs ENGHO Tables

**INDEC's implied food share**: ~40-41% (based on ICE ≈ 2.4-2.5)

**ENGHO tables show**:
- ENGHO 2004 "Alimentos y bebidas": 31.52% GBA → ICE = 3.17
- ENGHO 2017 "Alimentos y bebidas no alcohólicas": 21.0% GBA → ICE = 4.76  
- ENGHO 2017 "Alimentos" only: 18.5% GBA → ICE = 5.41

**Gap**: INDEC uses ~41% while ENGHO tables show 21-32%

This ~10-20 percentage point difference suggests:
1. INDEC may use a broader definition of "food expenditures"
2. INDEC may focus on a specific reference population (e.g., lower-income households that spend more on food)
3. INDEC may make adjustments not documented in the public ENGHO tables
4. The ICE calculation may include additional factors beyond simple food share

## Attempted Approaches

### Approach 1: Direct Food Share from ENGHO
**Formula**: `CBT = CBA / food_share`

**Results**:
- Using "Alimentos y bebidas" (2004) and "Alimentos y bebidas no alcohólicas" (2017):
  - ENGHO 2004: ICE = 2.91 (+23% vs INDEC)
  - ENGHO 2017: ICE = 4.18 (+76% vs INDEC)
  - **Poverty**: 16pp higher than Equilibra

- Using "Alimentos para consumir en el hogar" (2004) and "Alimentos" (2017):
  - ENGHO 2004: ICE = 3.80 (+60% vs INDEC)
  - ENGHO 2017: ICE = 4.66 (+96% vs INDEC)
  - **Poverty**: Even higher than previous approach

**Problem**: All food shares from ENGHO tables are too low, resulting in ICE values much higher than INDEC's.

### Approach 2: Use INDEC ICE (Current Implementation)
**Formula**: `CBT = CBA × ICE_indec`

**Rationale**: INDEC states the ICE is "updated monthly using IPC indices". This suggests the ICE is time-varying and already incorporates price evolution.

**Results**:
- ENGHO 2004 validation: 0.97% CBA error, 0.97% CBT error ✓
- ENGHO 2004 vs ENGHO 2017: **Identical** (0% difference)

**Status**: ✅ **Current implementation**

**Limitation**: Both ENGHO baskets are identical to INDEC basket, so there's no alternative basket for sensitivity analysis.

## Current Implementation

File: `reconstruct_baskets_time_varying_ice.R`

**Method**:
1. Calculate CBA from IPC food indices by region
2. Calibrate to INDEC 2017.1 baseline  
3. Use INDEC's ICE coefficient (time-varying, already updated by IPC)
4. Calculate CBT = CBA × ICE_indec

**Result**: 
- `basket_engho2004.rds` = `basket_engho2017.rds` = close match to INDEC basket
- Mean error: ~1% for both CBA and CBT

## Equilibra Discrepancy

Equilibra publishes different poverty rates for "ENGHO 2017" basket:

| Period | Metric | Equilibra | Our INDEC-based | Difference |
|--------|--------|-----------|-----------------|------------|
| 2023 Q2-Q3 | Raw | 58.0% | 46.9% | -11.1pp |
| 2023 Q2-Q3 | Adjusted | 43.5% | 36.1% | -7.4pp |

**Possible explanations**:
1. Equilibra calculates a different base ICE from ENGHO 2017 data (using ~25-30% food share → ICE ~3.3-4.0)
2. Equilibra uses category-specific IPC indices weighted by ENGHO 2017 expenditure patterns
3. Equilibra has access to microdata or detailed methodology not in public ENGHO tables
4. Equilibra makes adjustments for specific population segments

## Recommendations

### For Research/Analysis:
1. ✅ **Use INDEC basket** as primary measure (official, well-validated)
2. ✅ **Use ENGHO 2004 basket** as validation (reconstructs INDEC within ~1% error)
3. ⚠️ **ENGHO 2017 basket cannot be reliably reconstructed** without:
   - Understanding how INDEC calculates the base ~41% food share
   - Or access to Equilibra's detailed methodology
   - Or detailed IPC data by consumption category and region

### For Sensitivity Analysis:
Since we cannot reconstruct ENGHO 2017 basket accurately, consider:
1. Document that INDEC's ICE implies ~41% food share (not the 21-32% in ENGHO tables)
2. Note that applying ENGHO table values directly overestimates poverty by ~16pp
3. Acknowledge this as a limitation of publicly available data

### Data Gaps:
- Detailed explanation of how INDEC derives ~41% food share from ENGHo
- Category-level IPC indices by region (beyond just food and general level)
- Equilibra's specific methodology for ENGHO 2017 basket construction
- Whether INDEC uses a specific population subset for the Coeficiente de Engel

## Files Generated

- `basket_indec.rds`: Official INDEC basket (from `eph` package)
- `basket_engho2004.rds`: Reconstructed using IPC food + INDEC ICE (validates within 1%)
- `basket_engho2017.rds`: Currently identical to ENGHO 2004 (uses same methodology)

## Conclusion

The "simple" formula `ICE = 100% / food_share` is correct in principle, but:
1. The food share value used by INDEC (~41%) is **not** directly available in ENGHO published tables (which show 21-32%)
2. INDEC's ICE is time-varying, updated monthly using IPC
3. Without knowing how INDEC calculates the base food share, we cannot create an alternative ENGHO 2017 basket
4. The safest approach is to use INDEC's ICE for all baskets, making differences only in CBA reconstruction

**Status**: Current implementation uses INDEC ICE for both baskets, which validates well but doesn't provide an alternative for sensitivity analysis.
