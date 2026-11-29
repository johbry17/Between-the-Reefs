# R/00d_investigate.R  — investigate coordinate gaps and facility count discrepancy

library(readr)
library(dplyr)
library(stringr)

cwa  <- read_csv("data/raw/echo_cwa_vi.csv",  show_col_types = FALSE)
rcra <- read_csv("data/raw/echo_rcra_vi.csv", show_col_types = FALSE)
caa  <- read_csv("data/raw/echo_caa_vi.csv",  show_col_types = FALSE)
master <- read_csv("data/processed/facility_master.csv", show_col_types = FALSE)
prog_recs <- read_csv("data/processed/program_records.csv", show_col_types = FALSE)

# CWA coordinate check
cat("=== CWA coordinate availability ===\n")
cat("Has FacLong:", "FacLong" %in% names(cwa), "\n")
cat("FacLat non-NA:", sum(!is.na(cwa$FacLat)), "/", nrow(cwa), "\n")
# Check if another long column exists
long_cols <- names(cwa)[str_detect(str_to_lower(names(cwa)), "lon|long")]
cat("Longitude-like columns:", paste(long_cols, collapse = ", "), "\n")

# CAA and RCRA coordinate check
cat("\n=== CAA coordinate coverage ===\n")
cat("FacLat non-NA:", sum(!is.na(caa$FacLat)), "/", nrow(caa), "\n")
cat("FacLong non-NA:", sum(!is.na(caa$FacLong)), "/", nrow(caa), "\n")

cat("\n=== RCRA coordinate coverage ===\n")
cat("FacLat non-NA:", sum(!is.na(rcra$FacLat)), "/", nrow(rcra), "\n")
cat("FacLong non-NA:", sum(!is.na(rcra$FacLong)), "/", nrow(rcra), "\n")

# Coord source breakdown in master
cat("\n=== Master table coordinate source ===\n")
print(table(master$coord_source, useNA = "ifany"))
cat("Total with coords:", sum(!is.na(master$lat)), "\n")
cat("Total without coords:", sum(is.na(master$lat)), "\n")

# SDWA-only facilities
sdwa_only <- prog_recs |>
  group_by(frs_id) |>
  summarise(programs = paste(sort(unique(program)), collapse = ", "), .groups = "drop") |>
  filter(programs == "SDWA")
cat("\nSDWA-only FRS IDs:", nrow(sdwa_only), "\n")

# Active non-SDWA unique facilities (what the preliminary 658 may have counted)
active_non_sdwa_frs <- prog_recs |>
  filter(active == TRUE, program != "SDWA") |>
  pull(frs_id) |>
  unique()
cat("Active non-SDWA unique facilities:", length(active_non_sdwa_frs), "\n")

# Active facilities per program (unique FRS)
cat("\nActive unique FRS IDs per program:\n")
prog_recs |>
  filter(active == TRUE) |>
  group_by(program) |>
  summarise(unique_frs = n_distinct(frs_id), .groups = "drop") |>
  print()

# RCRA active breakdown by universe
rcra2 <- read_csv("data/processed/rcra_clean.csv", show_col_types = FALSE)
cat("\nActive RCRA by universe:\n")
print(table(rcra2$rcra_universe[rcra2$active == TRUE], useNA = "ifany"))

# CWA breakdown: NPDES vs general permit vs other
cwa2 <- read_csv("data/processed/cwa_clean.csv", show_col_types = FALSE)
cat("\nActive CWA by permit type:\n")
print(table(cwa2$permit_type[cwa2$active == TRUE], useNA = "ifany"))

cat("\nCWA NPDES individual permits only:", sum(cwa2$permit_type == "NPDES Individual Permit" & cwa2$active, na.rm = TRUE), "\n")

# FRS ID coverage for CWA
cat("\nCWA RegistryID (FRS ID) availability:\n")
cat("Has RegistryID:", sum(!is.na(cwa$RegistryID) & cwa$RegistryID != ""), "/", nrow(cwa), "\n")
