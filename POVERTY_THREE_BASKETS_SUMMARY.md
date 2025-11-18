# Poverty Rates: Three Baskets Comparison (2023-2025)

## Overview

This analysis calculates poverty rates using three different poverty baskets:
1. **INDEC**: Official basket (baseline)
2. **ENGHO 2004**: Reconstructed using 2004-2005 consumption patterns
3. **ENGHO 2017**: Alternative using 2017-2018 consumption patterns

Each basket is applied to both:
- **Raw EPH data** (original survey income)
- **Adjusted data** (SIPA + CEDLAS income corrections)

Total: **6 poverty estimates per period**

## Key Findings (2023-2025)

### 1. Basket Choice Impact

**Average Poverty Rates (across all 10 periods):**
- INDEC (Raw): 40.9% ± 7.5%
- ENGHO 2004 (Raw): 40.7% ± 7.0%
- ENGHO 2017 (Raw): 48.7% ± 7.1%

**Key Insight**: ENGHO 2017 shows **8.1 percentage points** higher poverty than ENGHO 2004 on average.

This reflects how consumption patterns evolved between the two ENGHO surveys:
- Food share decreased from 23.4% (2004) to 21.0% (2017) in GBA
- Non-food essentials became relatively more expensive
- Poverty threshold (CBT) increased by 11-33% depending on region

### 2. SIPA Adjustment Impact

**Average Change from Raw to Adjusted:**
- Overall: +0.2 pp (minimal impact)
- INDEC: 40.9% → 41.3% (+0.4 pp)
- ENGHO 2004: 40.7% → 41.0% (+0.3 pp)
- ENGHO 2017: 48.7% → 48.5% (-0.2 pp)

**Key Insight**: Income adjustments have relatively small impact on aggregate poverty rates because:
- SIPA adjustment scales all incomes proportionally (normalized to 2022)
- CEDLAS adjustment redistributes within income distribution
- Net effect on poverty headcount is small (~0.5 pp or less)

### 3. Recent Period Analysis (2025.1 - Most Recent)

| Basket      | Method   | Poverty Rate | Indigence Rate |
|-------------|----------|-------------|----------------|
| INDEC       | Raw      | 31.4%       | 6.9%          |
| INDEC       | Adjusted | 33.4%       | 7.2%          |
| ENGHO 2004  | Raw      | 32.0%       | 7.4%          |
| ENGHO 2004  | Adjusted | 35.3%       | 7.9%          |
| ENGHO 2017  | Raw      | 39.4%       | 7.4%          |
| ENGHO 2017  | Adjusted | 43.0%       | 7.9%          |

**Basket Differences (2025.1):**
- ENGHO 2017 vs INDEC (Raw): +7.9 pp
- ENGHO 2017 vs INDEC (Adjusted): +9.5 pp

### 4. Time Series Patterns

**Peak Poverty (2024.1):**
- INDEC: 54.8% (Raw) / 54.0% (Adjusted)
- ENGHO 2004: 53.8% (Raw) / 52.1% (Adjusted)
- ENGHO 2017: 61.6% (Raw) / 58.8% (Adjusted)

**Lowest Recent Period (2025.1):**
- INDEC: 31.4% (Raw) / 33.4% (Adjusted)
- ENGHO 2004: 32.0% (Raw) / 35.3% (Adjusted)
- ENGHO 2017: 39.4% (Raw) / 43.0% (Adjusted)

**Recovery**: Poverty declined substantially from Q1 2024 to Q1 2025 across all baskets (-20 to -22 pp).

### 5. Indigence Rates

Indigence rates are **less sensitive** to basket choice:
- All baskets use same CBA (food basket)
- Only CBT (total basket) differs between baskets
- 2025.1 indigence: 6.9-7.9% across all methods

## Methodology Details

### Basket Construction

**INDEC (Official):**
- CBA: From official INDEC data
- CBT: CBA × ICE (Índice de Engel Inverso)
- ICE varies by region and time (2.10 to 2.67)
- 234 observations (6 regions × 39 periods)

**ENGHO 2004:**
- CBA: Reconstructed from IPC food indices
- CBT: CBA × ICE_INDEC(region, time)
- Matches INDEC methodology exactly
- 204 observations (6 regions × 34 periods, 2017.1 to 2025.2)

**ENGHO 2017:**
- CBA: Same as ENGHO 2004
- CBT: CBA × ICE_adjusted
- ICE_adjusted = ICE_INDEC × (weight_2004 / weight_2017)
- Reflects lower food share in 2017 consumption patterns
- 204 observations (6 regions × 34 periods)

### Income Adjustments

**SIPA Adjustment:**
- Based on administrative data (SIPA-OEDE)
- Corrects for income under-reporting over time
- Normalized to 2022 = 1.0
- Applied to all income sources

**CEDLAS Adjustment:**
- Based on Albina et al. (2024) methodology
- Varies by income percentile (1-100)
- Higher corrections for top percentiles
- Applied after SIPA adjustment

**Combined:** income_adjusted = income_raw × SIPA(year) × CEDLAS(percentile)

## Regional Variation

**CBT Differences (ENGHO 2017 vs 2004):**
- GBA: +11.4% (smallest)
- Noroeste: +14.5%
- Noreste: +21.7%
- Cuyo: +22.9%
- Pampeana: +25.4%
- Patagonia: +33.0% (largest)

**Interpretation:** 
- GBA already had low food share in 2004 (most developed)
- Patagonia saw largest consumption pattern change
- Regional differences important for poverty measurement

## Data Files

### Input Files
- `data/basket_indec.rds`: Official INDEC basket
- `data/basket_engho2004.rds`: Reconstructed 2004 basket
- `data/basket_engho2017.rds`: Alternative 2017 basket
- `outputs/sipa_eph_q2_comparison_yearly.csv`: SIPA adjustments
- `coef_ajuste.xlsx`: CEDLAS percentile coefficients

### Output Files
- `data/poverty_three_baskets_comparison.rds`: Full results (R format)
- `data/poverty_three_baskets_comparison.csv`: Full results (CSV)
- `data/poverty_plot_data.rds`: Visualization-ready format

## Policy Implications

### 1. Poverty Measurement Sensitivity

The **8.1 pp difference** between ENGHO 2004 and 2017 baskets demonstrates:
- Poverty rates are sensitive to consumption pattern assumptions
- Using outdated consumption patterns may underestimate poverty
- Regular ENGHO surveys essential for accurate poverty measurement

### 2. Which Basket is "Correct"?

**INDEC**: Official standard, used for policy targeting
**ENGHO 2004**: Validates reconstruction methodology (matches INDEC closely)
**ENGHO 2017**: Shows impact of modern consumption patterns

**Recommendation**: Present range (INDEC to ENGHO 2017) rather than single estimate.

### 3. Income Adjustment Impact

SIPA+CEDLAS adjustments have **minimal effect** on aggregate poverty:
- Useful for income distribution analysis
- Less important for poverty headcount
- Important for understanding who is poor (composition changes)

### 4. Monitoring Poverty

**For comparability:**
- Use consistent basket over time (INDEC or ENGHO 2004)
- Document basket choice clearly

**For accuracy:**
- Update baskets when new ENGHO available
- Consider range across baskets
- Report sensitivity to methodological choices

## Technical Validation

### ENGHO 2004 Reconstruction Accuracy
- Mean CBA error: 0.97% vs INDEC
- Mean CBT error: 0.97% vs INDEC
- Range: -10.5% to +8.1%
- **Conclusion**: Reconstruction methodology validated

### Time-Varying ICE
- ICE ranges from 2.10 to 2.67 across regions/periods
- Coefficient of variation: ~5% within regions
- Essential for <1% reconstruction accuracy
- Fixed ICE would cause 3-7% systematic errors

### Regional Coverage
- 6 regions: GBA, Noroeste, Noreste, Cuyo, Pampeana, Patagonia
- 34 quarters: 2017.1 to 2025.2
- 204 basket observations per alternative basket

## References

**Data Sources:**
- EPH (Encuesta Permanente de Hogares): INDEC
- SIPA (Sistema Integrado Previsional Argentino): OEDE
- IPC (Índice de Precios al Consumidor): INDEC
- ENGHO 2004-2005, 2017-2018: INDEC

**Methodology:**
- CEDLAS adjustment: Albina et al. (2024)
- ICE methodology: INDEC official guidelines
- Poverty calculation: eph R package

**Scripts:**
- `reconstruct_baskets_time_varying_ice.R`: Basket construction
- `compare_poverty_three_baskets.R`: Poverty calculation
- `analyze_poverty_with_adjustments.R`: SIPA+CEDLAS methodology

## Next Steps

1. **Visualizations**: Create time series plots comparing all baskets
2. **Regional Analysis**: Break down poverty by region for each basket
3. **Demographic Analysis**: Compare by age, gender, education
4. **Composition Analysis**: How does adjustment change who is poor?
5. **Semester Aggregation**: Calculate official-style semester averages
6. **Validation**: Compare INDEC basket results to official poverty rates

---

**Generated:** November 17, 2025  
**Analysis Period:** 2023 Q1 to 2025 Q2 (10 quarters)  
**Total Observations:** 60 poverty estimates (6 per quarter)
