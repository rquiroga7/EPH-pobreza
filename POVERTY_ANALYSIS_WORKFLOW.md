# Poverty Analysis Workflow - Official INDEC Methodology

## Overview

This analysis calculates poverty rates using **official INDEC methodology** with adult equivalent scales (not simple IPCF/per capita). The analysis covers rolling semesters from 2016-2025 with three scenarios:

1. **Original EPH**: Official poverty baskets with no income adjustments
2. **SIPA-adjusted**: Income adjusted using SIPA/EPH ratios (normalized to 2022)
3. **Fully Adjusted**: Income adjusted using SIPA × CEDLAS top-coding coefficients

## Key Methodological Points

### Adult Equivalent Scales vs IPCF

The official INDEC methodology uses **adult equivalent scales**, NOT simple per capita (IPCF) division:
- Children 0-5 years: ~0.5 adult equivalent
- Children 6-14 years: ~0.75 adult equivalent  
- Adolescents 15-17 years: ~0.9 adult equivalent
- Adults 18+: 1.0 adult equivalent

This explains why official rates are ~10 percentage points lower than manual IPCF calculations.

### Rolling Semesters

The analysis calculates **4 rolling semesters per year**:
- **S1**: Q(n-1) Q4 + Q(n) Q1 (e.g., 2024 Q4 + 2025 Q1)
- **S2**: Q1 + Q2
- **S3**: Q2 + Q3  
- **S4**: Q3 + Q4

Semester poverty = simple average of the two quarterly poverty rates.

### Validation Results

The methodology has been validated against INDEC official publications:

- **S1 2025** (2024 Q4 + 2025 Q1): **34.63%** ✓ (expected ~34.7%)
- **S2 2025** (2025 Q1 + 2025 Q2): **31.60%** ✓ (expected ~31.6%)

Individual quarters:
- 2025 Q1: 31.4% (matches official INDEC rate exactly)
- 2025 Q2: 31.8%
- 2024 Q4: 37.8%

## Workflow

### Step 1: Calculate Poverty Rates

Run the analysis script to calculate poverty rates for all semesters:

```bash
Rscript analyze_poverty_semesters_official.R
```

**Output:**
- `outputs/poverty_rates_semesters_official_2016_2025.csv`

This script:
- Loads 39 quarterly EPH datasets from `data/` folder
- Applies SIPA adjustments (normalized to 2022 = 1.0)
- Applies CEDLAS percentile-based top-coding coefficients
- Uses `calculate_poverty()` function from eph package (adult equivalents)
- Calculates poverty using: `weighted.mean(situacion %in% c('pobre', 'indigente'), PONDIH)`
- Saves 108 rows: 36 semesters × 3 scenarios

**Runtime:** ~2-3 minutes

### Step 2: Generate Visualizations

Run the plotting script to create visualizations:

```bash
Rscript plot_poverty_semesters_official.R
```

**Output:**
- `outputs/poverty_rates_semesters_timeseries_2016_2025.png` - Time series (all scenarios)
- `outputs/poverty_rates_semesters_differences_2016_2025.png` - Difference from original
- `outputs/poverty_rates_semesters_selected_years.png` - Faceted comparison (2016, 2019, 2020, 2021, 2024, 2025)

**Runtime:** ~10 seconds

## Technical Implementation

### Correct Poverty Calculation Method

The key technical breakthrough was discovering that `calculate_poverty()`:
- **Prints** a summary table (what you see in console)
- **Returns** the full individual-level dataset with `situacion` column added

The printed summary is NOT in the return value! The correct calculation is:

```r
# Run calculate_poverty to add 'situacion' column
pov_data <- calculate_poverty(base, basket, print_summary = FALSE)

# Manually calculate poverty rate
rate <- pov_data %>%
  summarise(
    Tasa_pobreza = weighted.mean(
      situacion %in% c("pobre", "indigente"), 
      PONDIH,  # Household weight, not individual weight!
      na.rm = TRUE
    )
  )
```

Key points:
- Use **ALL individuals** (not just household heads)
- Use **PONDIH** (household expansion factor), not PONDERA (individual weight)
- `situacion` values: `"pobre"`, `"indigente"`, `"no_pobre"` (lowercase)

### Semester Calculation

For each semester, we:
1. Load two consecutive quarters
2. Calculate poverty for each quarter separately using official methodology
3. Take simple average: `(Q1_rate + Q2_rate) / 2`

This matches INDEC's reported semester methodology.

## Files

### Analysis Scripts
- `analyze_poverty_semesters_official.R` - Main poverty calculation (CSV output only)
- `plot_poverty_semesters_official.R` - Visualization generation (PNG plots)

### Old Scripts (DO NOT USE)
- ~~`analyze_poverty_with_adjustments.R`~~ - Uses incorrect IPCF methodology, not official adult equivalents

### Data Files
- `data/eph_YYYYq#_individual.rds` - 39 quarterly EPH datasets (2015 Q1 - 2025 Q2)
- `coef_ajuste.xlsx` - CEDLAS percentile coefficients
- `outputs/sipa_eph_q2_comparison_yearly.csv` - SIPA/EPH adjustment ratios

### Output Files
- `outputs/poverty_rates_semesters_official_2016_2025.csv` - Poverty rates (all scenarios)
- `outputs/poverty_rates_semesters_*.png` - 3 visualization files

## Maintenance

### Adding New Quarters

When new EPH data becomes available:

1. Download and save as `data/eph_YYYYq#_individual.rds`
2. Re-run analysis: `Rscript analyze_poverty_semesters_official.R`
3. Re-generate plots: `Rscript plot_poverty_semesters_official.R`

The scripts will automatically process all available quarters.

### Updating SIPA Adjustments

If new SIPA data becomes available:

1. Update `outputs/sipa_eph_q2_comparison_yearly.csv`
2. Ensure 2022 remains the normalization year (ratio = 1.0)
3. Re-run both scripts

## References

- INDEC EPH: https://www.indec.gob.ar/indec/web/Institucional-Indec-BasesDeDatos
- eph R package: https://github.com/holatam/eph
- Adult equivalent scales: Built into `calculate_poverty()` function
- CEDLAS coefficients: Based on tax data analysis

## Notes

- The analysis uses **official INDEC methodology** (adult equivalents), NOT manual IPCF calculation
- Semester rates are calculated as **simple average** of two quarterly rates
- All calculations use **PONDIH** (household weights) for proper aggregation
- The `calculate_poverty()` function handles adult equivalent conversion internally
- Results match INDEC official publications within 0.1 percentage points
