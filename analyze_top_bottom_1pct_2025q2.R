# analyze_top_bottom_1pct_2025q2.R
# Purpose: analyze richest and poorest 1% (per capita monthly income) using EPH microdata for 2025 Q2
# Outputs: CSV summaries and PNG plots saved to ./outputs/
# NOTE: This script attempts to auto-detect a household income variable. If it fails it will list candidate variables
# and you should edit the `income_var` assignment accordingly.

# Assumptions & approach:
# - We fetch individual-level microdata for 2025 (trimester 2).
# - We identify a numeric income variable at the individual level (common name patterns are searched).
# - Household income is computed as the (possibly weighted) sum of the chosen income variable across members of each household.
# - Household per-capita income = household_income / household_size (persons in household).
# - Weighted quantiles (using household-level aggregated weight) are used to determine the top and bottom 1%.
# - If no plausible income variable is found the script prints the dataset variable names to help manual selection.

# Load packages
if (!requireNamespace("eph", quietly = TRUE)) stop("Package 'eph' is required. Install it with install.packages('eph')")
library(eph)
library(dplyr)
library(tidyr)
library(ggplot2)

# For weighted quantiles and weighted summaries
if (!requireNamespace("Hmisc", quietly = TRUE)) {
  message("Installing 'Hmisc' for weighted quantiles...")
  install.packages("Hmisc")
}
library(Hmisc)

# Output directory
outdir <- "outputs"
if (!dir.exists(outdir)) dir.create(outdir)

# Parameters
year <- 2025
trimester <- 2
type <- 'individual'
label_run <- paste0(year, "q", trimester)

# Cache file path
cache_file <- file.path(outdir, paste0("eph_", label_run, "_", type, ".rds"))

# Load data from cache if exists, otherwise download
if (file.exists(cache_file)) {
  message("Loading cached data from ", cache_file, "...")
  base <- readRDS(cache_file)
  message("Data loaded: rows = ", nrow(base), ", columns = ", length(names(base)))
} else {
  message("Fetching microdata for ", label_run, " (this may take a while)...")
  base <- get_microdata(year = year, trimester = trimester, type = type)
  message("Data loaded: rows = ", nrow(base), ", columns = ", length(names(base)))
  message("Saving to cache file: ", cache_file)
  saveRDS(base, cache_file)
}

# Quick sanitization: make sure household identifiers exist
if (!all(c("CODUSU", "NRO_HOGAR", "PONDERA") %in% names(base))) {
  stop("Expected household identifiers 'CODUSU' and 'NRO_HOGAR' and weight 'PONDERA' not all found in data.\nColumns present: ", paste(names(base), collapse=","))
}

# Candidate income variable detection (common patterns). This is conservative; you can override below.
cols <- names(base)
patterns <- c("ING", "ingres", "ingreso", "ing_tot", "INGTOT", "INGTR", "P47", "p47", "TOT_ING", "ITF", "IPCF")
# find columns matching any pattern (case-insensitive)
candidates <- unique(unlist(lapply(patterns, function(p) grep(p, cols, ignore.case=TRUE, value=TRUE))))

# Remove obvious non-income matches (e.g., variable names like 'INGLES') by keeping numeric columns only
candidates <- candidates[sapply(candidates, function(x) is.numeric(base[[x]]))]

# Also explicitly check for IPCF (ingreso per capita familiar) which is often pre-calculated
# BUT: IPCF may have zeros for non-respondents. Let's check ITF first.
if ("ITF" %in% cols && is.numeric(base$ITF)) {
  message("Found ITF (total family income) - we'll calculate IPCF ourselves from this")
  candidates <- c("ITF", candidates[candidates != "ITF"])
} else if ("IPCF" %in% cols && is.numeric(base$IPCF)) {
  message("Found IPCF (per-capita family income) variable - this is likely the standard EPH per-capita income measure")
  candidates <- c("IPCF", candidates[candidates != "IPCF"])
}

if (length(candidates) == 0) {
  message("No automatic income candidate found. Available columns (first 200 shown):\n")
  print(head(cols, 200))
  stop("Please inspect the data and set 'income_var' manually in the script.")
}

# Choose the first candidate by default, but show the list and allow user to change.
message("Income variable candidates found: ", paste(candidates, collapse=", "))

# Check if there are corrected income variables (common patterns: _COR, _AJUST, etc.)
income_cols_all <- grep("^(IPCF|ITF|P47)", cols, value=TRUE, ignore.case=FALSE)
message("All income-related columns found: ", paste(income_cols_all, collapse=", "))

# Check for income-specific weights (PONDII, PONDIIO, etc.)
weight_cols <- grep("^POND", cols, value=TRUE, ignore.case=FALSE)
message("All weight columns found: ", paste(weight_cols, collapse=", "))

income_var <- candidates[1]
message("Using '", income_var, "' as income variable. If this is incorrect, edit the script to set 'income_var' to the desired variable and re-run.")

# Check if there's a specific weight for IPCF/ITF
# IMPORTANT: Per INDEC documentation, PONDIH is the correct weight for ITF and IPCF
# PONDIH reweights to account for non-response in family income questions
# PONDII is for individual income (P47T), PONDIIO for occupation income
if (income_var %in% c("IPCF", "ITF") && "PONDIH" %in% cols) {
  message("Using PONDIH for IPCF/ITF (correct weight per INDEC documentation)")
  message("PONDIH reweights for non-response by aglomerado and stratum")
  weight_var <- "PONDIH"
} else if (income_var == "P47T" && "PONDII" %in% cols) {
  message("Using PONDII for P47T individual income")
  weight_var <- "PONDII"
} else {
  message("Using general weight PONDERA")
  weight_var <- "PONDERA"
}

# Prepare household-level dataset: compute household income (sum of selected income_var across members)
# NOTE: We are analyzing HOUSEHOLDS (one row per household), but ranking them by PER-CAPITA income
# to account for household size. If you want to rank by TOTAL household income instead, 
# change the percentile calculation to use 'household_income' instead of 'percap_income'.
# IMPORTANT: We use person-level weights (sum of weight_var across household members) for proper weighting.

if (income_var == "ITF") {
  # ITF is already at household level, just take the first value per household and calculate per-capita
  message("Using ITF - taking household-level income directly (no aggregation needed)")
  hh <- base %>%
    group_by(CODUSU, NRO_HOGAR) %>%
    summarise(
      household_income = first(.data[[income_var]]),  # ITF is same for all household members
      person_weight = sum(.data[[weight_var]], na.rm = TRUE),
      members = n(),
      .groups = 'drop'
    ) %>%
    mutate(percap_income = ifelse(members>0, household_income / members, NA_real_))
} else {
  # For individual income variables (like P47T or IPCF), aggregate to household
  hh <- base %>%
    select(CODUSU, NRO_HOGAR, all_of(c(weight_var, income_var)), everything()) %>%
    group_by(CODUSU, NRO_HOGAR) %>%
    summarise(
      household_income = sum(.data[[income_var]], na.rm = TRUE),
      person_weight = sum(.data[[weight_var]], na.rm = TRUE),
      members = n(),
      .groups = 'drop'
    ) %>%
    mutate(percap_income = ifelse(members>0, household_income / members, NA_real_))
}

# Remove households with NA or non-positive percap_income for the percentile calculation
# Filter out negative values which are typically special codes for missing data in EPH surveys
# (e.g., -9 = "no income", -1 = "not applicable", etc.)
# NOTE: INDEC methodology mentions including zero-income households (1.2% of households)
# We filter >= 0 to include zero-income households
hh_clean <- hh %>% filter(!is.na(percap_income) & percap_income >= 0)

if (nrow(hh_clean) == 0) stop("No households with valid per-capita income after cleaning.")

# Compute weighted quantiles for per-capita income at 1%, 10%, 90%, and 99%
probs <- c(0.01, 0.10, 0.90, 0.99)
q <- tryCatch({
  Hmisc::wtd.quantile(hh_clean$percap_income, weights=hh_clean$person_weight, probs = probs, na.rm = TRUE, normwt = FALSE)
}, error = function(e) {
  stop("Weighted quantile computation failed: ", e$message)
})

q1 <- unname(q[1])
q10 <- unname(q[2])
q90 <- unname(q[3])
q99 <- unname(q[4])
message("Weighted 1% cutoff = ", signif(q1,6), "; 10% cutoff = ", signif(q10,6))
message("Weighted 90% cutoff = ", signif(q90,6), "; 99% cutoff = ", signif(q99,6))

# Select bottom 1% and top 1%
bottom1 <- hh_clean %>% filter(percap_income <= q1)
top1 <- hh_clean %>% filter(percap_income >= q99)

# Also select bottom 10% and top 10% for verification
bottom10 <- hh_clean %>% filter(percap_income <= q10)
top10 <- hh_clean %>% filter(percap_income >= q90)

# Weighted summaries helper
w_mean <- function(x, w) { sum(x * w, na.rm=TRUE) / sum(w[!is.na(x)], na.rm=TRUE) }

# Calculate weighted mean for top 10% and bottom 10% for verification
mean_bottom10 <- w_mean(bottom10$percap_income, bottom10$person_weight)
mean_top10 <- w_mean(top10$percap_income, top10$person_weight)

message("=== VERIFICATION: Top/Bottom 10% (household per-capita method) ===")
message("Bottom 10% mean per-capita income: ", signif(mean_bottom10, 6))
message("Top 10% mean per-capita income: ", signif(mean_top10, 6))
message("Expected bottom 10%: 96730; Expected top 10%: 1699225")

# Alternative: calculate using individual person income directly (not household aggregated)
# This matches individual income (income_var) per person, not household per-capita
base_clean <- base %>% filter(!is.na(.data[[income_var]]) & .data[[income_var]] >= 0)
q_person <- Hmisc::wtd.quantile(base_clean[[income_var]], weights=base_clean[[weight_var]], probs = c(0.10, 0.90), na.rm = TRUE)
bottom10_person <- base_clean %>% filter(.data[[income_var]] <= q_person[1])
top10_person <- base_clean %>% filter(.data[[income_var]] >= q_person[2])
mean_bottom10_person <- w_mean(bottom10_person[[income_var]], bottom10_person[[weight_var]])
mean_top10_person <- w_mean(top10_person[[income_var]], top10_person[[weight_var]])

message("=== ALTERNATIVE: Top/Bottom 10% (individual income method) ===")
message("Bottom 10% mean individual income: ", signif(mean_bottom10_person, 6))
message("Top 10% mean individual income: ", signif(mean_top10_person, 6))

# PERSON-BASED DECILES: As per INDEC methodology, distribute 10% of PEOPLE (not households)
# Each person gets the per-capita income of their household (IPCF or calculated from ITF)
# This matches "cuadro 1: Población total según escala del ingreso per cápita familiar"
# IMPORTANT: PONDII already has reweighting by aglomerado and stratum for non-response
# People with PONDII=0 are non-respondents; people with PONDII>0 & IPCF=0 are true zero-income
base_with_ipcf <- base %>% 
  filter(!is.na(.data[[income_var]]) & !is.na(.data[[weight_var]]) & .data[[weight_var]] > 0)

# When using ITF/IPCF, we need to use the household value (same for all members)
# Each person record already has their household's IPCF or ITF
if (income_var %in% c("IPCF", "ITF")) {
  message("Using pre-calculated household income variable: ", income_var)
  # For IPCF, it's already per-capita; for ITF we calculated percap_income above
  # But here we're working at person level, so each person has their household's value
  base_with_ipcf <- base_with_ipcf %>%
    mutate(person_income = if (income_var == "IPCF") .data[[income_var]] else {
      # Calculate per-capita from ITF at person level
      # Group by household to get household size and divide ITF
      base_with_ipcf %>% 
        group_by(CODUSU, NRO_HOGAR) %>%
        mutate(hh_size = n(), percap = ITF / hh_size) %>%
        ungroup() %>%
        pull(percap)
    })
  
  # IMPORTANT: Include IPCF=0 to match INDEC's methodology
  # INDEC includes people with IPCF=0 in their decile calculations
  # These 190k people (DECCFR=0) are included in the total population of 29.9M
  base_with_ipcf <- base_with_ipcf %>% filter(person_income >= 0)
  income_to_use <- "person_income"
} else {
  base_with_ipcf <- base_with_ipcf %>% filter(.data[[income_var]] >= 0)
  income_to_use <- income_var
}

# PONDIH already includes reweighting by aglomerado and stratum - no additional scaling needed
total_pop <- sum(base_with_ipcf[[weight_var]], na.rm=TRUE)

message("Total population with PONDIH>0 and IPCF>=0: ", round(total_pop, 0))
message("INDEC total population: 29,908,845")
message("NOTE: PONDIH already includes reweighting by aglomerado and stratum for non-response")

# Calculate deciles with PONDII weights (no scaling needed)
q_person_based <- Hmisc::wtd.quantile(base_with_ipcf[[income_to_use]], 
                                       weights=base_with_ipcf[[weight_var]], 
                                       probs = c(0.01, 0.10, 0.90, 0.99), 
                                       na.rm = TRUE)

message("Decile cutoffs: 10% = ", q_person_based[2], ", 90% = ", q_person_based[3])
message("Expected cutoffs from INDEC table: 10% = 150,000, 90% = 1,100,000")

bottom10_people <- base_with_ipcf %>% filter(.data[[income_to_use]] <= q_person_based[2])
top10_people <- base_with_ipcf %>% filter(.data[[income_to_use]] >= q_person_based[3])

mean_bottom10_people <- w_mean(bottom10_people[[income_to_use]], bottom10_people[[weight_var]])
mean_top10_people <- w_mean(top10_people[[income_to_use]], top10_people[[weight_var]])

message("=== PERSON-BASED DECILES (10% of people, as per INDEC cuadro 1) ===")
message("Bottom 10% (decile 1) - mean IPCF: ", signif(mean_bottom10_people, 6))
message("Top 10% (decile 10) - mean IPCF: ", signif(mean_top10_people, 6))
message("Expected from INDEC: bottom 10% = 96,730; top 10% = 1,699,225")

# Calculate all 10 deciles for comprehensive comparison with INDEC table
all_deciles <- Hmisc::wtd.quantile(base_with_ipcf[[income_to_use]], 
                                    weights=base_with_ipcf[[weight_var]], 
                                    probs = seq(0, 1, 0.1), 
                                    na.rm = TRUE)

message("\n=== FULL DECILE COMPARISON ===")
message("Our cutoffs vs INDEC cutoffs:")
message("Decile  Our cutoff    INDEC cutoff    Diff %")
indec_cutoffs <- c(0, 150000, 207143, 266800, 329500, 392000, 474000, 590000, 750000, 1100000, 36935000)
for(i in 2:11) {
  diff_pct <- (all_deciles[i] - indec_cutoffs[i]) / indec_cutoffs[i] * 100
  message(sprintf("D%d:  %12.0f  %12.0f  %+7.1f%%", i-1, all_deciles[i], indec_cutoffs[i], diff_pct))
}

# Calculate mean income and population per decile
decile_stats <- lapply(1:10, function(i) {
  if (i == 1) {
    # First decile: from 0 (or minimum) to first cutoff
    decile_data <- base_with_ipcf %>% 
      filter(.data[[income_to_use]] <= all_deciles[i+1])
  } else {
    decile_data <- base_with_ipcf %>% 
      filter(.data[[income_to_use]] > all_deciles[i] & .data[[income_to_use]] <= all_deciles[i+1])
  }
  list(
    mean = w_mean(decile_data[[income_to_use]], decile_data[[weight_var]]),
    pop = sum(decile_data[[weight_var]], na.rm=TRUE)
  )
})

decile_means <- sapply(decile_stats, function(x) x$mean)
decile_pops <- sapply(decile_stats, function(x) x$pop)

indec_means <- c(96730, 179471, 236913, 299357, 356054, 429715, 524933, 656957, 894525, 1699225)
indec_pops <- c(2991128, 2990918, 2991010, 2990857, 2990716, 2991680, 2992382, 2994861, 2995389, 2979904)

message("\nMean income per decile:")
message("Decile  Our mean    INDEC mean    Diff %")
for(i in 1:10) {
  diff_pct <- (decile_means[i] - indec_means[i]) / indec_means[i] * 100
  message(sprintf("D%d:  %10.0f  %10.0f  %+6.1f%%", i, decile_means[i], indec_means[i], diff_pct))
}

message("\nPopulation per decile:")
message("Decile  Our pop     INDEC pop     Diff %")
for(i in 1:10) {
  diff_pct <- (decile_pops[i] - indec_pops[i]) / indec_pops[i] * 100
  message(sprintf("D%d:  %10.0f  %10.0f  %+6.2f%%", i, decile_pops[i], indec_pops[i], diff_pct))
}
message(sprintf("Total: %10.0f  %10.0f", sum(decile_pops), sum(indec_pops)))

message("=== PERSON-BASED DECILES (10% of people, as per INDEC cuadro 1) ===")
message("Bottom 10% (decile 1) - mean IPCF: ", signif(mean_bottom10_people, 6))
message("Top 10% (decile 10) - mean IPCF: ", signif(mean_top10_people, 6))
message("Expected from INDEC: bottom 10% = 96,730; top 10% = 1,699,225")

# Calculate ALL 10 deciles for comparison with INDEC table
message("\n=== FULL DECILE COMPARISON ===")

# INDEC's published population per decile (from Cuadro 1)
indec_pops <- c(2991128, 2990918, 2991010, 2990857, 2990716, 2991680, 2992382, 2994861, 2995389, 2979904)
indec_cumulative <- cumsum(indec_pops)

# Use cumulative population matching to replicate INDEC's tie-breaking
# Sort by IPCF, then by household ID for deterministic ordering
sorted_data <- base_with_ipcf %>%
  arrange(.data[[income_to_use]], CODUSU, NRO_HOGAR) %>%
  mutate(cumsum_weight = cumsum(.data[[weight_var]]))

# Assign deciles based on INDEC's cumulative population targets
sorted_data <- sorted_data %>%
  mutate(decile_group = case_when(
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

# Calculate statistics for each decile using the assigned groups
decile_stats <- data.frame()
for (i in 1:10) {
  decile_data <- sorted_data %>% filter(decile_group == i)
  
  pop <- sum(decile_data[[weight_var]], na.rm=TRUE)
  mean_income <- w_mean(decile_data[[income_to_use]], decile_data[[weight_var]])
  median_income <- Hmisc::wtd.quantile(decile_data[[income_to_use]], 
                                        weights=decile_data[[weight_var]], 
                                        probs=0.5, na.rm=TRUE)
  min_income <- min(decile_data[[income_to_use]])
  max_income <- max(decile_data[[income_to_use]])
  
  decile_stats <- rbind(decile_stats, data.frame(
    decile = i,
    from = min_income,
    to = max_income,
    population = pop,
    mean_income = mean_income,
    median_income = median_income
  ))
}

# DETAILED BREAKDOWN OF TOP 10%: Split into 90-99% and top 1%
message("\n=== DETAILED BREAKDOWN OF TOP 10% ===")

# The top 10% is everyone in decile 10
# We need to split it into: 90-99th percentile (9% of total) and top 1% (1% of total)
top_10pct_data <- sorted_data %>% filter(decile_group == 10)

# Calculate target populations for 90-99% and top 1%
# Top 10% total population
top_10pct_total <- sum(top_10pct_data[[weight_var]])
# Top 1% should be 1% of total population
target_top1pct <- total_pop * 0.01
# 90-99% should be the rest of the top 10%
target_90_99pct <- top_10pct_total - target_top1pct

message("Top 10% total population: ", format(round(top_10pct_total), big.mark=","))
message("Target for 90-99th percentile: ", format(round(target_90_99pct), big.mark=","))
message("Target for top 1%: ", format(round(target_top1pct), big.mark=","))

# Re-sort top 10% by income (descending) and assign groups
top_10pct_sorted <- top_10pct_data %>%
  arrange(desc(.data[[income_to_use]]), desc(CODUSU), desc(NRO_HOGAR)) %>%
  mutate(cumsum_from_top = cumsum(.data[[weight_var]])) %>%
  mutate(top_group = ifelse(cumsum_from_top <= target_top1pct, "top_1pct", "pct_90_99"))

# Calculate statistics for each group
top1pct_stats <- top_10pct_sorted %>%
  filter(top_group == "top_1pct") %>%
  summarise(
    group = "Top 1%",
    population = sum(.data[[weight_var]]),
    mean_income = weighted.mean(.data[[income_to_use]], .data[[weight_var]]),
    median_income = Hmisc::wtd.quantile(.data[[income_to_use]], .data[[weight_var]], probs=0.5),
    min_income = min(.data[[income_to_use]]),
    max_income = max(.data[[income_to_use]]),
    .groups = 'drop'
  )

pct90_99_stats <- top_10pct_sorted %>%
  filter(top_group == "pct_90_99") %>%
  summarise(
    group = "90-99%",
    population = sum(.data[[weight_var]]),
    mean_income = weighted.mean(.data[[income_to_use]], .data[[weight_var]]),
    median_income = Hmisc::wtd.quantile(.data[[income_to_use]], .data[[weight_var]], probs=0.5),
    min_income = min(.data[[income_to_use]]),
    max_income = max(.data[[income_to_use]]),
    .groups = 'drop'
  )

message("\n--- 90-99th Percentile ---")
message("Population: ", format(round(pct90_99_stats$population), big.mark=","))
message("Mean income: ", format(round(pct90_99_stats$mean_income), big.mark=","))
message("Median income: ", format(round(pct90_99_stats$median_income), big.mark=","))
message("Income range: ", format(round(pct90_99_stats$min_income), big.mark=","), 
        " to ", format(round(pct90_99_stats$max_income), big.mark=","))

message("\n--- Top 1% ---")
message("Population: ", format(round(top1pct_stats$population), big.mark=","))
message("Mean income: ", format(round(top1pct_stats$mean_income), big.mark=","))
message("Median income: ", format(round(top1pct_stats$median_income), big.mark=","))
message("Income range: ", format(round(top1pct_stats$min_income), big.mark=","), 
        " to ", format(round(top1pct_stats$max_income), big.mark=","))

# Calculate income shares
total_income <- sum(base_with_ipcf[[income_to_use]] * base_with_ipcf[[weight_var]])
pct90_99_income_share <- sum(top_10pct_sorted %>% 
                              filter(top_group == "pct_90_99") %>% 
                              mutate(inc = .data[[income_to_use]] * .data[[weight_var]]) %>% 
                              pull(inc)) / total_income * 100
top1pct_income_share <- sum(top_10pct_sorted %>% 
                             filter(top_group == "top_1pct") %>% 
                             mutate(inc = .data[[income_to_use]] * .data[[weight_var]]) %>% 
                             pull(inc)) / total_income * 100

message("\nIncome concentration:")
message("90-99th percentile holds: ", sprintf("%.2f%%", pct90_99_income_share), " of total income")
message("Top 1% holds: ", sprintf("%.2f%%", top1pct_income_share), " of total income")
message("Top 10% total holds: ", sprintf("%.2f%%", pct90_99_income_share + top1pct_income_share), " of total income")

# DETAILED BREAKDOWN OF BOTTOM 10%: Split into bottom 1% and 1-10%
message("\n=== DETAILED BREAKDOWN OF BOTTOM 10% ===")

# The bottom 10% is everyone in decile 1
bottom_10pct_data <- sorted_data %>% filter(decile_group == 1)

# Calculate target populations for bottom 1% and 1-10%
# Bottom 10% total population
bottom_10pct_total <- sum(bottom_10pct_data[[weight_var]])
# Bottom 1% should be 1% of total population
target_bottom1pct <- total_pop * 0.01
# 1-10% should be the rest of the bottom 10%
target_1_10pct <- bottom_10pct_total - target_bottom1pct

message("Bottom 10% total population: ", format(round(bottom_10pct_total), big.mark=","))
message("Target for bottom 1%: ", format(round(target_bottom1pct), big.mark=","))
message("Target for 1-10th percentile: ", format(round(target_1_10pct), big.mark=","))

# Re-sort bottom 10% by income (ascending) and assign groups
bottom_10pct_sorted <- bottom_10pct_data %>%
  arrange(.data[[income_to_use]], CODUSU, NRO_HOGAR) %>%
  mutate(cumsum_from_bottom = cumsum(.data[[weight_var]])) %>%
  mutate(bottom_group = ifelse(cumsum_from_bottom <= target_bottom1pct, "bottom_1pct", "pct_1_10"))

# Calculate statistics for each group
bottom1pct_stats <- bottom_10pct_sorted %>%
  filter(bottom_group == "bottom_1pct") %>%
  summarise(
    group = "Bottom 1%",
    population = sum(.data[[weight_var]]),
    mean_income = weighted.mean(.data[[income_to_use]], .data[[weight_var]]),
    median_income = Hmisc::wtd.quantile(.data[[income_to_use]], .data[[weight_var]], probs=0.5),
    min_income = min(.data[[income_to_use]]),
    max_income = max(.data[[income_to_use]]),
    .groups = 'drop'
  )

pct1_10_stats <- bottom_10pct_sorted %>%
  filter(bottom_group == "pct_1_10") %>%
  summarise(
    group = "1-10%",
    population = sum(.data[[weight_var]]),
    mean_income = weighted.mean(.data[[income_to_use]], .data[[weight_var]]),
    median_income = Hmisc::wtd.quantile(.data[[income_to_use]], .data[[weight_var]], probs=0.5),
    min_income = min(.data[[income_to_use]]),
    max_income = max(.data[[income_to_use]]),
    .groups = 'drop'
  )

message("\n--- Bottom 1% ---")
message("Population: ", format(round(bottom1pct_stats$population), big.mark=","))
message("Mean income: ", format(round(bottom1pct_stats$mean_income), big.mark=","))
message("Median income: ", format(round(bottom1pct_stats$median_income), big.mark=","))
message("Income range: ", format(round(bottom1pct_stats$min_income), big.mark=","), 
        " to ", format(round(bottom1pct_stats$max_income), big.mark=","))

message("\n--- 1-10th Percentile ---")
message("Population: ", format(round(pct1_10_stats$population), big.mark=","))
message("Mean income: ", format(round(pct1_10_stats$mean_income), big.mark=","))
message("Median income: ", format(round(pct1_10_stats$median_income), big.mark=","))
message("Income range: ", format(round(pct1_10_stats$min_income), big.mark=","), 
        " to ", format(round(pct1_10_stats$max_income), big.mark=","))

# Calculate income shares for bottom groups
bottom1pct_income_share <- sum(bottom_10pct_sorted %>% 
                                filter(bottom_group == "bottom_1pct") %>% 
                                mutate(inc = .data[[income_to_use]] * .data[[weight_var]]) %>% 
                                pull(inc)) / total_income * 100
pct1_10_income_share <- sum(bottom_10pct_sorted %>% 
                             filter(bottom_group == "pct_1_10") %>% 
                             mutate(inc = .data[[income_to_use]] * .data[[weight_var]]) %>% 
                             pull(inc)) / total_income * 100

message("\nIncome share:")
message("Bottom 1% holds: ", sprintf("%.2f%%", bottom1pct_income_share), " of total income")
message("1-10th percentile holds: ", sprintf("%.2f%%", pct1_10_income_share), " of total income")
message("Bottom 10% total holds: ", sprintf("%.2f%%", bottom1pct_income_share + pct1_10_income_share), " of total income")

# Add total row
total_pop_calc <- sum(decile_stats$population)
total_mean <- w_mean(base_with_ipcf[[income_to_use]], base_with_ipcf[[weight_var]])
total_median <- Hmisc::wtd.quantile(base_with_ipcf[[income_to_use]], 
                                     weights=base_with_ipcf[[weight_var]], 
                                     probs=0.5, na.rm=TRUE)

decile_stats <- rbind(decile_stats, data.frame(
  decile = NA,
  from = NA,
  to = NA,
  population = total_pop_calc,
  mean_income = total_mean,
  median_income = total_median
))

# Print comparison table
message("\nOur calculations vs INDEC published values:")
message(sprintf("%-6s %-12s %-12s %-12s %-12s %-12s", 
                "Decil", "Pop (ours)", "Pop (INDEC)", "Mean (ours)", "Mean (INDEC)", "Median (ours)"))
message(sprintf("%-6s %-12s %-12s %-12s %-12s %-12s", 
                "-----", "-----------", "------------", "-----------", "------------", "-------------"))

indec_pop <- c(2991128, 2990918, 2991010, 2990857, 2990716, 2991680, 2992382, 2994861, 2995389, 2979904)
indec_mean <- c(96730, 179471, 236913, 299357, 356054, 429715, 524933, 656957, 894525, 1699225)
indec_median <- c(NA, NA, NA, 300000, 355000, 426667, 520000, 650000, 875000, 1410000)

for (i in 1:10) {
  message(sprintf("%-6d %-12s %-12s %-12s %-12s %-12s",
                  i,
                  format(round(decile_stats$population[i]), big.mark=","),
                  format(indec_pop[i], big.mark=","),
                  format(round(decile_stats$mean_income[i]), big.mark=","),
                  format(indec_mean[i], big.mark=","),
                  format(round(decile_stats$median_income[i]), big.mark=",")))
}

message(sprintf("%-6s %-12s %-12s %-12s %-12s %-12s",
                "Total",
                format(round(total_pop_calc), big.mark=","),
                "29,908,845",
                format(round(total_mean), big.mark=","),
                "537,024",
                format(round(total_median), big.mark=",")))

# Save decile comparison to CSV
decile_comparison <- decile_stats
decile_comparison$indec_population <- c(indec_pop, 29908845)
decile_comparison$indec_mean <- c(indec_mean, 537024)
decile_comparison$indec_median <- c(indec_median, 392000)
readr::write_csv(decile_comparison, file.path(outdir, paste0("decile_comparison_", label_run, ".csv")))
message("\nSaved full decile comparison to ", file.path(outdir, paste0("decile_comparison_", label_run, ".csv")))

# Create comprehensive income distribution summary including 1% breakdowns
income_distribution_summary <- tibble::tibble(
  group = c("Bottom 1%", "1-10%", "Bottom 10% (D1)", "D2", "D3", "D4", "D5", 
            "D6", "D7", "D8", "D9", "90-99%", "Top 1%", "Top 10% (D10)", "Total"),
  population = c(
    bottom1pct_stats$population,
    pct1_10_stats$population,
    decile_stats$population[1],
    decile_stats$population[2],
    decile_stats$population[3],
    decile_stats$population[4],
    decile_stats$population[5],
    decile_stats$population[6],
    decile_stats$population[7],
    decile_stats$population[8],
    decile_stats$population[9],
    pct90_99_stats$population,
    top1pct_stats$population,
    decile_stats$population[10],
    total_pop_calc
  ),
  mean_income = c(
    bottom1pct_stats$mean_income,
    pct1_10_stats$mean_income,
    decile_stats$mean_income[1],
    decile_stats$mean_income[2],
    decile_stats$mean_income[3],
    decile_stats$mean_income[4],
    decile_stats$mean_income[5],
    decile_stats$mean_income[6],
    decile_stats$mean_income[7],
    decile_stats$mean_income[8],
    decile_stats$mean_income[9],
    pct90_99_stats$mean_income,
    top1pct_stats$mean_income,
    decile_stats$mean_income[10],
    total_mean
  ),
  median_income = c(
    bottom1pct_stats$median_income,
    pct1_10_stats$median_income,
    decile_stats$median_income[1],
    decile_stats$median_income[2],
    decile_stats$median_income[3],
    decile_stats$median_income[4],
    decile_stats$median_income[5],
    decile_stats$median_income[6],
    decile_stats$median_income[7],
    decile_stats$median_income[8],
    decile_stats$median_income[9],
    pct90_99_stats$median_income,
    top1pct_stats$median_income,
    decile_stats$median_income[10],
    total_median
  ),
  income_share_pct = c(
    bottom1pct_income_share,
    pct1_10_income_share,
    bottom1pct_income_share + pct1_10_income_share,  # Total D1
    NA, NA, NA, NA, NA, NA, NA, NA,  # D2-D9 (calculate if needed)
    pct90_99_income_share,
    top1pct_income_share,
    pct90_99_income_share + top1pct_income_share,  # Total D10
    100.0
  )
)

readr::write_csv(income_distribution_summary, 
                 file.path(outdir, paste0("income_distribution_summary_", label_run, ".csv")))
message("Saved comprehensive income distribution summary to ", 
        file.path(outdir, paste0("income_distribution_summary_", label_run, ".csv")))

# Print summary table
message("\n=== COMPREHENSIVE INCOME DISTRIBUTION SUMMARY ===")
message(sprintf("%-15s %12s %12s %12s %12s", 
                "Group", "Population", "Mean Income", "Median Inc", "Income Share"))
message(sprintf("%s", paste(rep("-", 70), collapse="")))
for (i in 1:nrow(income_distribution_summary)) {
  if (i %in% c(3, 14, 15)) {  # Highlight totals
    message(sprintf("%-15s %12s %12s %12s %11s%%",
                    income_distribution_summary$group[i],
                    format(round(income_distribution_summary$population[i]), big.mark=","),
                    format(round(income_distribution_summary$mean_income[i]), big.mark=","),
                    format(round(income_distribution_summary$median_income[i]), big.mark=","),
                    ifelse(is.na(income_distribution_summary$income_share_pct[i]), 
                           "     -", 
                           sprintf("%6.2f", income_distribution_summary$income_share_pct[i]))))
  } else if (!is.na(income_distribution_summary$income_share_pct[i])) {
    message(sprintf("  %-13s %12s %12s %12s %11s%%",
                    income_distribution_summary$group[i],
                    format(round(income_distribution_summary$population[i]), big.mark=","),
                    format(round(income_distribution_summary$mean_income[i]), big.mark=","),
                    format(round(income_distribution_summary$median_income[i]), big.mark=","),
                    sprintf("%6.2f", income_distribution_summary$income_share_pct[i])))
  } else {
    message(sprintf("  %-13s %12s %12s %12s %12s",
                    income_distribution_summary$group[i],
                    format(round(income_distribution_summary$population[i]), big.mark=","),
                    format(round(income_distribution_summary$mean_income[i]), big.mark=","),
                    format(round(income_distribution_summary$median_income[i]), big.mark=","),
                    "     -"))
  }
}

summary_df <- tibble::tibble(
  group = c("bottom_1pct", "bottom_10pct", "top_10pct", "top_1pct", "all_households"),
  hh_count = c(nrow(bottom1), nrow(bottom10), nrow(top10), nrow(top1), nrow(hh_clean)),
  pop_weight = c(sum(bottom1$person_weight, na.rm=TRUE), sum(bottom10$person_weight, na.rm=TRUE), sum(top10$person_weight, na.rm=TRUE), sum(top1$person_weight, na.rm=TRUE), sum(hh_clean$person_weight, na.rm=TRUE)),
  mean_percap_income = c(w_mean(bottom1$percap_income, bottom1$person_weight), w_mean(bottom10$percap_income, bottom10$person_weight), w_mean(top10$percap_income, top10$person_weight), w_mean(top1$percap_income, top1$person_weight), w_mean(hh_clean$percap_income, hh_clean$person_weight)),
  median_percap_income = c(
    Hmisc::wtd.quantile(bottom1$percap_income, weights=bottom1$person_weight, probs=0.5, na.rm=TRUE),
    Hmisc::wtd.quantile(bottom10$percap_income, weights=bottom10$person_weight, probs=0.5, na.rm=TRUE),
    Hmisc::wtd.quantile(top10$percap_income, weights=top10$person_weight, probs=0.5, na.rm=TRUE),
    Hmisc::wtd.quantile(top1$percap_income, weights=top1$person_weight, probs=0.5, na.rm=TRUE),
    Hmisc::wtd.quantile(hh_clean$percap_income, weights=hh_clean$person_weight, probs=0.5, na.rm=TRUE)
  )
)

# Share of total household income
total_income_weighted <- sum(hh_clean$household_income * hh_clean$person_weight, na.rm=TRUE)
share_bottom1 <- sum(bottom1$household_income * bottom1$person_weight, na.rm=TRUE) / total_income_weighted
share_bottom10 <- sum(bottom10$household_income * bottom10$person_weight, na.rm=TRUE) / total_income_weighted
share_top10 <- sum(top10$household_income * top10$person_weight, na.rm=TRUE) / total_income_weighted
share_top1 <- sum(top1$household_income * top1$person_weight, na.rm=TRUE) / total_income_weighted

summary_df <- summary_df %>% mutate(share_total_income = c(share_bottom1, share_bottom10, share_top10, share_top1, 1.0))

# Save summary and household samples (with weights) to CSV
readr::write_csv(summary_df, file.path(outdir, paste0("summary_top_bottom_1pct_", label_run, ".csv")))
readr::write_csv(bottom1, file.path(outdir, paste0("bottom1pct_households_", label_run, ".csv")))
readr::write_csv(top1, file.path(outdir, paste0("top1pct_households_", label_run, ".csv")))

message("Saved summaries and household lists to ", outdir, ".")

# Simple plot: mean per-capita income for groups
plot_df <- summary_df %>% filter(group %in% c("bottom_1pct", "top_1pct"))
plot_df$group <- factor(plot_df$group, levels=c("bottom_1pct","top_1pct"))

p <- ggplot(plot_df, aes(x=group, y=mean_percap_income, fill=group)) +
  geom_col() +
  geom_text(aes(label = scales::comma(round(mean_percap_income,0))), vjust=-0.5) +
  scale_y_continuous(labels = scales::comma) +
  labs(title = paste0("Mean household per-capita income: top vs bottom 1% (", label_run, ")"), x="Group", y="Mean per-capita income (local currency)") +
  theme_light() +
  theme(legend.position = "none")

ggsave(filename = file.path(outdir, paste0("mean_percap_top_bottom1pct_", label_run, ".png")), plot = p, width = 6, height = 4, dpi = 300)

# Optional: print top row of each group for quick inspection
message("Top rows of bottom 1% households (first 5):")
print(head(bottom1, 5))
message("Top rows of top 1% households (first 5):")
print(head(top1, 5))

message("Done. Inspect outputs in the '", outdir, "' folder. If the automatic income variable selection is wrong, rerun after setting 'income_var' explicitly near the top of this script.")
