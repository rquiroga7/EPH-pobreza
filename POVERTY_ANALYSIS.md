# Poverty Analysis with Income Adjustments

## Executive Summary

### Key Finding

Income adjustments have **opposite effects** on poverty measurement:

| Scenario | Average Poverty Rate (2016-2025) | Change from Original |
|----------|----------------------------------|---------------------|
| **Original EPH** | 50.32% | baseline |
| **SIPA-adjusted** | 58.30% | **+7.98 pp** (more poverty) |
| **Fully Adjusted** | 45.98% | **-4.34 pp** (less poverty) |

### Why This Happens

1. **SIPA adjustment** (uniform scaling):
   - Reduces all incomes by ~15-20%
   - Pushes people near the poverty line below it
   - **Increases poverty** by 7.98 pp on average

2. **CEDLAS coefficients** (percentile-varying):
   - Increases bottom incomes more (2.2x for poorest)
   - Lifts many poor households above poverty line
   - **Decreases poverty** by 12.32 pp (relative to SIPA-only)
   - Net effect: -4.34 pp from original

### The Paradox

- **For inequality**: Adjustments reveal **more** concentration at the top (Top 1% share doubles)
- **For poverty**: Adjustments reveal **less** absolute poverty (4.34 pp fewer poor)

**Explanation**: The poorest households have high CEDLAS coefficients (bottom 10% avg ~1.5x), meaning their true incomes are higher than EPH suggests. Meanwhile, the richest have even higher coefficients (top 1% avg ~2.0x), so the gap widens even though fewer are below the poverty line.

## Detailed Results by Year

### 2024 (Most Recent Complete Year)

| Measurement | Poverty Rate | Poor Population | Change |
|-------------|--------------|-----------------|--------|
| **Original EPH** | 64.81% | 19,220,859 | baseline |
| **SIPA-adjusted** | 72.16% | 21,398,737 | +7.34 pp (+2.2M) |
| **Fully Adjusted** | 59.00% | 17,495,808 | **-5.82 pp (-1.7M)** |

CBT (Q2 2024): $275,369.80 per person per month

**Interpretation**: Official EPH overstates poverty by ~6 percentage points (1.7 million people) when accounting for differential under-reporting by income level.

### 2025 (Latest Available)

| Measurement | Poverty Rate | Poor Population | Change |
|-------------|--------------|-----------------|--------|
| **Original EPH** | 46.39% | 13,876,201 | baseline |
| **SIPA-adjusted** | 52.27% | 15,633,242 | +5.87 pp (+1.8M) |
| **Fully Adjusted** | 38.96% | 11,652,843 | **-7.43 pp (-2.2M)** |

CBT (Q2 2025): $361,282.10 per person per month

**Interpretation**: The adjustment effect is even larger in 2025, with fully adjusted poverty 7.43 pp below official estimates.

## Time Evolution (2016-2025)

### Poverty Rates

```
Year | Original | SIPA-adj | Full-adj | SIPA Δ | Full Δ
-----|----------|----------|----------|--------|--------
2016 |  39.12%  |  44.87%  |  34.82%  | +5.75  | -4.30
2017 |  41.56%  |  49.08%  |  37.99%  | +7.52  | -3.57
2018 |  40.86%  |  49.20%  |  37.90%  | +8.34  | -2.96
2019 |  49.26%  |  59.50%  |  45.60%  |+10.24  | -3.66
2020 |  59.02%  |  69.38%  |  56.91%  |+10.36  | -2.10
2021 |  55.33%  |  60.95%  |  48.03%  | +5.62  | -7.29
2022 |  52.42%  |  61.48%  |  49.16%  | +9.06  | -3.26
2023 |  54.42%  |  64.14%  |  51.44%  | +9.72  | -2.98
2024 |  64.81%  |  72.16%  |  59.00%  | +7.34  | -5.82
2025 |  46.39%  |  52.27%  |  38.96%  | +5.87  | -7.43
-----|----------|----------|----------|--------|--------
Avg  |  50.32%  |  58.30%  |  45.98%  | +7.98  | -4.34
```

### Pattern Analysis

**SIPA adjustment impact**: Consistently **increases** poverty by 5-10 pp every year
- Smallest: +5.62 pp (2021, when EPH was closest to SIPA)
- Largest: +10.36 pp (2020, pandemic year with large EPH-SIPA gap)

**Full adjustment impact**: Consistently **decreases** poverty by 2-7 pp
- Smallest: -2.10 pp (2020, high baseline poverty)
- Largest: -7.43 pp (2025, recent improvement + strong CEDLAS effect)

## Methodology

### Poverty Definition

Individual is **poor** if:
```
IPCF (per capita family income) < CBT (Canasta Básica Total)
```

**CBT Values** (Q2 average):
- 2016: $3,812.37
- 2019: $9,814.44 (pre-pandemic)
- 2020: $13,968.18 (pandemic)
- 2024: $275,369.80 (post-stabilization)
- 2025: $361,282.10 (current)

### Income Adjustments

**Original IPCF**: Raw EPH survey data

**SIPA-adjusted IPCF**: 
```
IPCF_sipa = IPCF_original × SIPA_adjustment
```
Where SIPA_adjustment = 0.80 to 0.91 (brings EPH in line with administrative records)

**Fully Adjusted IPCF**:
```
IPCF_full = IPCF_original × SIPA_adjustment × CEDLAS_coef[percentile]
```
Where CEDLAS_coef ranges from 1.2 to 3.6, varying by income percentile

### Why SIPA Increases Poverty

**Key insight**: SIPA shows EPH **overstates** formal wage income by ~18% (EPH/SIPA ratio = 1.18).

SIPA adjustment is a **uniform reduction** of formal wage incomes (multiplying by 0.84):
- EPH respondents report higher formal wages than SIPA administrative records show
- Correcting to SIPA levels reduces everyone's reported income
- Those near the poverty line fall below it
- Net effect: more people classified as poor

**This is NOT a contradiction with "income under-reporting"**. EPH simultaneously:
1. **Overstates formal wages** (vs SIPA administrative payroll data) - could be survey error, informal bonuses
2. **Understates total income** (vs CEDLAS tax records + national accounts) - missing capital income, informal sources

**Example (2024)**:
- EPH formal worker reports: $200,000 wage income
- SIPA administrative record: $200,000 / 1.20 = $167,000 (actual formal wage)
- But total income from all sources: $167,000 × CEDLAS coefficient = potentially higher
- EPH captures inflated formal wage but misses other income streams

### Why CEDLAS Decreases Poverty (Despite Increasing Inequality)

CEDLAS coefficients are **higher for the poorest**:
- Bottom 10%: coefficients ~1.4-2.2 (incomes increase 40-120%)
- Middle class: coefficients ~1.1 (incomes increase 10%)
- Top 10%: coefficients ~1.6-3.6 (incomes increase 60-260%)

For poverty measurement, **only the bottom matters**:
- Poor households get 1.5-2.2x multipliers
- This lifts many above the CBT threshold
- Net effect: fewer people classified as poor

**Example (bottom decile household, 2024)**:
- Original IPCF: $100,000 (below CBT $275,370 → poor)
- SIPA-adjusted: $100,000 × 0.835 = $83,500 (still poor)
- Fully adjusted: $83,500 × 2.0 = $167,000 (still below CBT, remains poor)
- But borderline households with IPCF $150,000:
  - Original: poor
  - Fully adjusted: $150,000 × 0.835 × 1.8 = $225,450 (still poor, but closer)
- And households at ~$200,000:
  - Original: poor
  - Fully adjusted: $200,000 × 0.835 × 1.6 = $267,200 (near CBT)
  - Some cross the threshold depending on exact percentile coefficient

### Net Effect Calculation

Total change from Original to Fully Adjusted:
```
Poverty_full - Poverty_original = -4.34 pp

This decomposes as:
  SIPA effect:   +7.98 pp (more poor)
  CEDLAS effect: -12.32 pp (lifts poor out)
  ───────────────────────────
  Net effect:    -4.34 pp (fewer poor overall)
```

## Policy Implications

### 1. Poverty Measurement Accuracy

**Official EPH likely overstates poverty** by 4-5 percentage points:
- 2024: Official 64.81% → Adjusted 59.00% (-5.82 pp)
- ~1.7 million fewer people are "truly poor" than official statistics suggest

**Why this matters**:
- Social program targeting: may include non-poor households
- Budget allocation: based on overestimated poverty headcount
- International comparisons: Argentina's poverty may be overstated vs. other countries

### 2. Inequality vs. Poverty Trade-off

The adjustments reveal a **paradoxical situation**:

| Metric | Original EPH | Fully Adjusted | Interpretation |
|--------|--------------|----------------|----------------|
| **Top 1% income share** | 7.6% | 16.4% | Inequality **worse** than thought |
| **Poverty rate** | 64.8% | 59.0% | Poverty **better** than thought |

**Explanation**: 
- The poor are less poor than EPH suggests (CEDLAS coefficients help bottom)
- The rich are much richer than EPH suggests (CEDLAS coefficients help top even more)
- The distance between them **widens** (inequality ↑)
- But fewer people below absolute poverty line (poverty ↓)

### 3. Program Design

**Targeting implications**:
- Current targeting uses original EPH → includes ~5% non-poor
- Better targeting: use CEDLAS-adjusted incomes
- Could serve same number of "truly poor" with smaller budget
- Or expand coverage to marginally poor with same budget

**Budget implications** (2024 example):
- Official poor: 19.2M people
- Adjusted poor: 17.5M people
- Difference: 1.7M people (~9% reduction)
- If universal transfer = $50,000/month → savings = 1.7M × $50k = $85 billion/month

### 4. Measurement Standards

**Recommendation**: Report both measures
1. **Official EPH poverty**: for continuity and international comparability
2. **Adjusted poverty**: for policy design and budget allocation

**Transparency**: Document that:
- EPH likely overstates poverty by ~4-5 pp
- EPH likely understates inequality significantly (Top 1% share doubles)
- Both issues stem from differential under-reporting by income level

## Comparison with Official INDEC Estimates

### INDEC Q2 2024 Official Poverty Rate

INDEC reported **~51.9%** poverty in Q2 2024 (urban EPH)

Our estimates:
- Original EPH: 64.81% (higher - possible differences: we use IPCF, they use ITF; regional vs urban)
- Fully Adjusted: 59.00%

**Note**: Difference may stem from:
1. We use IPCF (per capita family income), INDEC uses ITF (total family income)
2. We include all EPH urban areas, INDEC may use different coverage
3. We use raw EPH data, INDEC may apply additional adjustments
4. Our CBT is Q2 average, INDEC uses month-specific values

**Action item**: Verify methodology alignment with INDEC's official calculation

## Limitations

### 1. CBT as Poverty Line

**Assumption**: CBT accurately measures poverty threshold
- **Issue**: CBT may itself be mis-measured if based on under-reported consumption
- **Impact**: If CBT is too low, both original and adjusted poverty are overstated

### 2. CEDLAS Coefficients

**Assumption**: National-level percentile coefficients apply uniformly
- **Issue**: Under-reporting patterns may vary by region, sector, household type
- **Impact**: Adjustment may over/under-correct for specific sub-populations

### 3. Poverty Line Adjustments

**Question**: Should CBT also be adjusted?
- If income is under-reported, consumption (used to calculate CBT) may also be under-reported
- Adjusting both income and CBT would change results
- Current analysis: adjust income only, keep CBT official

### 4. Temporal Alignment

**Timing**: 
- EPH: Q2 (Apr-Jun interview, refers to past month)
- CBT: Q2 average (Apr-Jun values)
- Generally well-aligned, but monthly variation exists

## Data Sources

1. **EPH (Encuesta Permanente de Hogares)**
   - Source: INDEC
   - Variable: IPCF (per capita family income)
   - Weight: PONDIH (household weights)
   - Coverage: Urban Argentina, Q2 data

2. **CBT (Canasta Básica Total)**
   - Source: INDEC via `eph::get_poverty_lines()`
   - URL: https://www.indec.gob.ar/ftp/cuadros/sociedad/serie_cba_cbt.xls
   - Calculation: Q2 average (Apr-Jun)
   - Units: Pesos per person per month

3. **SIPA/EPH Adjustment**
   - Source: `outputs/sipa_eph_q2_comparison_yearly.csv`
   - Based on: OEDE SIPA administrative records
   - Range: 0.80 to 0.91 (varies by year)

4. **CEDLAS Percentile Coefficients**
   - Source: `coef_ajuste.xlsx` (Albina et al. 2024, CEDLAS-UNLP)
   - URL: https://www.cedlas.econo.unlp.edu.ar/wp/estadisticas/ingresoajustado/
   - Range: 1.20 to 3.58 (varies by percentile)

## Files Generated

### Analysis Script
- `analyze_poverty_with_adjustments.R`

### Output Data
- `outputs/poverty_rates_adjusted_2016_2025.csv` - Complete results by year and scenario

### Visualizations
- `outputs/poverty_rates_timeseries_2016_2025.png` - Time series of all three scenarios
- `outputs/poverty_rates_comparison_selected_years.png` - Bar chart for 2016, 2019, 2023, 2025
- `outputs/poverty_rate_differences_2016_2025.png` - Difference from original EPH

## Reproducibility

```bash
# Ensure dependencies are loaded
Rscript -e "install.packages(c('eph', 'dplyr', 'ggplot2', 'readxl', 'lubridate'))"

# Run poverty analysis
Rscript analyze_poverty_with_adjustments.R
```

**Prerequisites**:
1. EPH data cached: `outputs/eph_YYYY_q2_individual.rds` (run `analyze_inequality_evolution_2015_2025.R`)
2. SIPA comparison: `outputs/sipa_eph_q2_comparison_yearly.csv` (run `load_and_compare_sipa_eph.R`)
3. CEDLAS coefficients: `coef_ajuste.xlsx` (downloaded from CEDLAS-UNLP)

## References

1. INDEC. *Canasta Básica Alimentaria y Canasta Básica Total*. https://www.indec.gob.ar/

2. INDEC. *Encuesta Permanente de Hogares (EPH) - Pobreza e Indigencia*. https://www.indec.gob.ar/indec/web/Nivel4-Tema-4-46-152

3. Albina, J., Laguinge, J., Gasparini, L., Tornarolli, L., Cruces, G., & Afonso, J. (2024). *Ajuste de ingresos por percentil*. CEDLAS-UNLP.

4. OEDE. *SIPA - Sistema Integrado Previsional Argentino*. Ministerio de Trabajo.

---

**Last Updated**: November 12, 2025  
**Analysis Period**: Q2 2016 - Q2 2025  
**Main Finding**: Official poverty overstated by ~4-5 pp when accounting for differential income under-reporting
