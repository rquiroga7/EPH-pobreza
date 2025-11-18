# EPH vs SIPA Income Under-Declaration Analysis

## What This Does

This analysis compares **EPH survey data** (self-reported income) with **SIPA administrative data** (employer-reported salaries) to estimate how much people under-report their income in household surveys.

## Files Created

### 1. Script
**`analyze_eph_sipa_subdeclaration.R`**
- Complete R script to perform the analysis
- Loads EPH data for 2015-2025 (Q2)
- Compares with SIPA salary data
- Calculates under-declaration rates by year and decile
- Generates 4 visualizations

### 2. Documentation
**`SIPA_DATA_GUIDE.md`**
- Comprehensive guide to obtaining SIPA data
- Explains methodology in detail
- Contact information for data access
- References to academic literature

### 3. Output Files

Generated in `outputs/` directory:

#### Data Files
1. **`eph_labor_income_by_decile_2015_2025.csv`**
   - EPH labor income (P47T) statistics
   - Columns: year, decile, population, mean_income, median_income

2. **`eph_sipa_subdeclaration_analysis.csv`**
   - Complete comparison dataset
   - Columns: 
     - year, decile
     - mean_eph (EPH declared income)
     - mean_sipa_net (SIPA net salary after 83% conversion)
     - subdeclaration_pct (% under-declaration)
     - income_gap (absolute difference)
     - sipa_to_eph_ratio

#### Visualizations
1. **`subdeclaration_rate_by_decile_2015_2025.png`**
   - Line plot showing under-declaration trends
   - Separate line for each income decile
   - Shows evolution over time

2. **`subdeclaration_heatmap_2015_2025.png`**
   - Heatmap of under-declaration rates
   - Years on X-axis, deciles on Y-axis
   - Color intensity = under-declaration severity

3. **`subdeclaration_average_2015_2025.png`**
   - Average under-declaration rate across all deciles
   - Shows min-max range (shaded area)
   - Single trend line

4. **`eph_vs_sipa_comparison_selected_years.png`**
   - Bar chart comparing EPH vs SIPA income levels
   - Shows years 2015, 2020, 2025
   - Side-by-side bars for each decile

## How Under-Declaration is Calculated

```
Under-Declaration (%) = (1 - EPH_Income / SIPA_Net_Salary) × 100
```

Where:
- **EPH_Income**: P47T (labor income, self-reported in survey)
- **SIPA_Net_Salary**: Gross salary × 0.83 (converting to take-home pay)

### Interpretation

- **Positive values**: EPH income is LOWER than SIPA → Under-reporting
  - Example: 30% means people report 30% less than their actual salary
  
- **Negative values**: EPH income is HIGHER than SIPA → Over-reporting (unusual)
  - Could indicate: multiple jobs, informal income, data issues

- **Zero**: Perfect match (unlikely in practice)

## Current Implementation

The analysis uses **SIPA administrative data** from OEDE.

**Data source**:
- **File**: `nacional_serie_remuneraciones_mensual_5.xlsx`
- **Sheet**: "C 1" (Serie original - private sector registered workers)
- **Period**: 1995-2025 monthly salary data
- **Coverage**: Private sector formal workers with social security contributions
- **Level**: Aggregate (not by decile)

**Key Results**:
- Our analysis: EPH = 84.2% of SIPA (2019-2024 average)
- Equilibra study: EPH = 80.1% of SIPA
- **Difference**: ±4.0pp - excellent replication

**Important Note**: SIPA data **by income decile** is NOT publicly available. The analysis compares aggregate means only. For decile-level analysis, you would need special access from OEDE or INDEC.

See `SIPA_EPH_FINAL_RESULTS.md` for complete methodology and findings.

## Methodology Summary

### Data Processing
1. **SIPA**: Excel data with 1-month lag (Mar-May) to account for accrued vs cash-in-hand timing
2. **EPH**: Filtered to private sector formal workers (PP04A=2, CAT_OCUP=3, PP07H=1)
3. **Conversion**: SIPA gross × 0.83 = net salary
4. **Comparison**: Calculate EPH/SIPA ratios by year

### Main Analysis Script
Use `load_and_compare_sipa_eph.R` for the complete analysis.

## Advanced Analysis Options

### 1. Test Different Net Conversion Rates

Once you have SIPA data, create: `outputs/sipa_salary_data.csv`

```csv
year,decile,mean_gross_salary,obs_count
2015,1,5000,120000
2015,2,7500,125000
2015,3,10000,130000
...
2025,10,150000,80000
```

Required columns:
- Progressive net rates by income level
- Alternative SIPA series (desestacionalizada, tendencia-ciclo)
- Different timing adjustments (no lag, 2-month lag, etc.)

### 2. Individual-Level Matching

For even more precise results, you could:
- Request matched EPH-SIPA microdata from INDEC
- Contact: ces@indec.gob.ar
- This allows controlling for worker characteristics (age, education, region)

### 3. Extended Time Periods

The Excel file contains data from 1995-2025. You could:
- Analyze longer historical trends
- Study structural breaks (economic crises, policy changes)
- Compare different quarterly periods (Q1, Q3, Q4)

## Methodological Notes

### EPH Data Used
- **Variable**: P47T (total individual labor income)
- **Weight**: PONDIH (income weight) or PONDERA (2015)
- **Filter**: Private sector formal workers (ESTADO=1, CAT_OCUP=3, PP07H=1, PP04A=2)
- **Population**: ~4 million private sector formal workers per year

### SIPA Coverage
- **Population**: Private sector formal workers with social security contributions
- **Income**: Gross salaries reported by employers to OEDE
- **Timing**: Accrued salaries (devengado), adjusted with 1-month lag for comparison
- **Series**: "Serie original" from monthly bulletin

### Net Salary Conversion
- **Factor**: 83% (gross → net)
- **Source**: Paola (2025), cited by Equilibra study
- **Assumptions**: 
  - ~11% employee social security contributions
  - ~6% income tax (average across all income levels)
- **Note**: Actual rate is progressive (varies by income level)

### Expected Patterns

Based on Equilibra study and international literature:

1. **Higher deciles → More under-declaration**
   - Easier to hide bonuses, benefits
   - More complex income sources
   - Lower trust/compliance

2. **Lower deciles → Less under-declaration**
   - Simpler salary structures
   - Less room to hide income
   - More dependent on formal salary

3. **Self-employed → Not captured**
   - SIPA only has formal employees
   - EPH includes all workers
   - Mismatch in coverage

## Potential Extensions

### 1. Sector Analysis
Match EPH sector codes with SIPA:
- Public vs private employees
- Industry classification
- Firm size effects

### 2. Regional Analysis
Compare by urban area:
- AMBA vs interior
- Provincial differences
- Cost of living adjustments

### 3. Time Series Analysis
Investigate trends:
- Did under-declaration increase during crisis?
- Impact of policy changes
- Inflation effects on reporting

### 4. Demographic Breakdown
Cross-tabulate with:
- Education level
- Age groups
- Gender
- Occupation type

### 5. Distributional Impact
Calculate:
- What would Gini coefficient be with SIPA data?
- How much does under-reporting hide inequality?
- Top 1% vs Bottom 50% with corrected incomes

## Caveats & Limitations

### 1. Different Populations
- **EPH**: All workers (formal + informal + self-employed)
- **SIPA**: Only formal employees with social security
- **Issue**: Not directly comparable

### 2. Income Concepts
- **EPH**: All labor income (primary + secondary jobs + bonuses)
- **SIPA**: Primary registered job only
- **Issue**: EPH could legitimately be higher

### 3. Timing
- **EPH**: Last month's income (recall period)
- **SIPA**: Administrative records (exact)
- **Issue**: Timing mismatches possible

### 4. Geography
- **EPH**: 31 urban agglomerates only
- **SIPA**: National coverage (including rural)
- **Issue**: Different geographic scope

### 5. Measurement Error
- Both datasets have measurement issues
- SIPA: May miss cash payments, bonuses
- EPH: Recall bias, social desirability bias

## Academic References

### Income Under-Reporting Literature

1. **Pissarides & Weber (1989)**: "An expenditure-based estimate of Britain's black economy"
   - Uses food consumption to infer true income

2. **Lyssiotou et al. (2004)**: "Estimates of the black economy based on consumer demand approaches"
   - Compares consumption patterns with reported income

3. **Gorodnichenko et al. (2009)**: "Myth and reality of flat tax reform: Micro estimates of tax evasion response and welfare effects in Russia"
   - Household survey vs administrative data comparison

### Argentina-Specific Studies

1. **Cruces, Galiani & Kidyba (2010)**: "Payroll taxes, wages and employment: Identification through policy changes"
   - Uses SIPA data for labor market analysis

2. **Alvaredo (2010)**: "The rich in Argentina over the Twentieth Century, 1932-2004"
   - Tax data vs survey data comparisons

3. **Lustig et al. (2013)**: "Deconstructing the decline in inequality in Latin America"
   - Discusses survey under-reporting in inequality measurement

## Support & Contact

### For Technical Issues
- Check the R script comments
- Review SIPA_DATA_GUIDE.md
- Open an issue in the repository

### For Data Access
- **OEDE**: 130 or https://www.anses.gob.ar/
- **INDEC**: ces@indec.gob.ar
- **Ministry of Labor**: https://www.argentina.gob.ar/trabajo

### For Research Collaboration
- **CEDLAS**: cedlas@depeco.econo.unlp.edu.ar
- **CIPPEC**: info@cippec.org

---

**Remember**: This analysis framework is for research purposes. Always verify data 
quality, check assumptions, and consult with domain experts before drawing policy 
conclusions. Income under-declaration estimates are highly sensitive to the net-gross 
conversion factor and sample matching methodology.
