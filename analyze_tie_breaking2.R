library(dplyr)

data <- readRDS('outputs/eph_2025q2_individual.rds')

# Filter valid data (PONDIH > 0, IPCF >= 0)
valid_data <- data %>% 
  filter(!is.na(IPCF), !is.na(PONDIH), PONDIH > 0)

cat('=== STRATEGY: CUMULATIVE POPULATION MATCHING ===\n\n')

# INDEC's exact population per decile
indec_pops <- c(2991128, 2990918, 2991010, 2990857, 2990716, 2991680, 2992382, 2994861, 2995389, 2979904)
indec_means <- c(96730, 179471, 236913, 299357, 356054, 429715, 524933, 656957, 894525, 1699225)

# Calculate cumulative targets
indec_cumulative <- cumsum(indec_pops)
cat('INDEC cumulative populations:\n')
for (i in 1:10) {
  cat(sprintf('After D%d: %s\n', i, format(indec_cumulative[i], big.mark=',')))
}

# Sort by IPCF and calculate cumulative weight
sorted_data <- valid_data %>% 
  arrange(IPCF, CODUSU, NRO_HOGAR) %>%  # Sort by IPCF, then by household ID for consistency
  mutate(cumsum_weight = cumsum(PONDIH))

# Assign deciles based on INDEC's cumulative targets
sorted_data <- sorted_data %>%
  mutate(our_decile = case_when(
    cumsum_weight <= indec_cumulative[1] ~ 1,
    cumsum_weight <= indec_cumulative[2] ~ 2,
    cumsum_weight <= indec_cumulative[3] ~ 3,
    cumsum_weight <= indec_cumulative[4] ~ 4,
    cumsum_weight <= indec_cumulative[5] ~ 5,
    cumsum_weight <= indec_cumulative[6] ~ 6,
    cumsum_weight <= indec_cumulative[7] ~ 7,
    cumsum_weight <= indec_cumulative[8] ~ 8,
    cumsum_weight <= indec_cumulative[9] ~ 9,
    TRUE ~ 10
  ))

# Check population and mean per decile
cat('\n=== RESULTS WITH CUMULATIVE MATCHING ===\n')
decile_stats <- sorted_data %>%
  group_by(our_decile) %>%
  summarise(
    population = sum(PONDIH),
    mean_ipcf = weighted.mean(IPCF, PONDIH),
    median_ipcf = Hmisc::wtd.quantile(IPCF, PONDIH, probs=0.5),
    .groups = 'drop'
  )

cat(sprintf('%-6s %12s %12s %8s | %10s %10s %8s\n',
            'Decile', 'Pop (ours)', 'Pop (INDEC)', 'Diff %', 
            'Mean (ours)', 'Mean (INDEC)', 'Diff %'))
cat(sprintf('%s\n', paste(rep('-', 85), collapse='')))

for (i in 1:10) {
  our_pop <- decile_stats$population[i]
  our_mean <- decile_stats$mean_ipcf[i]
  pop_diff_pct <- (our_pop / indec_pops[i] - 1) * 100
  mean_diff_pct <- (our_mean / indec_means[i] - 1) * 100
  
  cat(sprintf('D%-5d %12s %12s %+7.2f%% | %10s %10s %+7.2f%%\n',
              i,
              format(round(our_pop), big.mark=','),
              format(indec_pops[i], big.mark=','),
              pop_diff_pct,
              format(round(our_mean), big.mark=','),
              format(indec_means[i], big.mark=','),
              mean_diff_pct))
}

cat('\nTotal population:', format(sum(decile_stats$population), big.mark=','), '\n')
cat('INDEC total:     ', format(sum(indec_pops), big.mark=','), '\n')
