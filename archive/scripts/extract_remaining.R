# archive/scripts/extract_remaining.R
# Run the SDWA_FACILITIES, SDWA_SITE_VISITS, and all NPDES extractions.
# The main extraction script (extract_usvi_bulk.R) crashed on SDWA_FACILITIES
# due to an em dash encoding issue (now fixed). The SDWA violations, LCR
# samples, ref codes, water systems, AIR data, and FE&C data are already saved.
# This script handles only the remaining tables.
#
# Run from project root.

library(readr)
library(dplyr)
library(stringr)

ECHO_BULK <- "data/raw/echo_bulk"
OUT_DIR   <- "data/raw/bulk_extracts"
TEMP_DIR  <- file.path(tempdir(), "echo_remaining_work")
dir.create(TEMP_DIR, recursive = TRUE, showWarnings = FALSE)

ZIPS <- list(
  sdwa  = file.path(ECHO_BULK, "SDWA_latest_downloads.zip"),
  npdes = file.path(ECHO_BULK, "npdes_downloads.zip")
)

extract_to_temp <- function(zip_path, csv_name) {
  dest <- file.path(TEMP_DIR, csv_name)
  if (!file.exists(dest)) {
    cat(sprintf("    Extracting %s ...\n", csv_name))
    unzip(zip_path, files = csv_name, exdir = TEMP_DIR, overwrite = TRUE)
  }
  dest
}

filter_csv_chunked <- function(path, filter_fn, chunk_size = 100000) {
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

# Load USVI PWS IDs from already-saved extract
usvi_pws <- read_csv(file.path(OUT_DIR, "sdwa_pub_water_systems_vi.csv"), show_col_types = FALSE)
usvi_pwsids <- unique(usvi_pws$PWSID)
cat(sprintf("USVI PWS IDs loaded: %d\n", length(usvi_pwsids)))

# Load USVI registry IDs from existing ECHO data
existing_caa  <- tryCatch(read_csv("data/raw/echo_caa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_cwa  <- tryCatch(read_csv("data/raw/echo_cwa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_rcra <- tryCatch(read_csv("data/raw/echo_rcra_vi.csv", show_col_types = FALSE), error = function(e) NULL)
all_usvi_registry_ids <- unique(c(
  if (!is.null(existing_caa))  as.character(existing_caa$RegistryID),
  if (!is.null(existing_cwa))  as.character(existing_cwa$RegistryID),
  if (!is.null(existing_rcra)) as.character(existing_rcra$RegistryID)
))
all_usvi_registry_ids <- all_usvi_registry_ids[!is.na(all_usvi_registry_ids) & all_usvi_registry_ids != ""]
cat(sprintf("USVI registry IDs loaded: %d\n\n", length(all_usvi_registry_ids)))

# ===========================================================================
# SDWA: remaining tables
# ===========================================================================
cat("=== SDWA remaining tables ===\n")

# SDWA_FACILITIES
cat("Reading SDWA_FACILITIES (chunked)...\n")
sdwa_fac_path <- extract_to_temp(ZIPS$sdwa, "SDWA_FACILITIES.csv")
usvi_sdwa_fac <- filter_csv_chunked(
  sdwa_fac_path,
  filter_fn = function(chunk) chunk |> filter(PWSID %in% usvi_pwsids),
  chunk_size = 100000
)
write_csv(usvi_sdwa_fac, file.path(OUT_DIR, "sdwa_facilities_vi.csv"))
cat(sprintf("  Saved: sdwa_facilities_vi.csv (%d rows, %d unique PWSID)\n",
            nrow(usvi_sdwa_fac), n_distinct(usvi_sdwa_fac$PWSID)))

# SDWA_SITE_VISITS
cat("Reading SDWA_SITE_VISITS (large, chunked)...\n")
sdwa_visits_path <- extract_to_temp(ZIPS$sdwa, "SDWA_SITE_VISITS.csv")
usvi_sdwa_visits <- filter_csv_chunked(
  sdwa_visits_path,
  filter_fn = function(chunk) chunk |> filter(PWSID %in% usvi_pwsids),
  chunk_size = 100000
)
write_csv(usvi_sdwa_visits, file.path(OUT_DIR, "sdwa_site_visits_vi.csv"))
cat(sprintf("  Saved: sdwa_site_visits_vi.csv (%d rows)\n", nrow(usvi_sdwa_visits)))

cat("\n")

# ===========================================================================
# NPDES: all tables
# ===========================================================================
cat("=== ICIS-NPDES Clean Water Act ===\n")

# ICIS_FACILITIES
cat("Reading ICIS_FACILITIES (chunked)...\n")
npdes_fac_path <- extract_to_temp(ZIPS$npdes, "ICIS_FACILITIES.csv")
usvi_npdes_fac <- filter_csv_chunked(
  npdes_fac_path,
  filter_fn = function(chunk) chunk |> filter(STATE_CODE == "VI"),
  chunk_size = 100000
)
usvi_npdes_ids <- unique(usvi_npdes_fac$NPDES_ID)
write_csv(usvi_npdes_fac, file.path(OUT_DIR, "npdes_facilities_vi.csv"))
cat(sprintf("  Saved: npdes_facilities_vi.csv (%d rows, %d unique NPDES_ID)\n",
            nrow(usvi_npdes_fac), length(usvi_npdes_ids)))

# ICIS_PERMITS
cat("Reading ICIS_PERMITS (chunked)...\n")
npdes_perm_path <- extract_to_temp(ZIPS$npdes, "ICIS_PERMITS.csv")
usvi_npdes_permits <- filter_csv_chunked(
  npdes_perm_path,
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_npdes_permits, file.path(OUT_DIR, "npdes_permits_vi.csv"))
cat(sprintf("  Saved: npdes_permits_vi.csv (%d rows)\n", nrow(usvi_npdes_permits)))

# NPDES_FORMAL_ENFORCEMENT_ACTIONS
cat("Reading NPDES_FORMAL_ENFORCEMENT_ACTIONS...\n")
npdes_formal_path <- extract_to_temp(ZIPS$npdes, "NPDES_FORMAL_ENFORCEMENT_ACTIONS.csv")
npdes_formal_raw <- read_csv(npdes_formal_path, show_col_types = FALSE)
usvi_npdes_formal <- npdes_formal_raw |>
  filter(NPDES_ID %in% usvi_npdes_ids | REGISTRY_ID %in% all_usvi_registry_ids)
write_csv(usvi_npdes_formal, file.path(OUT_DIR, "npdes_formal_enforcement_vi.csv"))
cat(sprintf("  Saved: npdes_formal_enforcement_vi.csv (%d rows)\n", nrow(usvi_npdes_formal)))

# NPDES_INFORMAL_ENFORCEMENT_ACTIONS (large)
cat("Reading NPDES_INFORMAL_ENFORCEMENT_ACTIONS (chunked)...\n")
npdes_inf_path <- extract_to_temp(ZIPS$npdes, "NPDES_INFORMAL_ENFORCEMENT_ACTIONS.csv")
usvi_npdes_informal <- filter_csv_chunked(
  npdes_inf_path,
  filter_fn = function(chunk) {
    chunk |> filter(NPDES_ID %in% usvi_npdes_ids | REGISTRY_ID %in% all_usvi_registry_ids)
  },
  chunk_size = 100000
)
write_csv(usvi_npdes_informal, file.path(OUT_DIR, "npdes_informal_enforcement_vi.csv"))
cat(sprintf("  Saved: npdes_informal_enforcement_vi.csv (%d rows)\n", nrow(usvi_npdes_informal)))
if (nrow(usvi_npdes_informal) > 0) {
  cat("  Sample:\n")
  print(head(usvi_npdes_informal |> select(NPDES_ID, REGISTRY_ID, AGENCY, ENF_TYPE_DESC, ACHIEVED_DATE), 10))
}

# NPDES_CS_VIOLATIONS
cat("Reading NPDES_CS_VIOLATIONS...\n")
npdes_csv_path <- extract_to_temp(ZIPS$npdes, "NPDES_CS_VIOLATIONS.csv")
npdes_csv_raw <- read_csv(npdes_csv_path, show_col_types = FALSE)
usvi_cs_viol <- npdes_csv_raw |> filter(NPDES_ID %in% usvi_npdes_ids)
write_csv(usvi_cs_viol, file.path(OUT_DIR, "npdes_cs_violations_vi.csv"))
cat(sprintf("  Saved: npdes_cs_violations_vi.csv (%d rows)\n", nrow(usvi_cs_viol)))

# NPDES_PS_VIOLATIONS (large)
cat("Reading NPDES_PS_VIOLATIONS (chunked)...\n")
npdes_psv_path <- extract_to_temp(ZIPS$npdes, "NPDES_PS_VIOLATIONS.csv")
usvi_ps_viol <- filter_csv_chunked(
  npdes_psv_path,
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_ps_viol, file.path(OUT_DIR, "npdes_ps_violations_vi.csv"))
cat(sprintf("  Saved: npdes_ps_violations_vi.csv (%d rows)\n", nrow(usvi_ps_viol)))

# NPDES_SE_VIOLATIONS (large)
cat("Reading NPDES_SE_VIOLATIONS (chunked)...\n")
npdes_sev_path <- extract_to_temp(ZIPS$npdes, "NPDES_SE_VIOLATIONS.csv")
usvi_se_viol <- filter_csv_chunked(
  npdes_sev_path,
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_se_viol, file.path(OUT_DIR, "npdes_se_violations_vi.csv"))
cat(sprintf("  Saved: npdes_se_violations_vi.csv (%d rows)\n", nrow(usvi_se_viol)))

# NPDES_INSPECTIONS (large)
cat("Reading NPDES_INSPECTIONS (chunked)...\n")
npdes_insp_path <- extract_to_temp(ZIPS$npdes, "NPDES_INSPECTIONS.csv")
usvi_npdes_insp <- filter_csv_chunked(
  npdes_insp_path,
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_npdes_insp, file.path(OUT_DIR, "npdes_inspections_vi.csv"))
cat(sprintf("  Saved: npdes_inspections_vi.csv (%d rows)\n", nrow(usvi_npdes_insp)))

# NPDES_QNCR_HISTORY (large)
cat("Reading NPDES_QNCR_HISTORY (chunked)...\n")
npdes_qncr_path <- extract_to_temp(ZIPS$npdes, "NPDES_QNCR_HISTORY.csv")
usvi_qncr <- filter_csv_chunked(
  npdes_qncr_path,
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_qncr, file.path(OUT_DIR, "npdes_qncr_history_vi.csv"))
cat(sprintf("  Saved: npdes_qncr_history_vi.csv (%d rows)\n", nrow(usvi_qncr)))

cat("\n=== REMAINING EXTRACTION COMPLETE ===\n")

# Clean up temp extracts
cat("Cleaning up temporary files...\n")
file.remove(list.files(TEMP_DIR, full.names = TRUE))
cat("Done.\n")
