# Income Inequality Analysis: Argentina 2015-2025

## Top 1% vs Bottom 50% Evolution (EPH Q2 Data)

### Summary

This analysis examines the evolution of income inequality in Argentina from 2015 to 2025, focusing on how much more the top 1% earns compared to the bottom 50% of the population.

### Key Findings

#### 1. Inequality Ratio (Top 1% mean / Bottom 50% mean)

| Year | Ratio | Top 1% Mean Income | Bottom 50% Mean Income |
|------|-------|-------------------|------------------------|
| 2015 | 13.6x | $24,208 | $1,783 |
| 2016 | 14.8x | $39,887 | $2,699 |
| 2017 | 15.8x | $50,695 | $3,215 |
| 2018 | 15.5x | $65,204 | $4,202 |
| 2019 | 15.3x | $86,767 | $5,659 |
| 2020 | **18.1x** | $117,216 | $6,477 |
| 2021 | 16.7x | $184,443 | $11,015 |
| 2022 | 14.7x | $271,582 | $18,522 |
| 2023 | 14.0x | $535,349 | $38,186 |
| 2024 | 17.7x | $2,173,906 | $122,567 |
| 2025 | 14.5x | $3,392,850 | $233,698 |

**Key Observations:**
- The ratio fluctuates between 13.6x and 18.1x over the period
- **Peak inequality**: 2020 (18.1x) - during COVID-19 pandemic
- **Lowest inequality**: 2015 (13.6x) and 2023 (14.0x)
- **2024-2025**: Increase from 14.0x to 17.7x (2024), then decrease to 14.5x (2025)

#### 2. Income Share Distribution

**Top 1% Share of Total Income:**
- 2015: 6.06%
- 2020: 7.28% (peak)
- 2023: 6.16%
- 2024: 7.60% (recent peak)
- 2025: 6.34%

**Bottom 50% Share of Total Income:**
- 2015: 22.22% (highest)
- 2020: 20.02% (lowest)
- 2025: 21.76%

**Key Observations:**
- The bottom 50% consistently holds **~21-22%** of total income
- The top 1% consistently holds **~6-7.6%** of total income
- This means the top 1% holds about **1/3 as much income as the bottom 50%**, despite being 50x smaller in population

#### 3. Trends Over Time

**Periods of Increasing Inequality:**
- 2015-2017: Ratio increased from 13.6x to 15.8x
- 2019-2020: Sharp increase from 15.3x to 18.1x (COVID-19 impact)
- 2023-2024: Increase from 14.0x to 17.7x

**Periods of Decreasing Inequality:**
- 2020-2023: Gradual decrease from 18.1x to 14.0x
- 2024-2025: Decrease from 17.7x to 14.5x

### Methodology

**Data Source:** INDEC - Encuesta Permanente de Hogares (EPH) Continuous
- Period: Q2 (second quarter) of each year 2015-2025
- Income Variable: IPCF (Ingreso Per Cápita Familiar - Per Capita Family Income)
- Weight Variable: PONDIH (family income weight with non-response adjustment)

**Group Definitions:**
- **Bottom 50%**: The bottom half of the population by income (sorted by IPCF)
- **Top 1%**: The top 1% of the population by income

**Calculation Method:**
1. Sort population by IPCF (per capita family income)
2. Calculate cumulative population weights using PONDIH
3. Assign individuals to groups based on cumulative population targets
4. Calculate weighted mean income for each group
5. Compute ratio: Top 1% mean / Bottom 50% mean

### Visualizations

Three plots have been generated:

1. **inequality_ratio_evolution_2015_2025.png**: Shows the ratio of Top 1% to Bottom 50% mean income over time
2. **income_shares_evolution_2015_2025.png**: Displays the percentage of total income held by each group
3. **mean_incomes_evolution_2015_2025.png**: Shows absolute mean income values (in current pesos, not inflation-adjusted)

### Important Notes

- All income values are in **current pesos** (not adjusted for inflation)
- The high nominal values in recent years reflect Argentina's high inflation
- The ratio is more meaningful than absolute values for comparing inequality over time
- 2020 shows unusual spike likely due to COVID-19 pandemic effects on income distribution
- PONDIH weights include adjustments for non-response by geographic area (aglomerado) and sample stratum

### Files Generated

- `outputs/inequality_evolution_2015_2025_q2.csv`: Complete dataset with all metrics
- `outputs/inequality_ratio_evolution_2015_2025.png`: Main visualization
- `outputs/income_shares_evolution_2015_2025.png`: Income share trends
- `outputs/mean_incomes_evolution_2015_2025.png`: Absolute income trends

### Conclusion

Income inequality in Argentina, as measured by the Top 1% to Bottom 50% ratio, has remained relatively stable in the range of **13.6x to 18.1x** over the 2015-2025 period. While there have been fluctuations (notably the 2020 peak during COVID-19 and the 2024 spike), the overall pattern suggests persistent structural inequality where the wealthiest 1% consistently earn 14-15 times more than the average person in the bottom half of the income distribution.

The bottom 50% of the population consistently holds only about 21% of total income, while representing 50% of the population - a clear indicator of significant income concentration at the top of the distribution.
