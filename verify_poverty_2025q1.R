#!/usr/bin/env Rscript
# Verify 2025 Q1 poverty rate using official EPH methodology
library(eph)
library(dplyr)

message("=== VERIFY 2025 Q1 POVERTY RATE ===\n")

# Load EPH data
base <- readRDS("data/eph_2025q1_individual.rds")
message("Loaded ", nrow(base), " individual records for 2025 Q1")

# Get poverty basket  
basket <- get_poverty_lines(regional = TRUE)
message("Loaded poverty basket with ", nrow(basket), " regional records")

# Calculate poverty using official methodology
result <- calculate_poverty(base, basket, print_summary = TRUE)

message("\n=== OFFICIAL POVERTY CALCULATION (2025 Q1) ===")
message("Poverty rate: ", round(result$poverty_rate, 2), "%")
message("Indigence rate: ", round(result$indigence_rate, 2), "%")
