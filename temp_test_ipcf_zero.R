library(dplyr)
library(Hmisc)

data <- readRDS('outputs/eph_2025q2_individual.rds')

cat('=== RECALCULATE DECILES INCLUDING IPCF=0 ===\n\n')

# Include ALL people with PONDIH > 0 (including IPCF = 0)
valid_data <- data %>% 
  filter(!is.na(IPCF), !is.na(PONDIH), PONDIH > 0)

cat('Total population included:', format(sum(valid_data$PONDIH), big.mark=','), '\n')
cat('INDEC total:', '29,908,845\n')
cat('Records with IPCF = 0:', sum(valid_data$IPCF == 0), '\n')
cat('Population with IPCF = 0:', format(sum(valid_data$PONDIH[valid_data$IPCF == 0]), big.mark=','), '\n\n')

# Calculate deciles INCLUDING the IPCF=0 people
decile_breaks <- wtd.quantile(
  valid_data$IPCF, 
  weights = valid_data$PONDIH,
  probs = seq(0, 1, 0.1)
)

cat('=== DECILE CUTOFFS (including IPCF=0) ===\n')
print(decile_breaks)

# Calculate population and mean for each decile
cat('\n=== DECILE STATISTICS (including IPCF=0) ===\n')
indec_means <- c(96730, 179471, 236913, 299357, 356054, 429715, 524933, 656957, 894525, 1699225)
indec_pops <- c(2991128, 2990918, 2991010, 2990857, 2990716, 2991680, 2992382, 2994861, 2995389, 2979904)

for (i in 1:10) {
  if (i == 1) {
    decile_data <- valid_data %>% filter(IPCF <= decile_breaks[i+1])
  } else {
    decile_data <- valid_data %>% filter(IPCF > decile_breaks[i], IPCF <= decile_breaks[i+1])
  }
  
  pop <- sum(decile_data$PONDIH, na.rm=TRUE)
  mean_ipcf <- weighted.mean(decile_data$IPCF, decile_data$PONDIH, na.rm=TRUE)
  
  cat(sprintf('D%d: Pop=%12s (INDEC: %12s, diff: %+.1f%%), Mean=%10s (INDEC: %10s, diff: %+.1f%%)\n', 
              i, 
              format(round(pop), big.mark=','),
              format(indec_pops[i], big.mark=','),
              (pop / indec_pops[i] - 1) * 100,
              format(round(mean_ipcf), big.mark=','),
              format(indec_means[i], big.mark=','),
              (mean_ipcf / indec_means[i] - 1) * 100))
}
