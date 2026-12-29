# archive/scripts/extract_usvi_bulk.R
#
# PURPOSE
#   Extract USVI-relevant records from national EPA bulk-download archives and
#   save compact extracts to data/raw/bulk_extracts/.
#
#   This script is ARCHIVAL: it requires the original national ZIP archives in
#   data/raw/echo_bulk/ as inputs. Those archives are temporary source material
#   and are not retained in the repository. The ordinary project pipeline uses
#   the extracted files in data/raw/bulk_extracts/ directly.
#
# INPUTS (all in data/raw/echo_bulk/)
#   case_downloads.zip       - EPA ICIS-FE&C enforcement cases
#   ICIS-AIR_downloads.zip   - ICIS-Air CAA program data
#   SDWA_latest_downloads.zip - SDWIS drinking water program data
#   npdes_downloads.zip      - ICIS-NPDES Clean Water Act program data
#
# OUTPUTS (all written to data/raw/bulk_extracts/)
#   See individual sections below for file names, row counts, and provenance.
#
# USAGE
#   Run from project root:
#     Rscript archive/scripts/extract_usvi_bulk.R
#
#   Requires the ZIP archives listed above to be present.
#   Does NOT require internet access once archives are present.
#
# DEPENDENCIES
#   readr, dplyr, stringr
#   For the SDWA violations file (4 GB): data.table (optional; falls back to readr chunked)
#
# Download date: December 28, 2026
# Archive source: https://echo.epa.gov/tools/data-downloads
# Author: Bryan Johns

library(readr)
library(dplyr)
library(stringr)

# ---- Configuration ----

ECHO_BULK  <- "data/raw/echo_bulk"
OUT_DIR    <- "data/raw/bulk_extracts"
TEMP_DIR   <- file.path(tempdir(), "echo_extract_work")

dir.create(OUT_DIR,  recursive = TRUE, showWarnings = FALSE)
dir.create(TEMP_DIR, recursive = TRUE, showWarnings = FALSE)

ZIPS <- list(
  fec   = file.path(ECHO_BULK, "case_downloads.zip"),
  air   = file.path(ECHO_BULK, "ICIS-AIR_downloads.zip"),
  sdwa  = file.path(ECHO_BULK, "SDWA_latest_downloads.zip"),
  npdes = file.path(ECHO_BULK, "npdes_downloads.zip")
)

# Check all required archives are present
for (nm in names(ZIPS)) {
  if (!file.exists(ZIPS[[nm]])) {
    stop("Required archive not found: ", ZIPS[[nm]],
         "\nThis script requires the original national bulk archives in ", ECHO_BULK)
  }
}

cat("All required archives present.\n\n")

# Helper: extract a single CSV from a ZIP to TEMP_DIR and return its path.
# Re-uses the extracted file if already present (avoid re-extracting in reruns).
extract_to_temp <- function(zip_path, csv_name) {
  dest <- file.path(TEMP_DIR, csv_name)
  if (!file.exists(dest)) {
    cat(sprintf("    Extracting %s ...\n", csv_name))
    unzip(zip_path, files = csv_name, exdir = TEMP_DIR, overwrite = TRUE)
  }
  dest
}

# Helper: read an extracted CSV
read_zip_csv <- function(zip_path, csv_name, col_types = NULL, ...) {
  path <- extract_to_temp(zip_path, csv_name)
  read_csv(path, col_types = col_types, show_col_types = FALSE, ...)
}

# Helper: read an extracted CSV in chunks, applying a filter predicate.
filter_zip_csv_chunked <- function(zip_path, csv_name, filter_fn, chunk_size = 100000) {
  path <- extract_to_temp(zip_path, csv_name)
  result_list <- list()
  callback <- function(chunk, pos) {
    filtered <- filter_fn(chunk)
    if (nrow(filtered) > 0) result_list[[length(result_list) + 1]] <<- filtered
  }
  read_csv_chunked(path, callback = SideEffectChunkCallback$new(callback),
                   chunk_size = chunk_size, show_col_types = FALSE)
  if (length(result_list) == 0) return(tibble())
  bind_rows(result_list)
}

report_extract <- function(label, df, id_col = NULL) {
  cat(sprintf("  %-55s %6d rows", label, nrow(df)))
  if (!is.null(id_col) && id_col %in% names(df)) {
    cat(sprintf("  |  %d unique %s", n_distinct(df[[id_col]]), id_col))
  }
  cat("\n")
  invisible(df)
}

save_extract <- function(df, filename, label = NULL, id_col = NULL) {
  path <- file.path(OUT_DIR, filename)
  write_csv(df, path)
  if (!is.null(label)) report_extract(label, df, id_col)
  invisible(df)
}

# ===========================================================================
# 1. ICIS-FE&C enforcement cases  (case_downloads.zip)
# ===========================================================================
#
# IMPORTANT: STATE_CODE in CASE_ENFORCEMENTS reflects the EPA lead office
# (Region 2 uses "02", not "VI"), NOT the facility's state. The correct
# geographic filter for USVI cases is CASE_FACILITIES.STATE_CODE = "VI".
# We read CASE_FACILITIES first to establish the USVI activity ID universe,
# then filter CASE_ENFORCEMENTS and all other tables against those IDs.

cat("=== ICIS-FE&C Enforcement Cases ===\n")

# Step 1a: CASE_FACILITIES - the definitive source for USVI geographic filter.
# STATE_CODE = "VI" in CASE_FACILITIES reliably identifies USVI facility cases.
cat("Reading CASE_FACILITIES (primary geographic filter)...\n")
case_fac_raw <- read_zip_csv(ZIPS$fec, "CASE_FACILITIES.csv")
usvi_case_fac <- case_fac_raw |> filter(STATE_CODE == "VI")
usvi_activity_ids  <- unique(usvi_case_fac$ACTIVITY_ID)
usvi_case_numbers  <- unique(usvi_case_fac$CASE_NUMBER)
save_extract(usvi_case_fac, "fec_case_facilities_vi.csv",
             "FE&C: CASE_FACILITIES (USVI)", "REGISTRY_ID")

# Collect all USVI registry IDs from case facilities for cross-reference
usvi_fec_registry_ids <- unique(c(
  usvi_case_fac$REGISTRY_ID[!is.na(usvi_case_fac$REGISTRY_ID)]
))

# Step 1b: CASE_ENFORCEMENTS - now filtered by activity IDs from CASE_FACILITIES
# (STATE_CODE in this table is the EPA lead-office state, not the facility state)
cat("Reading CASE_ENFORCEMENTS...\n")
case_enf_raw <- read_zip_csv(ZIPS$fec, "CASE_ENFORCEMENTS.csv")
usvi_enf <- case_enf_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
save_extract(usvi_enf, "fec_case_enforcements_vi.csv",
             "FE&C: CASE_ENFORCEMENTS (USVI)", "ACTIVITY_ID")

# Step 1c: CASE_ENFORCEMENT_CONCLUSIONS - settlements linked to USVI activities
cat("Reading CASE_ENFORCEMENT_CONCLUSIONS...\n")
case_conc_raw <- read_zip_csv(ZIPS$fec, "CASE_ENFORCEMENT_CONCLUSIONS.csv")
usvi_conclusions <- case_conc_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids)
save_extract(usvi_conclusions, "fec_case_conclusions_vi.csv",
             "FE&C: CASE_ENFORCEMENT_CONCLUSIONS (USVI)", "ENF_CONCLUSION_ID")

usvi_enf_conclusion_ids <- unique(usvi_conclusions$ENF_CONCLUSION_ID)

# Step 1d: CASE_ENFORCEMENT_CONCLUSION_DOLLARS - penalty dollar amounts
cat("Reading CASE_ENFORCEMENT_CONCLUSION_DOLLARS...\n")
case_dollars_raw <- read_zip_csv(ZIPS$fec, "CASE_ENFORCEMENT_CONCLUSION_DOLLARS.csv")
usvi_dollars <- case_dollars_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids | ENF_CONCLUSION_ID %in% usvi_enf_conclusion_ids)
save_extract(usvi_dollars, "fec_case_conclusion_dollars_vi.csv",
             "FE&C: CASE_CONCLUSION_DOLLARS (USVI)", "ENF_CONCLUSION_ID")

# Step 1e: CASE_ENFORCEMENT_CONCLUSION_FACILITIES
cat("Reading CASE_ENFORCEMENT_CONCLUSION_FACILITIES...\n")
case_conc_fac_raw <- read_zip_csv(ZIPS$fec, "CASE_ENFORCEMENT_CONCLUSION_FACILITIES.csv")
usvi_conc_fac <- case_conc_fac_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids | ENF_CONCLUSION_ID %in% usvi_enf_conclusion_ids)
save_extract(usvi_conc_fac, "fec_case_conclusion_facilities_vi.csv",
             "FE&C: CASE_CONCLUSION_FACILITIES (USVI)", "REGISTRY_ID")

# Step 1f: CASE_VIOLATIONS
cat("Reading CASE_VIOLATIONS...\n")
case_viol_raw <- read_zip_csv(ZIPS$fec, "CASE_VIOLATIONS.csv")
usvi_case_viol <- case_viol_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids)
save_extract(usvi_case_viol, "fec_case_violations_vi.csv",
             "FE&C: CASE_VIOLATIONS (USVI)", "ACTIVITY_ID")

# Step 1g: CASE_PROGRAMS
cat("Reading CASE_PROGRAMS...\n")
case_prog_raw <- read_zip_csv(ZIPS$fec, "CASE_PROGRAMS.csv")
usvi_case_prog <- case_prog_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids)
save_extract(usvi_case_prog, "fec_case_programs_vi.csv",
             "FE&C: CASE_PROGRAMS (USVI)", "ACTIVITY_ID")

# Step 1h: CASE_LAW_SECTIONS - legal citations for USVI cases
cat("Reading CASE_LAW_SECTIONS...\n")
case_law_raw <- read_zip_csv(ZIPS$fec, "CASE_LAW_SECTIONS.csv")
usvi_case_law <- case_law_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids)
save_extract(usvi_case_law, "fec_case_law_sections_vi.csv",
             "FE&C: CASE_LAW_SECTIONS (USVI)", "ACTIVITY_ID")

# Step 1i: CASE_MILESTONES
cat("Reading CASE_MILESTONES...\n")
case_mile_raw <- read_zip_csv(ZIPS$fec, "CASE_MILESTONES.csv")
usvi_milestones <- case_mile_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids)
save_extract(usvi_milestones, "fec_case_milestones_vi.csv",
             "FE&C: CASE_MILESTONES (USVI)", "ACTIVITY_ID")

# Step 1j: CASE_DEFENDANTS
cat("Reading CASE_DEFENDANTS...\n")
case_def_raw <- read_zip_csv(ZIPS$fec, "CASE_DEFENDANTS.csv")
usvi_defendants <- case_def_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids)
save_extract(usvi_defendants, "fec_case_defendants_vi.csv",
             "FE&C: CASE_DEFENDANTS (USVI)", "ACTIVITY_ID")

# Step 1k: CASE_ENFORCEMENT_TYPE (reference - retain USVI records; small)
cat("Reading CASE_ENFORCEMENT_TYPE...\n")
case_type_raw <- read_zip_csv(ZIPS$fec, "CASE_ENFORCEMENT_TYPE.csv")
usvi_enf_types <- case_type_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids)
save_extract(usvi_enf_types, "fec_case_enforcement_type_vi.csv",
             "FE&C: CASE_ENFORCEMENT_TYPE (USVI)", "ACTIVITY_ID")

# Step 1l: EPA_INFORMAL_ENFORCEMENT_ACTIONS - filter by REGISTRY_ID and state
#   This table has PGM_SYS_ACRNM, PGM_SYS_ID, REGISTRY_ID, STATUTE
#   We identify USVI records via REGISTRY_ID matching known USVI facility IDs.
#   Also retain records where PGM_SYS_ID starts with "VI" (state prefix).
cat("Reading EPA_INFORMAL_ENFORCEMENT_ACTIONS...\n")
epa_informal_raw <- read_zip_csv(ZIPS$fec, "EPA_INFORMAL_ENFORCEMENT_ACTIONS.csv")

# Load all USVI FRS registry IDs from existing ECHO data to maximize match rate
existing_caa  <- tryCatch(read_csv("data/raw/echo_caa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_cwa  <- tryCatch(read_csv("data/raw/echo_cwa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_rcra <- tryCatch(read_csv("data/raw/echo_rcra_vi.csv", show_col_types = FALSE), error = function(e) NULL)
existing_sdwa <- tryCatch(read_csv("data/raw/echo_sdwa_vi.csv", show_col_types = FALSE), error = function(e) NULL)

all_usvi_registry_ids <- unique(c(
  if (!is.null(existing_caa))  as.character(existing_caa$RegistryID),
  if (!is.null(existing_cwa))  as.character(existing_cwa$RegistryID),
  if (!is.null(existing_rcra)) as.character(existing_rcra$RegistryID),
  usvi_fec_registry_ids
))
all_usvi_registry_ids <- all_usvi_registry_ids[!is.na(all_usvi_registry_ids) & all_usvi_registry_ids != ""]

usvi_epa_informal <- epa_informal_raw |>
  filter(
    REGISTRY_ID %in% all_usvi_registry_ids |
    str_starts(coalesce(PGM_SYS_ID, ""), "VI")
  )
save_extract(usvi_epa_informal, "fec_epa_informal_actions_vi.csv",
             "FE&C: EPA_INFORMAL_ENFORCEMENT_ACTIONS (USVI)", "REGISTRY_ID")

# Step 1m: ICIS_FEC_EPA_INSPECTIONS - inspections associated with USVI cases
cat("Reading ICIS_FEC_EPA_INSPECTIONS (large)...\n")
usvi_fec_inspections <- filter_zip_csv_chunked(
  ZIPS$fec, "ICIS_FEC_EPA_INSPECTIONS.csv",
  filter_fn = function(chunk) {
    chunk |> filter(REGISTRY_ID %in% all_usvi_registry_ids)
  },
  chunk_size = 50000
)
save_extract(usvi_fec_inspections, "fec_inspections_vi.csv",
             "FE&C: ICIS_FEC_EPA_INSPECTIONS (USVI)", "REGISTRY_ID")

cat("\n")

# ===========================================================================
# 2. ICIS-Air (ICIS-AIR_downloads.zip)
# ===========================================================================

cat("=== ICIS-Air CAA Program ===\n")

# Step 2a: ICIS-AIR_FACILITIES - filter by STATE = "VI"
cat("Reading ICIS-AIR_FACILITIES...\n")
air_fac_raw <- read_zip_csv(ZIPS$air, "ICIS-AIR_FACILITIES.csv")
usvi_air_fac <- air_fac_raw |> filter(STATE == "VI")
usvi_air_pgm_ids <- unique(usvi_air_fac$PGM_SYS_ID)
save_extract(usvi_air_fac, "air_facilities_vi.csv",
             "AIR: ICIS-AIR_FACILITIES (USVI)", "PGM_SYS_ID")

# Step 2b: ICIS-AIR_FCES_PCES - evaluations by PGM_SYS_ID
cat("Reading ICIS-AIR_FCES_PCES (large)...\n")
usvi_air_fces <- filter_zip_csv_chunked(
  ZIPS$air, "ICIS-AIR_FCES_PCES.csv",
  filter_fn = function(chunk) chunk |> filter(PGM_SYS_ID %in% usvi_air_pgm_ids),
  chunk_size = 100000
)
save_extract(usvi_air_fces, "air_fces_pces_vi.csv",
             "AIR: ICIS-AIR_FCES_PCES (USVI)", "PGM_SYS_ID")

# Step 2c: ICIS-AIR_FORMAL_ACTIONS
cat("Reading ICIS-AIR_FORMAL_ACTIONS...\n")
air_formal_raw <- read_zip_csv(ZIPS$air, "ICIS-AIR_FORMAL_ACTIONS.csv")
usvi_air_formal <- air_formal_raw |>
  filter(PGM_SYS_ID %in% usvi_air_pgm_ids)
save_extract(usvi_air_formal, "air_formal_actions_vi.csv",
             "AIR: ICIS-AIR_FORMAL_ACTIONS (USVI)", "PGM_SYS_ID")

# Step 2d: ICIS-AIR_INFORMAL_ACTIONS (large)
cat("Reading ICIS-AIR_INFORMAL_ACTIONS (large)...\n")
usvi_air_informal <- filter_zip_csv_chunked(
  ZIPS$air, "ICIS-AIR_INFORMAL_ACTIONS.csv",
  filter_fn = function(chunk) chunk |> filter(PGM_SYS_ID %in% usvi_air_pgm_ids),
  chunk_size = 100000
)
save_extract(usvi_air_informal, "air_informal_actions_vi.csv",
             "AIR: ICIS-AIR_INFORMAL_ACTIONS (USVI)", "PGM_SYS_ID")

# Step 2e: ICIS-AIR_VIOLATION_HISTORY
cat("Reading ICIS-AIR_VIOLATION_HISTORY...\n")
air_viol_raw <- read_zip_csv(ZIPS$air, "ICIS-AIR_VIOLATION_HISTORY.csv")
usvi_air_viol <- air_viol_raw |>
  filter(PGM_SYS_ID %in% usvi_air_pgm_ids)
save_extract(usvi_air_viol, "air_violation_history_vi.csv",
             "AIR: ICIS-AIR_VIOLATION_HISTORY (USVI)", "PGM_SYS_ID")

# Step 2f: ICIS-AIR_PROGRAMS (facility-to-program linkage)
cat("Reading ICIS-AIR_PROGRAMS (large)...\n")
usvi_air_programs <- filter_zip_csv_chunked(
  ZIPS$air, "ICIS-AIR_PROGRAMS.csv",
  filter_fn = function(chunk) chunk |> filter(PGM_SYS_ID %in% usvi_air_pgm_ids),
  chunk_size = 100000
)
save_extract(usvi_air_programs, "air_programs_vi.csv",
             "AIR: ICIS-AIR_PROGRAMS (USVI)", "PGM_SYS_ID")

cat("\n")

# ===========================================================================
# 3. SDWIS (SDWA_latest_downloads.zip)
# ===========================================================================

cat("=== SDWIS Drinking Water ===\n")

# Step 3a: SDWA_PUB_WATER_SYSTEMS - filter by STATE_CODE = "VI"
cat("Reading SDWA_PUB_WATER_SYSTEMS...\n")
sdwa_pws_raw <- read_zip_csv(ZIPS$sdwa, "SDWA_PUB_WATER_SYSTEMS.csv")
usvi_pws <- sdwa_pws_raw |> filter(STATE_CODE == "VI")
usvi_pwsids <- unique(usvi_pws$PWSID)
cat(sprintf("  USVI water systems: %d  |  active: %d\n",
            nrow(usvi_pws),
            sum(usvi_pws$PWS_ACTIVITY_CODE == "A", na.rm = TRUE)))
save_extract(usvi_pws, "sdwa_pub_water_systems_vi.csv",
             "SDWA: SDWA_PUB_WATER_SYSTEMS (USVI)", "PWSID")

# Step 3b: SDWA_VIOLATIONS_ENFORCEMENT - the largest table (4 GB)
# Use chunked reading; PWSID for USVI starts with "VI"
# This is the most time-consuming step - filter by PWSID %in% usvi_pwsids
cat("Reading SDWA_VIOLATIONS_ENFORCEMENT (4 GB - chunked)...\n")
cat("  This may take several minutes...\n")
usvi_sdwa_violations <- filter_zip_csv_chunked(
  ZIPS$sdwa, "SDWA_VIOLATIONS_ENFORCEMENT.csv",
  filter_fn = function(chunk) {
    chunk |> filter(PWSID %in% usvi_pwsids)
  },
  chunk_size = 100000
)
save_extract(usvi_sdwa_violations, "sdwa_violations_enforcement_vi.csv",
             "SDWA: SDWA_VIOLATIONS_ENFORCEMENT (USVI)", "PWSID")

# Step 3c: SDWA_LCR_SAMPLES - Lead and Copper Rule sampling data (chunked)
cat("Reading SDWA_LCR_SAMPLES (chunked)...\n")
usvi_lcr_samples <- filter_zip_csv_chunked(
  ZIPS$sdwa, "SDWA_LCR_SAMPLES.csv",
  filter_fn = function(chunk) chunk |> filter(PWSID %in% usvi_pwsids),
  chunk_size = 100000
)
save_extract(usvi_lcr_samples, "sdwa_lcr_samples_vi.csv",
             "SDWA: SDWA_LCR_SAMPLES (USVI)", "PWSID")

# Step 3d: SDWA_REF_CODE_VALUES - reference code lookup (keep all; it's small)
cat("Reading SDWA_REF_CODE_VALUES (reference - retain in full)...\n")
sdwa_ref_codes <- read_zip_csv(ZIPS$sdwa, "SDWA_REF_CODE_VALUES.csv")
save_extract(sdwa_ref_codes, "sdwa_ref_code_values.csv",
             "SDWA: SDWA_REF_CODE_VALUES (complete reference)")

# Step 3e: SDWA_FACILITIES (chunked - USVI-only)
cat("Reading SDWA_FACILITIES (large, chunked)...\n")
usvi_sdwa_facilities <- filter_zip_csv_chunked(
  ZIPS$sdwa, "SDWA_FACILITIES.csv",
  filter_fn = function(chunk) chunk |> filter(PWSID %in% usvi_pwsids),
  chunk_size = 100000
)
save_extract(usvi_sdwa_facilities, "sdwa_facilities_vi.csv",
             "SDWA: SDWA_FACILITIES (USVI)", "PWSID")

# Step 3f: SDWA_SITE_VISITS (chunked) - inspection/sanitary survey records
cat("Reading SDWA_SITE_VISITS (large, chunked)...\n")
usvi_sdwa_visits <- filter_zip_csv_chunked(
  ZIPS$sdwa, "SDWA_SITE_VISITS.csv",
  filter_fn = function(chunk) chunk |> filter(PWSID %in% usvi_pwsids),
  chunk_size = 100000
)
save_extract(usvi_sdwa_visits, "sdwa_site_visits_vi.csv",
             "SDWA: SDWA_SITE_VISITS (USVI)", "PWSID")

cat("\n")

# ===========================================================================
# 4. ICIS-NPDES (npdes_downloads.zip)
# ===========================================================================

cat("=== ICIS-NPDES Clean Water Act ===\n")

# Step 4a: ICIS_FACILITIES - filter by STATE_CODE = "VI"
cat("Reading ICIS_FACILITIES (large, chunked)...\n")
usvi_npdes_fac <- filter_zip_csv_chunked(
  ZIPS$npdes, "ICIS_FACILITIES.csv",
  filter_fn = function(chunk) chunk |> filter(STATE_CODE == "VI"),
  chunk_size = 100000
)
usvi_npdes_ids <- unique(usvi_npdes_fac$NPDES_ID)
save_extract(usvi_npdes_fac, "npdes_facilities_vi.csv",
             "NPDES: ICIS_FACILITIES (USVI)", "NPDES_ID")

# Step 4b: ICIS_PERMITS
cat("Reading ICIS_PERMITS (large, chunked)...\n")
usvi_npdes_permits <- filter_zip_csv_chunked(
  ZIPS$npdes, "ICIS_PERMITS.csv",
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
save_extract(usvi_npdes_permits, "npdes_permits_vi.csv",
             "NPDES: ICIS_PERMITS (USVI)", "NPDES_ID")

# Step 4c: NPDES_INFORMAL_ENFORCEMENT_ACTIONS (large - chunked)
cat("Reading NPDES_INFORMAL_ENFORCEMENT_ACTIONS (large, chunked)...\n")
usvi_npdes_informal <- filter_zip_csv_chunked(
  ZIPS$npdes, "NPDES_INFORMAL_ENFORCEMENT_ACTIONS.csv",
  filter_fn = function(chunk) {
    chunk |> filter(
      NPDES_ID %in% usvi_npdes_ids |
      REGISTRY_ID %in% all_usvi_registry_ids
    )
  },
  chunk_size = 100000
)
save_extract(usvi_npdes_informal, "npdes_informal_enforcement_vi.csv",
             "NPDES: NPDES_INFORMAL_ENFORCEMENT_ACTIONS (USVI)", "NPDES_ID")

# Step 4d: NPDES_FORMAL_ENFORCEMENT_ACTIONS
cat("Reading NPDES_FORMAL_ENFORCEMENT_ACTIONS...\n")
npdes_formal_raw <- read_zip_csv(ZIPS$npdes, "NPDES_FORMAL_ENFORCEMENT_ACTIONS.csv")
usvi_npdes_formal <- npdes_formal_raw |>
  filter(NPDES_ID %in% usvi_npdes_ids | REGISTRY_ID %in% all_usvi_registry_ids)
save_extract(usvi_npdes_formal, "npdes_formal_enforcement_vi.csv",
             "NPDES: NPDES_FORMAL_ENFORCEMENT_ACTIONS (USVI)", "NPDES_ID")

# Step 4e: NPDES_CS_VIOLATIONS - compliance schedule violations
cat("Reading NPDES_CS_VIOLATIONS...\n")
npdes_csv_raw <- read_zip_csv(ZIPS$npdes, "NPDES_CS_VIOLATIONS.csv")
usvi_cs_viol <- npdes_csv_raw |>
  filter(NPDES_ID %in% usvi_npdes_ids)
save_extract(usvi_cs_viol, "npdes_cs_violations_vi.csv",
             "NPDES: NPDES_CS_VIOLATIONS (USVI)", "NPDES_ID")

# Step 4f: NPDES_PS_VIOLATIONS (large - chunked) - permit schedule violations
cat("Reading NPDES_PS_VIOLATIONS (large, chunked)...\n")
usvi_ps_viol <- filter_zip_csv_chunked(
  ZIPS$npdes, "NPDES_PS_VIOLATIONS.csv",
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
save_extract(usvi_ps_viol, "npdes_ps_violations_vi.csv",
             "NPDES: NPDES_PS_VIOLATIONS (USVI)", "NPDES_ID")

# Step 4g: NPDES_SE_VIOLATIONS - schedule event violations
cat("Reading NPDES_SE_VIOLATIONS (large, chunked)...\n")
usvi_se_viol <- filter_zip_csv_chunked(
  ZIPS$npdes, "NPDES_SE_VIOLATIONS.csv",
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
save_extract(usvi_se_viol, "npdes_se_violations_vi.csv",
             "NPDES: NPDES_SE_VIOLATIONS (USVI)", "NPDES_ID")

# Step 4h: NPDES_INSPECTIONS (large - chunked)
cat("Reading NPDES_INSPECTIONS (large, chunked)...\n")
usvi_npdes_insp <- filter_zip_csv_chunked(
  ZIPS$npdes, "NPDES_INSPECTIONS.csv",
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
save_extract(usvi_npdes_insp, "npdes_inspections_vi.csv",
             "NPDES: NPDES_INSPECTIONS (USVI)", "NPDES_ID")

# Step 4i: NPDES_QNCR_HISTORY (large - chunked) - quarterly noncompliance
cat("Reading NPDES_QNCR_HISTORY (large, chunked)...\n")
usvi_qncr <- filter_zip_csv_chunked(
  ZIPS$npdes, "NPDES_QNCR_HISTORY.csv",
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
save_extract(usvi_qncr, "npdes_qncr_history_vi.csv",
             "NPDES: NPDES_QNCR_HISTORY (USVI)", "NPDES_ID")

# ===========================================================================
# 5. Summary report
# ===========================================================================

cat("\n=== EXTRACTION SUMMARY ===\n")
cat("Output directory:", OUT_DIR, "\n\n")

extract_files <- list.files(OUT_DIR, pattern = "\\.csv$", full.names = FALSE)
total_rows <- 0L
for (f in sort(extract_files)) {
  df <- read_csv(file.path(OUT_DIR, f), show_col_types = FALSE)
  sz <- file.size(file.path(OUT_DIR, f))
  cat(sprintf("  %-55s %6d rows  %s\n", f, nrow(df),
              format(structure(sz, class = "object_size"), units = "auto")))
  total_rows <- total_rows + nrow(df)
}
cat(sprintf("\nTotal records extracted: %d across %d files\n",
            total_rows, length(extract_files)))

cat("\n=== VALIDATION NOTES ===\n")
cat("1. USVI facilities identified via STATE_CODE='VI' (CAA, NPDES, FE&C) and STATE_CODE='VI' / PWSID prefix 'VI' (SDWA)\n")
cat("2. Related records (violations, conclusions, dollars, milestones) joined via ACTIVITY_ID, NPDES_ID, PWSID\n")
cat("3. EPA_INFORMAL and FEC_INSPECTIONS joined via REGISTRY_ID against known USVI FRS IDs\n")
cat("4. SDWA violations include all historical records for USVI systems - not just current violations\n")
cat("5. FE&C cases represent federal enforcement; some actions may also appear in program databases\n")
cat("6. SDWA_REF_CODE_VALUES retained in full as a lookup table (125 KB)\n")
cat("\nTo reproduce: download the national archives listed in data/raw/echo_bulk/data_sources.md\n")
cat("and run this script from the project root.\n")

# Clean up temp extracts to free disk space
cat("\nCleaning up temporary extracted files from", TEMP_DIR, "...\n")
temp_csvs <- list.files(TEMP_DIR, pattern = "\\.csv$", full.names = TRUE)
file.remove(temp_csvs)
cat("Removed", length(temp_csvs), "temporary CSV files.\n")

cat("\nDone.\n")

