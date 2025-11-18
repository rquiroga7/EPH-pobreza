library(dplyr)
library(Hmisc)

data <- readRDS('outputs/eph_2025q2_individual.rds')

# Filter valid data (PONDIH > 0, IPCF >= 0)
valid_data <- data %>% 
  filter(!is.na(IPCF), !is.na(PONDIH), PONDIH > 0)

cat('=== ANALYZING TIE-BREAKING STRATEGY ===\n\n')

# Calculate decile cutoffs
decile_breaks <- wtd.quantile(
  valid_data$IPCF, 
  weights = valid_data$PONDIH,
  probs = seq(0, 1, 0.1)
)

cat('Decile cutoffs:\n')
print(decile_breaks)

# INDEC's expected population per decile
indec_pops <- c(2991128, 2990918, 2991010, 2990857, 2990716, 2991680, 2992382, 2994861, 2995389, 2979904)
total_pop <- sum(valid_data$PONDIH)

cat('\n=== EXPECTED POPULATION PER DECILE ===\n')
cat('Total population:', format(total_pop, big.mark=','), '\n')
cat('Target per decile (10%):', format(total_pop / 10, big.mark=','), '\n')
cat('INDEC average per decile:', format(mean(indec_pops), big.mark=','), '\n\n')

# Check how many people are exactly AT each cutoff
cat('=== PEOPLE EXACTLY AT EACH CUTOFF ===\n')
for (i in 2:11) {
  cutoff <- decile_breaks[i]
  count_at_cutoff <- sum(valid_data$IPCF == cutoff)
  pop_at_cutoff <- sum(valid_data$PONDIH[valid_data$IPCF == cutoff], na.rm=TRUE)
  
  if (count_at_cutoff > 0) {
    cat(sprintf('D%d cutoff (%s): %d people, pop weight = %s\n', 
                i-1,
                format(cutoff, big.mark=','),
                count_at_cutoff,
                format(round(pop_at_cutoff), big.mark=',')))
  }
}

# Try different tie-breaking strategies
cat('\n=== TESTING ALTERNATIVE TIE-BREAKING STRATEGIES ===\n\n')

# Strategy 1: Assign people to achieve exact 10% per decile
cat('Strategy 1: Force exact 10% population per decile\n')
target_pop_per_decile <- total_pop / 10

# Sort by IPCF
sorted_data <- valid_data %>% arrange(IPCF)
sorted_data$cumsum_weight <- cumsum(sorted_data$PONDIH)

# Assign deciles based on cumulative population
sorted_data$our_decile <- findInterval(sorted_data$cumsum_weight, 
                                        seq(0, total_pop, length.out=11)[-c(1,11)]) + 1
sorted_data$our_decile[sorted_data$our_decile > 10] <- 10

# Check population per decile
decile_pops_strategy1 <- sorted_data %>%
  group_by(our_decile) %>%
  summarise(
    population = sum(PONDIH),
    mean_ipcf = weighted.mean(IPCF, PONDIH),
    .groups = 'drop'
  )

for (i in 1:10) {
  our_pop <- decile_pops_strategy1$population[i]
  indec_pop <- indec_pops[i]
  diff_pct <- (our_pop / indec_pop - 1) * 100
  
  cat(sprintf('D%d: %12s (INDEC: %12s, diff: %+6.2f%%)\n',
              i,
              format(round(our_pop), big.mark=','),
              format(indec_pops[i], big.mark=','),
              diff_pct))
}
