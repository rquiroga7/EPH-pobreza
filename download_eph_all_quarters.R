#!/usr/bin/env Rscript
# =============================================================================
# Download EPH Data for All Quarters (2015-2025)
# =============================================================================
library(eph)
library(dplyr)

datadir <- "data"
if (!dir.exists(datadir)) {
  dir.create(datadir, recursive = TRUE)
}

years <- 2015:2025
quarters <- 1:4

message("=== DOWNLOADING EPH DATA FOR ALL QUARTERS (2015-2025) ===\n")

for (year in years) {
  for (quarter in quarters) {
    
    cache_file <- file.path(datadir, paste0("eph_", year, "q", quarter, "_individual.rds"))
    
    # Skip if already exists
    if (file.exists(cache_file)) {
      message("SKIP: Data already exists for ", year, " Q", quarter)
      next
    }
    
    message("\n--- Downloading ", year, " Q", quarter, " ---")
    
    tryCatch({
      # Download EPH data
      base <- get_microdata(year = year, trimester = quarter, type = "individual")
      
      if (is.null(base) || nrow(base) == 0) {
        message("WARNING: No data returned for ", year, " Q", quarter)
        next
      }
      
      message("Downloaded ", nrow(base), " records for ", year, " Q", quarter)
      
      # Save to cache
      saveRDS(base, cache_file)
      message("Saved to: ", cache_file)
      
      # Small delay to be nice to INDEC servers
      Sys.sleep(2)
      
    }, error = function(e) {
      message("ERROR downloading ", year, " Q", quarter, ": ", e$message)
    })
  }
}

message("\n=== DOWNLOAD COMPLETE ===")
message("Check data/ directory for cached EPH data files")
