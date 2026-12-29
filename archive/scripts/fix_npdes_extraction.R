# archive/scripts/fix_npdes_extraction.R
# Complete NPDES extraction starting from ICIS_PERMITS.
# NPDES_FACILITIES (390 rows) already saved. This script handles
# ICIS_PERMITS (uses EXTERNAL_PERMIT_NMBR, not NPDES_ID) and all
# downstream NPDES tables.
# Run from project root.

library(readr)
library(dplyr)
library(stringr)

OUT_DIR   <- "data/raw/bulk_extracts"
ECHO_BULK <- "data/raw/echo_bulk"
NPDES_ZIP <- file.path(ECHO_BULK, "npdes_downloads.zip")
TEMP_DIR  <- file.path(tempdir(), "npdes_fix_work")
dir.create(TEMP_DIR, recursive = TRUE, showWarnings = FALSE)

extract_npdes <- function(csv_name) {
  tmpf <- file.path(TEMP_DIR, csv_name)
  if (!file.exists(tmpf)) {
    cat(sprintf("  Extracting %s ...\n", csv_name))
    unzip(NPDES_ZIP, files = csv_name, exdir = TEMP_DIR, overwrite = TRUE)
  }
  tmpf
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

# Load already-saved NPDES facilities to get permit IDs
npdes_fac <- read_csv(file.path(OUT_DIR, "npdes_facilities_vi.csv"), show_col_types = FALSE)
usvi_npdes_ids <- unique(npdes_fac$NPDES_ID)
cat(sprintf("USVI NPDES IDs: %d\n\n", length(usvi_npdes_ids)))

# Registry IDs for cross-program lookup
existing_caa  <- tryCatch(read_csv("data/raw/echo_caa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_cwa  <- tryCatch(read_csv("data/raw/echo_cwa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_rcra <- tryCatch(read_csv("data/raw/echo_rcra_vi.csv", show_col_types = FALSE), error = function(e) NULL)
all_usvi_reg <- unique(c(
  if (!is.null(existing_caa))  as.character(existing_caa$RegistryID),
  if (!is.null(existing_cwa))  as.character(existing_cwa$RegistryID),
  if (!is.null(existing_rcra)) as.character(existing_rcra$RegistryID)
))
all_usvi_reg <- all_usvi_reg[!is.na(all_usvi_reg) & all_usvi_reg != ""]
cat(sprintf("USVI registry IDs: %d\n\n", length(all_usvi_reg)))

# ICIS_PERMITS -- uses EXTERNAL_PERMIT_NMBR, not NPDES_ID
cat("Reading ICIS_PERMITS (chunked)...\n")
permits_path <- extract_npdes("ICIS_PERMITS.csv")
usvi_permits <- filter_csv_chunked(
  permits_path,
  filter_fn = function(chunk) chunk |> filter(EXTERNAL_PERMIT_NMBR %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_permits, file.path(OUT_DIR, "npdes_permits_vi.csv"))
cat(sprintf("  Saved: npdes_permits_vi.csv (%d rows, %d unique permit numbers)\n",
            nrow(usvi_permits), n_distinct(usvi_permits$EXTERNAL_PERMIT_NMBR)))

# NPDES_FORMAL_ENFORCEMENT_ACTIONS (small enough to read directly)
cat("\nReading NPDES_FORMAL_ENFORCEMENT_ACTIONS...\n")
formal_path <- extract_npdes("NPDES_FORMAL_ENFORCEMENT_ACTIONS.csv")
formal_raw  <- read_csv(formal_path, show_col_types = FALSE)
usvi_formal <- formal_raw |> filter(NPDES_ID %in% usvi_npdes_ids)
write_csv(usvi_formal, file.path(OUT_DIR, "npdes_formal_enforcement_vi.csv"))
cat(sprintf("  Saved: npdes_formal_enforcement_vi.csv (%d rows)\n", nrow(usvi_formal)))
if (nrow(usvi_formal) > 0) {
  cat("  Sample:\n")
  print(usvi_formal |> select(NPDES_ID, AGENCY, ENF_TYPE_CODE, SETTLEMENT_ENTERED_DATE,
                               FED_PENALTY_ASSESSED_AMT) |> head(10))
}

# NPDES_INFORMAL_ENFORCEMENT_ACTIONS (large)
cat("\nReading NPDES_INFORMAL_ENFORCEMENT_ACTIONS (chunked)...\n")
informal_path <- extract_npdes("NPDES_INFORMAL_ENFORCEMENT_ACTIONS.csv")
usvi_informal <- filter_csv_chunked(
  informal_path,
  filter_fn = function(chunk) {
    chunk |> filter(NPDES_ID %in% usvi_npdes_ids | REGISTRY_ID %in% all_usvi_reg)
  },
  chunk_size = 100000
)
write_csv(usvi_informal, file.path(OUT_DIR, "npdes_informal_enforcement_vi.csv"))
cat(sprintf("  Saved: npdes_informal_enforcement_vi.csv (%d rows)\n", nrow(usvi_informal)))
if (nrow(usvi_informal) > 0) {
  cat("  By agency:\n"); print(table(usvi_informal$AGENCY))
  cat("  By type:\n"); print(sort(table(usvi_informal$ENF_TYPE_DESC), decreasing = TRUE))
  cat("  Sample:\n")
  print(usvi_informal |> select(NPDES_ID, AGENCY, ENF_TYPE_DESC, ACHIEVED_DATE) |> head(10))
}

# NPDES_CS_VIOLATIONS
cat("\nReading NPDES_CS_VIOLATIONS...\n")
csv_path <- extract_npdes("NPDES_CS_VIOLATIONS.csv")
npdes_csv_raw <- read_csv(csv_path, show_col_types = FALSE)
usvi_cs_viol <- npdes_csv_raw |> filter(NPDES_ID %in% usvi_npdes_ids)
write_csv(usvi_cs_viol, file.path(OUT_DIR, "npdes_cs_violations_vi.csv"))
cat(sprintf("  Saved: npdes_cs_violations_vi.csv (%d rows)\n", nrow(usvi_cs_viol)))

# NPDES_PS_VIOLATIONS (large)
cat("\nReading NPDES_PS_VIOLATIONS (chunked)...\n")
psv_path <- extract_npdes("NPDES_PS_VIOLATIONS.csv")
usvi_ps_viol <- filter_csv_chunked(
  psv_path,
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_ps_viol, file.path(OUT_DIR, "npdes_ps_violations_vi.csv"))
cat(sprintf("  Saved: npdes_ps_violations_vi.csv (%d rows)\n", nrow(usvi_ps_viol)))

# NPDES_SE_VIOLATIONS (large)
cat("\nReading NPDES_SE_VIOLATIONS (chunked)...\n")
sev_path <- extract_npdes("NPDES_SE_VIOLATIONS.csv")
usvi_se_viol <- filter_csv_chunked(
  sev_path,
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_se_viol, file.path(OUT_DIR, "npdes_se_violations_vi.csv"))
cat(sprintf("  Saved: npdes_se_violations_vi.csv (%d rows)\n", nrow(usvi_se_viol)))

# NPDES_INSPECTIONS (large)
cat("\nReading NPDES_INSPECTIONS (chunked)...\n")
insp_path <- extract_npdes("NPDES_INSPECTIONS.csv")
usvi_insp <- filter_csv_chunked(
  insp_path,
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_insp, file.path(OUT_DIR, "npdes_inspections_vi.csv"))
cat(sprintf("  Saved: npdes_inspections_vi.csv (%d rows)\n", nrow(usvi_insp)))

# NPDES_QNCR_HISTORY (large)
cat("\nReading NPDES_QNCR_HISTORY (chunked)...\n")
qncr_path <- extract_npdes("NPDES_QNCR_HISTORY.csv")
usvi_qncr <- filter_csv_chunked(
  qncr_path,
  filter_fn = function(chunk) chunk |> filter(NPDES_ID %in% usvi_npdes_ids),
  chunk_size = 100000
)
write_csv(usvi_qncr, file.path(OUT_DIR, "npdes_qncr_history_vi.csv"))
cat(sprintf("  Saved: npdes_qncr_history_vi.csv (%d rows)\n", nrow(usvi_qncr)))

cat("\n=== NPDES EXTRACTION COMPLETE ===\n")
cat(sprintf("Informal enforcement found: %d records\n", nrow(usvi_informal)))
cat(sprintf("Formal enforcement found:   %d records\n", nrow(usvi_formal)))
cat(sprintf("PS violations found:        %d records\n", nrow(usvi_ps_viol)))
cat(sprintf("SE violations found:        %d records\n", nrow(usvi_se_viol)))
cat(sprintf("QNCR history found:         %d records\n", nrow(usvi_qncr)))

# Clean up
file.remove(list.files(TEMP_DIR, full.names = TRUE))
cat("Done.\n")
