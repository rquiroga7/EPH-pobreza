library(eph)
library(dplyr)

base <- readRDS("data/eph_2025q1_individual.rds")
basket <- get_poverty_lines(regional = TRUE)

# Capture output and return value separately
output_lines <- capture.output({
  result <- calculate_poverty(base, basket, print_summary = TRUE)
})

# Print what was captured
cat("=== CAPTURED OUTPUT ===\n")
cat(output_lines, sep = "\n")

cat("\n=== RETURN VALUE ===\n")
cat("Class:", class(result), "\n")
cat("Dimensions:", dim(result), "\n")
cat("Columns:", paste(names(result), collapse = ", "), "\n")

# Check if it has the summary columns
if ("situacion" %in% names(result)) {
  cat("\nThis is the full dataset with 'situacion' column added\n")
  # Need to calculate summary ourselves
} else {
  cat("\nColumns NOT found\n")
}

# Try to find the summary in attributes or environment
cat("\nAttributes:", names(attributes(result)), "\n")
