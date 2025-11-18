# Poverty Analysis Methodology Note

## Discrepancy Between Our Analysis and Official INDEC Rates

### Key Finding
- **Our calculation** (2025 Q1): 41.87% poverty using IPCF
- **INDEC official** (2025 Q1): 31.4% poverty using adult equivalent scales

### Why the Difference?

#### 1. **Income Measure**
- **Our approach**: Uses IPCF (Ingreso Per Cápita Familiar) = Total family income / Number of family members
- **INDEC official**: Uses ITF (Ingreso Total Familiar) / Adult Equivalent Units

#### 2. **Adult Equivalent Scales**
INDEC doesn't divide by simple headcount. Instead, they use:
- Adults: weight = 1.0
- Children 0-5: weight ≈ 0.5
- Children 6-14: weight ≈ 0.75
- Adolescents 15-17: weight ≈ 0.9

This means a family of 4 (2 adults + 2 young children) counts as ~3.0 equivalent units, not 4.

#### 3. **Why This Matters**
- Families with many children appear **less poor** under adult equivalent method
- Per capita method (our approach) is **more conservative** (shows higher poverty)
- Difference: ~10 percentage points (41.87% vs 31.4%)

### Implications for Our Adjusted Analysis

Our income adjustments (SIPA + CEDLAS) are applied to IPCF, which:
1. ✅ **Correctly** captures income distribution changes
2. ✅ **Correctly** shows relative poverty reduction from adjustments
3. ⚠️ **Overstates** absolute poverty levels vs. official methodology

### Correct Interpretation

**Relative changes are valid:**
- Original EPH (IPCF): 41.87%
- Fully Adjusted (IPCF): 33.44%
- **Reduction**: -8.43 pp ✓

This reduction (-8.43 pp) is likely comparable to what we'd see with adult equivalents.

**Absolute levels should be rescaled:**
If we want to match INDEC's baseline:
- Scale factor: 31.4% / 41.87% = 0.75
- Adjusted poverty: 33.44% × 0.75 = **~25%**

### Recommendation

For publication, we should:
1. Note that we use per capita income (more conservative)
2. Focus on **relative changes** from adjustments
3. Consider rescaling to INDEC baseline for comparability
4. Or: Re-implement analysis using `calculate_poverty()` function with adjusted ITF

### Verification

```r
# Official INDEC calculation (2025 Q1)
library(eph)
base <- get_microdata(2025, 1, "individual")
basket <- get_poverty_lines(regional = TRUE)
calculate_poverty(base, basket)
# Result: 31.4% poverty ✓
```

---
**Created**: 2025-11-13
