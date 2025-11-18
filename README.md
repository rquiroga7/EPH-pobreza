# EPH Income Inequality Analysis (2015-2025)

## Overview

This repository contains comprehensive analyses of Argentina's income distribution using EPH (Encuesta Permanente de Hogares) data from INDEC, with corrections for systematic under-reporting using SIPA administrative records and CEDLAS adjustment coefficients.

## 🔥 Key Finding

**Argentina's top 1% controls 16.4% of all income (2024), not 7.6% as official statistics suggest.**

When accounting for income under-reporting using:
1. SIPA administrative wage records (OEDE)
2. CEDLAS percentile adjustment coefficients (Albina et al. 2024)

The measured inequality **more than doubles**, placing Argentina among the most unequal countries globally (similar to USA, approaching South Africa).

## Main Analyses

### 1. Poverty Analysis with CBT ⭐ NEW
**Script**: `analyze_poverty_with_adjustments.R`  
**Documentation**: `POVERTY_ANALYSIS.md`

Calculates poverty rates using official INDEC CBT (Canasta Básica Total) and compares how income adjustments affect poverty measurement.

**Key Finding - The Paradox**:
- **For inequality**: Adjustments reveal Top 1% controls 16.4% (not 7.6%) → **More unequal**
- **For poverty**: Adjustments reveal 45.98% poor (not 50.32%) → **Less poor**

**Why?** CEDLAS coefficients are higher for the poorest (lifts them above poverty line) AND highest for the richest (widens the gap). Fewer people below absolute poverty, but more extreme concentration at the top.

**Results (2024)**:
- Original EPH poverty: 64.81%
- Fully Adjusted poverty: 59.00% [-5.82 pp]
- ~1.7 million fewer people are "truly poor" than official statistics suggest

**Outputs**:
- `outputs/poverty_rates_adjusted_2016_2025.csv`
- `outputs/poverty_rates_timeseries_2016_2025.png`
- `outputs/poverty_rate_differences_2016_2025.png`

### 2. Adjusted Income Distribution Analysis
**Script**: `analyze_income_distribution_adjusted.R`  
**Documentation**: `ADJUSTED_INCOME_ANALYSIS.md` (detailed) | `ADJUSTED_INCOME_SUMMARY.md` (executive summary)

Applies two layers of corrections to EPH income data:
- **SIPA/EPH ratio**: Corrects for aggregate under-reporting (~15-20%)
- **CEDLAS coefficients**: Corrects for differential under-reporting by income percentile

**Key Results (2024)**:
- Top 1% share: 7.60% (original) → **16.40%** (adjusted) [+8.80 pp]
- Bottom 33% share: 10.75% → 8.29% [-2.46 pp]
- Middle 33% share: 23.82% → 18.41% [-5.41 pp]

**Outputs**:
- `outputs/income_distribution_adjusted_2015_2025.csv`
- `outputs/income_distribution_comparison_faceted_2015_2025.png`
- `outputs/top1_share_adjustments_timeseries_2015_2025.png`

### 3. EPH-SIPA Comparison Analysis
**Script**: `load_and_compare_sipa_eph.R`  
**Documentation**: `SIPA_EPH_FINAL_RESULTS.md`

Compares EPH survey income data with SIPA (Sistema Integrado Previsional Argentino) administrative payroll records to estimate income under-reporting.

**Methodology**:
- SIPA data from OEDE (Observatorio de Empleo y Dinámica Empresarial)
- Private sector formal workers only (PP04A=2)
- 1-month lag adjustment (SIPA Mar-May vs EPH Q2 Apr-Jun)
- 83% net conversion factor (Paola 2025, cited by Equilibra)

**Key Results**:
- EPH reports 84.2% of SIPA incomes on average (2019-2024)
- 89.3% in 2025 (improved reporting)
- Within 4.0pp of Equilibra study results (validation)

**Outputs**:
- `outputs/sipa_eph_q2_comparison_yearly.csv`
- `outputs/sipa_vs_eph_q2_mean_yearly.png`
- `outputs/eph_vs_sipa_comparison_with_equilibra.png`

### 4. Income Inequality Evolution (2015-2025)
**Script**: `analyze_inequality_evolution_2015_2025.R`  
**Documentation**: `INEQUALITY_ANALYSIS_2015_2025.md`

Historical analysis of income concentration using original EPH data:
- Top 1% vs Bottom 50% income shares
- Decile-level breakdowns
- Validated against INDEC official statistics (±0.2% accuracy)

**Outputs**:
- `outputs/inequality_evolution_2015_2025_q2.csv`
- Multiple visualization PNGs

### 5. Income Distribution by Terciles
**Script**: `analyze_income_distribution_terciles.R`  
**Documentation**: `TERCILES_ANALYSIS_2015_2025.md`

Analyzes income distribution across four population segments:
- Bottom 33%, Middle 33%, Top 33% (excl. top 1%), Top 1%

**Outputs**:
- `outputs/income_distribution_terciles_2015_2025.csv`
- `outputs/income_distribution_stacked_bars_2015_2025.png`
- `outputs/income_distribution_100pct_stacked_2015_2025.png`

### 6. Educational Analysis (Original Project)
**Script**: `eph_educacion_universitaria_vive_con_padres.R`

Original analysis replicating "Argentinos Por la Educación" study on university students living with parents (2019-2023).

## Quick Start

### Prerequisites
```r
install.packages(c("eph", "dplyr", "tidyr", "ggplot2", "readxl", "scales", "lubridate"))
```

### Run Complete Analysis
```bash
# 1. Cache EPH data and calculate inequality metrics
Rscript analyze_inequality_evolution_2015_2025.R

# 2. Compare EPH with SIPA administrative data
Rscript load_and_compare_sipa_eph.R

# 3. Apply adjustments and recalculate distribution
Rscript analyze_income_distribution_adjusted.R

# 4. Calculate poverty rates with CBT
Rscript analyze_poverty_with_adjustments.R
```

## Data Sources

1. **EPH (Encuesta Permanente de Hogares)**
   - Source: INDEC (Instituto Nacional de Estadística y Censos)
   - Coverage: Urban Argentina, Q2 data (2015-2025)
   - Sample: ~60,000 individuals per quarter
   - URL: https://www.indec.gob.ar/

2. **SIPA (Sistema Integrado Previsional Argentino)**
   - Source: OEDE, Ministerio de Trabajo
   - Coverage: Formal private sector workers (~4M)
   - File: `nacional_serie_remuneraciones_mensual_5.xlsx`

3. **CEDLAS Adjustment Coefficients**
   - Source: Albina, Laguinge, Gasparini, Tornarolli, Cruces, Afonso (2024)
   - Institution: CEDLAS, Universidad Nacional de La Plata
   - File: `coef_ajuste.xlsx` (sheet "coef_p")
   - URL: https://www.cedlas.econo.unlp.edu.ar/wp/estadisticas/ingresoajustado/

## Key Files

### Analysis Scripts
- `analyze_poverty_with_adjustments.R` - **Poverty rates with CBT**
- `analyze_income_distribution_adjusted.R` - **Main analysis with corrections**
- `load_and_compare_sipa_eph.R` - EPH-SIPA comparison
- `analyze_inequality_evolution_2015_2025.R` - Historical inequality trends
- `analyze_income_distribution_terciles.R` - Tercile analysis (original EPH)

### Documentation
- `POVERTY_ANALYSIS.md` - **Poverty measurement with adjustments**
- `ADJUSTED_INCOME_SUMMARY.md` - **Executive summary of main findings**
- `ADJUSTED_INCOME_ANALYSIS.md` - **Detailed methodology**
- `SIPA_EPH_FINAL_RESULTS.md` - SIPA comparison results
- `INEQUALITY_ANALYSIS_2015_2025.md` - Historical analysis details
- `TERCILES_ANALYSIS_2015_2025.md` - Tercile methodology

### Data Files
- `coef_ajuste.xlsx` - CEDLAS percentile adjustment coefficients
- `nacional_serie_remuneraciones_mensual_5.xlsx` - SIPA salary data
- `outputs/*.csv` - All results in CSV format
- `outputs/*.rds` - Cached EPH data by year/quarter

## International Context

### Top 1% Income Share Comparison

| Country | Share | Source |
|---------|-------|--------|
| South Africa | 19.2% | WID.world |
| United States | 18.8% | Piketty et al. |
| **Argentina (adjusted)** | **16.4%** | **This study** |
| Germany | 12.7% | WID.world |
| Brazil | 11.3% | WID.world |
| France | 10.4% | WID.world |
| Argentina (official) | 7.6% | EPH/INDEC |

## References

1. Albina, J., Laguinge, J., Gasparini, L., Tornarolli, L., Cruces, G., & Afonso, J. (2024). *Ajuste de ingresos por percentil*. CEDLAS-UNLP.

2. Equilibra (2024). *Documento de Trabajo 8: Subdeclaración de ingresos en la EPH*.

3. INDEC. *Encuesta Permanente de Hogares (EPH)*.

4. OEDE. *SIPA - Serie de remuneraciones*. Ministerio de Trabajo.

5. Piketty, T., Saez, E., & Zucman, G. (2018). Distributional National Accounts. *QJE*, 133(2).

## License

Data sources are public (INDEC, OEDE, CEDLAS). Analysis code is provided for reproducibility and academic use.

---

**Last Updated**: November 12, 2025  
**Contact**: See repository for analysis details and source code
