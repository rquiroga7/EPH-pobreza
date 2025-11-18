# Income Distribution by Population Terciles: Argentina 2015-2025

## Analysis: How Total Income is Distributed Across Population Segments

This analysis divides the population into four segments and shows what percentage of total income each segment holds:
- **Bottom 33%**: The poorest third of the population
- **Middle 33%**: The middle third of the population  
- **Top 33% (excl. top 1%)**: The upper third, excluding the very top
- **Top 1%**: The richest 1% of the population

## Key Findings Summary

### Income Share Distribution (2015-2025)

| Year | Bottom 33% | Middle 33% | Top 33%* | Top 1% |
|------|-----------|-----------|----------|--------|
| 2015 | 11.24% | 26.34% | 56.36% | 6.06% |
| 2016 | 10.64% | 25.93% | 57.02% | 6.41% |
| 2017 | 10.65% | 25.63% | 56.98% | 6.74% |
| 2018 | 10.91% | 25.82% | 56.48% | 6.79% |
| 2019 | 10.39% | 25.34% | 57.79% | 6.48% |
| 2020 | **9.85%** | **24.76%** | **58.11%** | **7.28%** |
| 2021 | 10.59% | 25.12% | 57.19% | 7.11% |
| 2022 | 11.35% | 25.90% | 56.22% | 6.53% |
| 2023 | 11.10% | 25.65% | 57.08% | 6.16% |
| 2024 | 10.75% | 24.81% | 56.84% | **7.60%** |
| 2025 | 11.10% | 25.26% | 57.30% | 6.34% |

*Top 33% excludes the top 1% (shown separately)

### What This Means

#### Bottom 33% (Poorest Third)
- Represents **33% of the population** (~9.9M people in 2025)
- Holds only **~11%** of total income
- This means the poorest third gets about **1/3 of what they would get** in a perfectly equal distribution
- **2025**: Mean income = $180,678 pesos per capita

#### Middle 33% 
- Represents **34% of the population** (~10.2M people in 2025)
- Holds **~25%** of total income
- Gets about **3/4 of what they would get** in a perfectly equal distribution
- **2025**: Mean income = $399,043 pesos per capita

#### Top 33% (excluding top 1%)
- Represents **32% of the population** (~9.6M people in 2025)
- Holds **~57%** of total income
- Gets about **1.8x what they would get** in a perfectly equal distribution
- **2025**: Mean income = $961,575 pesos per capita

#### Top 1%
- Represents **1% of the population** (~300k people in 2025)
- Holds **~6-7.6%** of total income
- Gets about **6-7x what they would get** in a perfectly equal distribution
- **2025**: Mean income = $3,392,850 pesos per capita

### Critical Insights

1. **Extreme Concentration at the Top**
   - The top 33% (including top 1%) holds **63-65%** of total income
   - The bottom 66% shares only **35-37%** of total income
   - In 2025: Top third holds 5.7x more than bottom third

2. **The Top 1% Phenomenon**
   - Just **1% of people** (300k) hold as much income as **11%** of total
   - This is nearly **the same as the entire bottom 33%** (9.9M people)!
   - In absolute terms: 300k people hold almost as much as 9.9M people

3. **2020 COVID-19 Impact**
   - **Sharpest inequality spike**: Bottom 33% dropped to 9.85% (lowest point)
   - Top 1% peaked at 7.28%
   - Middle class also suffered: dropped to 24.76%

4. **2024 Recent Spike**
   - Top 1% share jumped to **7.60%** (highest on record)
   - Bottom 33% dropped to 10.75%
   - Similar pattern to 2020 COVID crisis

5. **Stability in the Middle**
   - Middle 33% consistently holds **~25-26%** of income
   - Most stable segment throughout the period
   - Bears the characteristic of a "compressed middle class"

### Population vs Income Share Comparison (2025)

| Segment | Population Share | Income Share | Ratio |
|---------|------------------|--------------|-------|
| Bottom 33% | 33% | 11.1% | 0.34x |
| Middle 33% | 34% | 25.3% | 0.74x |
| Top 33%* | 32% | 57.3% | 1.79x |
| Top 1% | 1% | 6.3% | 6.34x |

*Excluding top 1%

A ratio of 1.0 would indicate perfect proportionality (share of income = share of population).

### Trends Over Time

- **Bottom 33%**: Fluctuates between 9.85% (2020) and 11.35% (2022)
- **Middle 33%**: Relatively stable around 25%, slight decline from ~26% (2015) to ~25% (2025)
- **Top 33%**: Consistently holds 56-58% of total income
- **Top 1%**: Ranges from 6.06% (2015) to 7.60% (2024), averaging ~6.7%

### Visualizations

Two charts have been created:

1. **income_distribution_stacked_bars_2015_2025.png**
   - Shows total income in billions of pesos for each segment by year
   - Illustrates absolute income growth (affected by inflation)

2. **income_distribution_100pct_stacked_2015_2025.png**  
   - Shows percentage distribution (100% stacked)
   - Better for comparing relative shares across years
   - Each bar adds up to 100%

### Data Source

- **Source**: INDEC - Encuesta Permanente de Hogares (EPH) Continuous
- **Period**: Q2 (April-June) of years 2015-2025
- **Income Variable**: IPCF (Ingreso Per Cápita Familiar - Per Capita Family Income)
- **Weight**: PONDIH (family income weight with non-response adjustment)
- **Methodology**: Cumulative population-based assignment to ensure exact population targets

### Files Generated

- `outputs/income_distribution_terciles_2015_2025.csv` - Complete dataset
- `outputs/income_distribution_stacked_bars_2015_2025.png` - Absolute values chart
- `outputs/income_distribution_100pct_stacked_2015_2025.png` - Percentage chart
