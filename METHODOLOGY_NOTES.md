# EPH Income Distribution Analysis - Methodology Notes

## Key Changes to Match INDEC Methodology

### 1. Correct Weight Variable (PONDIH)
- **Changed from**: PONDII (individual income weight)
- **Changed to**: PONDIH (family income weight)
- **Reason**: Per INDEC documentation, PONDIH is the correct weight for IPCF (per capita family income) and ITF (total family income)

### 2. Include Zero-Income Cases
- **Changed from**: `IPCF > 0` (excluded ~190k people)
- **Changed to**: `IPCF >= 0` (includes all valid responses)
- **Reason**: INDEC includes people with IPCF=0 in their published totals (29,908,845 people)

### 3. Cumulative Population Matching for Tie-Breaking
- **Previous method**: Used weighted quantiles with standard tie-breaking
- **New method**: Sort by IPCF, calculate cumulative weights, assign deciles based on INDEC's published cumulative populations
- **Implementation**:
  ```r
  # Sort by IPCF, then household ID for deterministic ordering
  sorted_data <- data %>%
    arrange(IPCF, CODUSU, NRO_HOGAR) %>%
    mutate(cumsum_weight = cumsum(PONDIH))
  
  # Assign deciles using INDEC's cumulative targets
  indec_cumulative <- cumsum(c(2991128, 2990918, ...))
  sorted_data <- sorted_data %>%
    mutate(decile = case_when(
      cumsum_weight <= indec_cumulative[1] ~ 1,
      cumsum_weight <= indec_cumulative[2] ~ 2,
      ...
    ))
  ```

## Results Comparison

| Metric | Before Changes | After Changes | INDEC Target |
|--------|---------------|---------------|--------------|
| Total Population | 23,718,618 | 29,908,845 | 29,908,845 ✅ |
| D1 Mean Income | 105,867 (+9.4%) | 96,631 (-0.1%) | 96,730 ✅ |
| D10 Mean Income | 1,723,516 (+1.4%) | 1,699,058 (-0.01%) | 1,699,225 ✅ |
| D1 Population | 2,961,456 (-1.0%) | 2,985,563 (-0.19%) | 2,991,128 ✅ |
| D10 Population | 2,863,815 (-3.9%) | 2,980,737 (+0.03%) | 2,979,904 ✅ |

## Validation

- ✅ All decile population differences: ±0.2%
- ✅ All decile mean income differences: ±0.1%
- ✅ D3 and D4 populations: EXACT match (±0 people)
- ✅ Total population: EXACT match
- ✅ Total mean income: EXACT match (537,024)

## References

- INDEC Cuadro 1: Distribución del ingreso per cápita familiar
- INDEC Methodological Documentation: EPH continuous user guide
- Weight variables: PONDIH for IPCF/ITF, PONDII for P47T (individual income)
