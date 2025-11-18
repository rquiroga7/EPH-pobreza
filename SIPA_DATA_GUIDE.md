# Guide to Analyzing EPH vs SIPA Income Under-Declaration

## Overview

This guide explains how to compare EPH (Encuesta Permanente de Hogares - household survey) income data with SIPA (Sistema Integrado Previsional Argentino - administrative payroll records) to estimate income under-declaration rates in Argentina.

## Objective

Estimate how much formal sector workers under-report their income in the EPH survey compared to their actual salaries recorded in SIPA administrative data.

## Methodology

### 1. Data Sources

#### EPH (Household Survey)
- **Source**: INDEC - Encuesta Permanente de Hogares
- **Access**: Public, available via `eph` R package
- **Coverage**: Urban areas, representative sample
- **Income variable**: `P47T` (total labor income, self-reported)
- **Limitation**: Subject to under-reporting bias

#### SIPA (Administrative Records)
- **Source**: ANSES - Sistema Integrado Previsional Argentino
- **Access**: Restricted, requires authorization
- **Coverage**: All formal sector workers with social security contributions
- **Income variable**: Monthly gross salary (from employer contributions)
- **Advantage**: Administrative data, no self-reporting bias

### 2. Net Salary Conversion

SIPA records **gross salaries** (before deductions). To compare with EPH take-home pay:

```
Net Salary = Gross Salary × 0.83
```

This 83% factor accounts for:
- Employee social security contributions (~17%)
- Income tax (for higher earners)
- Other mandatory deductions

**Note**: The 83% factor is an approximation. The actual net-to-gross ratio varies by:
- Income level (higher earners pay more tax)
- Family situation (deductions for dependents)
- Province (some have provincial income taxes)

For more precision, you could use a sliding scale:
- Bottom deciles: ~85-90% (minimal tax)
- Middle deciles: ~80-85%
- Top deciles: ~75-80% (higher tax rates)

### 3. Comparison Approach

For each year and income decile:

1. **EPH**: Calculate mean labor income (`P47T`) using `PONDIH` weights
2. **SIPA**: Get mean gross salary, convert to net (×0.83)
3. **Compare**: Calculate under-declaration rate

```
Under-Declaration Rate (%) = (1 - EPH_Income / SIPA_Net_Salary) × 100
```

### 4. Expected Patterns

Based on international literature, we expect:
- **Higher deciles**: More under-declaration (easier to hide bonuses, extra income)
- **Lower deciles**: Less under-declaration (fewer opportunities, simpler income)
- **Self-employed**: Much higher under-declaration (not captured by SIPA)
- **Formal employees**: Focus of this analysis

## How to Obtain SIPA Data

### Option 1: Official Request to ANSES

Contact ANSES to request aggregate SIPA statistics:

```
Administración Nacional de la Seguridad Social (ANSES)
Av. Córdoba 720, CABA
https://www.anses.gob.ar/
Phone: 130
```

**What to request**:
- Monthly average salaries by decile or percentile
- Broken down by year and quarter (matching EPH timing)
- Number of workers in each category
- Ideally: matched to EPH urban areas

### Option 2: INDEC Research Access

INDEC may provide access to matched EPH-SIPA datasets for research:

```
Centro de Estudios Sociales (CES) - INDEC
Email: ces@indec.gob.ar
Website: https://www.indec.gob.ar/
```

**Requirements**:
- Research proposal
- Institutional affiliation (university, research center)
- Data use agreement
- Non-disclosure agreement

### Option 3: Published SIPA Bulletins

ANSES occasionally publishes statistical bulletins with aggregate data:

1. **Boletín Estadístico de la Seguridad Social**
   - Quarterly publication
   - Includes average salary by sector
   - May have regional breakdowns

2. **Ministry of Labor Reports**
   - Ministerio de Trabajo, Empleo y Seguridad Social
   - "Situación del Trabajo Registrado"
   - Contains formal sector salary data

### Option 4: Academic Papers with SIPA Access

Search for academic papers that have used SIPA data:

- CEDLAS (Centro de Estudios Distributivos, Laborales y Sociales) - UNLP
- CIPPEC (Centro de Implementación de Políticas Públicas)
- World Bank Argentina reports
- Academic researchers with ANSES collaboration

**Contact authors** for:
- Aggregate statistics they can share
- Guidance on data access
- Replication data (if available)

### Option 5: Proxy Using Tax Data

Alternative approach using AFIP (tax authority) data:

- **Categorías de Monotributo**: Published salary ranges
- **Ganancias (Income Tax)**: Aggregate statistics by bracket
- **Contribuciones patronales**: Employer contribution data

Available at: https://www.afip.gob.ar/

## Data Format Required

The script expects SIPA data in CSV format:

```csv
year,decile,mean_gross_salary,obs_count
2015,1,5000,120000
2015,2,7500,125000
2015,3,10000,130000
...
2025,10,150000,80000
```

**Columns**:
- `year`: Calendar year (2015-2025)
- `decile`: Income decile (1 = poorest, 10 = richest)
- `mean_gross_salary`: Average monthly gross salary in pesos
- `obs_count`: Number of workers in this category

Save to: `outputs/sipa_salary_data.csv`

## Alternative: Manual Entry

If you have aggregate statistics from reports, you can manually create the CSV:

```r
# Example: Create SIPA data from published reports
sipa_data <- tibble::tribble(
  ~year, ~decile, ~mean_gross_salary, ~obs_count,
  2020,  1,       25000,              150000,
  2020,  2,       35000,              155000,
  # ... add all deciles and years
)

readr::write_csv(sipa_data, "outputs/sipa_salary_data.csv")
```

## Running the Analysis

Once you have SIPA data:

```bash
Rscript analyze_eph_sipa_subdeclaration.R
```

This will:
1. Load EPH data (2015-2025 Q2)
2. Load your SIPA data
3. Convert SIPA gross to net (83% factor)
4. Calculate under-declaration rates by decile and year
5. Generate 4 visualizations
6. Save results to CSV files

## Output Files

The script generates:

1. **eph_labor_income_by_decile_2015_2025.csv**
   - EPH income statistics by year and decile

2. **eph_sipa_subdeclaration_analysis.csv**
   - Full comparison with under-declaration rates

3. **subdeclaration_rate_by_decile_2015_2025.png**
   - Line plot showing trends by decile

4. **subdeclaration_heatmap_2015_2025.png**
   - Heatmap of under-declaration rates

5. **subdeclaration_average_2015_2025.png**
   - Average under-declaration over time

6. **eph_vs_sipa_comparison_selected_years.png**
   - Bar chart comparing income levels

## Interpretation Caveats

When interpreting results, consider:

### 1. Scope Differences
- **EPH**: All workers (formal + informal)
- **SIPA**: Only formal workers with social security
- **Mismatch**: Comparing different populations

### 2. Income Concepts
- **EPH P47T**: Total labor income (may include informal side jobs)
- **SIPA**: Primary formal job salary only
- **Multiple jobs**: EPH may be higher if worker has multiple formal jobs

### 3. Timing Issues
- **EPH**: Income from last month (self-reported)
- **SIPA**: Registered contributions (administrative)
- **Lag**: Administrative data may lag actual payments

### 4. Geographic Coverage
- **EPH**: Only urban areas (31 agglomerates)
- **SIPA**: National coverage
- **Rural**: SIPA includes rural formal workers, EPH doesn't

### 5. Top Coding
- **EPH**: Some very high incomes may be top-coded
- **SIPA**: Full salary information
- **Bias**: May underestimate under-declaration at top

## Recommended Analysis Extensions

### 1. Sector-Specific Analysis
Match EPH sector codes with SIPA sector data:
- Public vs private
- Industry classifications
- Firm size

### 2. Regional Analysis
Compare EPH urban areas with SIPA regional data:
- AMBA vs interior
- Provincial differences

### 3. Education Level
Cross-tabulate with education:
- University vs secondary
- Professional vs manual workers

### 4. Formal vs Informal
Separate analysis for:
- Formal workers (with aguinaldo, social security)
- Informal workers (not in SIPA)

### 5. Longitudinal Analysis
Track same individuals if panel data available:
- Individual under-declaration patterns
- Changes over time

## References

### Academic Literature

1. **Engel Curve Approach**
   - Pissarides & Weber (1989): Using consumption to infer true income
   - Lyssiotou et al. (2004): Food expenditure and income under-reporting

2. **Argentina-Specific Studies**
   - Cruces, Galiani & Kidyba (2010): "Payroll Taxes, Wages and Employment"
   - Alvaredo (2010): "The Rich in Argentina over the Twentieth Century"
   - Lustig et al. (2013): "Deconstructing the Decline in Inequality in Latin America"

3. **Administrative vs Survey Comparisons**
   - Abowd & Stinson (2013): "Estimating Measurement Error in SIPP"
   - Bricker et al. (2015): "Measuring Income and Wealth at the Top Using Administrative and Survey Data"

### Data Sources

- **INDEC EPH**: https://www.indec.gob.ar/indec/web/Institucional-Indec-BasesDeDatos
- **ANSES**: https://www.anses.gob.ar/
- **Ministry of Labor**: https://www.argentina.gob.ar/trabajo
- **AFIP**: https://www.afip.gob.ar/

### R Packages

```r
# EPH data access
install.packages("eph")

# Analysis tools
install.packages(c("dplyr", "tidyr", "ggplot2", "Hmisc"))
```

## Contact

For questions about this analysis:

1. **EPH methodology**: INDEC - ces@indec.gob.ar
2. **SIPA data access**: ANSES - 130 or via website
3. **Research collaboration**: CEDLAS - cedlas@depeco.econo.unlp.edu.ar

---

**Note**: This is a research analysis framework. Always verify data quality and 
methodology before drawing policy conclusions. Under-declaration estimates are 
sensitive to assumptions about the net-to-gross conversion factor and sample 
matching between EPH and SIPA.
