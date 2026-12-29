# archive/scripts/fix_fec_extraction.R
# Targeted fix: re-extract FE&C tables using CASE_FACILITIES (already saved)
# to derive the correct USVI activity IDs, then filter CASE_ENFORCEMENTS
# and all related FE&C tables from the temp file (still on disk).
#
# Run from project root after the main extraction partially completed.

library(readr)
library(dplyr)

TEMP_CASE_ENF <- "C:/Users/johbr/AppData/Local/Temp/RtmpMtPLq7/echo_extract_work/CASE_ENFORCEMENTS.csv"
OUT_DIR       <- "data/raw/bulk_extracts"
ECHO_BULK     <- "data/raw/echo_bulk"
FEC_ZIP       <- file.path(ECHO_BULK, "case_downloads.zip")

if (!file.exists(TEMP_CASE_ENF)) {
  stop("CASE_ENFORCEMENTS.csv not found at expected temp path: ", TEMP_CASE_ENF,
       "\nRe-extract from the original ZIP using the main extraction script.")
}

# Step 1: Load already-saved CASE_FACILITIES to get USVI activity IDs
cat("Loading saved CASE_FACILITIES (USVI)...\n")
case_fac <- read_csv(file.path(OUT_DIR, "fec_case_facilities_vi.csv"), show_col_types = FALSE)
usvi_activity_ids  <- unique(case_fac$ACTIVITY_ID)
usvi_case_numbers  <- unique(case_fac$CASE_NUMBER)
usvi_fec_registry  <- unique(case_fac$REGISTRY_ID[!is.na(case_fac$REGISTRY_ID)])
cat(sprintf("  USVI activity IDs: %d  |  case numbers: %d  |  registry IDs: %d\n",
            length(usvi_activity_ids), length(usvi_case_numbers), length(usvi_fec_registry)))

# Step 2: Filter CASE_ENFORCEMENTS from temp file
cat("\nReading CASE_ENFORCEMENTS from temp...\n")
case_enf_raw <- read_csv(TEMP_CASE_ENF, show_col_types = FALSE)
usvi_enf <- case_enf_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
cat(sprintf("  USVI enforcement cases: %d  |  unique IDs: %d\n",
            nrow(usvi_enf), n_distinct(usvi_enf$ACTIVITY_ID)))

write_csv(usvi_enf, file.path(OUT_DIR, "fec_case_enforcements_vi.csv"))
cat("  Saved: fec_case_enforcements_vi.csv\n")

# Show summary with penalties
cat("\nTop cases by penalty:\n")
usvi_enf |>
  select(ACTIVITY_ID, CASE_NUMBER, ACTIVITY_NAME, FISCAL_YEAR,
         ACTIVITY_STATUS_DESC, TOTAL_PENALTY_ASSESSED_AMT, PRIMARY_LAW) |>
  mutate(TOTAL_PENALTY_ASSESSED_AMT = as.numeric(TOTAL_PENALTY_ASSESSED_AMT)) |>
  filter(!is.na(TOTAL_PENALTY_ASSESSED_AMT), TOTAL_PENALTY_ASSESSED_AMT > 0) |>
  arrange(desc(TOTAL_PENALTY_ASSESSED_AMT)) |>
  head(20) |>
  print()

cat("\nCase count by fiscal year (most recent 15):\n")
usvi_enf |>
  count(FISCAL_YEAR) |>
  arrange(desc(FISCAL_YEAR)) |>
  head(15) |>
  print()

cat("\nCase count by primary law:\n")
print(table(usvi_enf$PRIMARY_LAW, useNA = "ifany"))

# Step 3: Re-extract other FE&C tables from ZIP using activity IDs
# These all need to be re-extracted because the previous run used the wrong IDs

extract_fec <- function(csv_name) {
  cat(sprintf("\nReading %s from ZIP...\n", csv_name))
  tmpf <- file.path(tempdir(), csv_name)
  unzip(FEC_ZIP, files = csv_name, exdir = tempdir(), overwrite = TRUE)
  df <- read_csv(tmpf, show_col_types = FALSE)
  file.remove(tmpf)
  df
}

# CASE_ENFORCEMENT_CONCLUSIONS
conc_raw <- extract_fec("CASE_ENFORCEMENT_CONCLUSIONS.csv")
usvi_conc <- conc_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
usvi_enf_conclusion_ids <- unique(usvi_conc$ENF_CONCLUSION_ID)
write_csv(usvi_conc, file.path(OUT_DIR, "fec_case_conclusions_vi.csv"))
cat(sprintf("  Saved: %d conclusions, %d unique ENF_CONCLUSION_IDs\n",
            nrow(usvi_conc), length(usvi_enf_conclusion_ids)))

# CASE_ENFORCEMENT_CONCLUSION_DOLLARS
dollars_raw <- extract_fec("CASE_ENFORCEMENT_CONCLUSION_DOLLARS.csv")
usvi_dollars <- dollars_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids | ENF_CONCLUSION_ID %in% usvi_enf_conclusion_ids)
write_csv(usvi_dollars, file.path(OUT_DIR, "fec_case_conclusion_dollars_vi.csv"))
cat(sprintf("  Saved: %d penalty dollar records\n", nrow(usvi_dollars)))

if (nrow(usvi_dollars) > 0) {
  cat("\n  Penalty dollar summary:\n")
  usvi_dollars |>
    select(ACTIVITY_ID, CASE_NUMBER, ENF_CONCLUSION_ID, FED_PENALTY,
           STATE_LOCAL_PENALTY_AMT, SEP_COST, COMPLIANCE_ACTION_COST) |>
    mutate(across(where(is.character), as.numeric)) |>
    filter(!is.na(FED_PENALTY) | !is.na(SEP_COST)) |>
    arrange(desc(coalesce(as.numeric(FED_PENALTY), 0))) |>
    print()
}

# CASE_ENFORCEMENT_CONCLUSION_FACILITIES
concfac_raw <- extract_fec("CASE_ENFORCEMENT_CONCLUSION_FACILITIES.csv")
usvi_concfac <- concfac_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids | ENF_CONCLUSION_ID %in% usvi_enf_conclusion_ids)
write_csv(usvi_concfac, file.path(OUT_DIR, "fec_case_conclusion_facilities_vi.csv"))
cat(sprintf("  Saved: %d conclusion-facility records\n", nrow(usvi_concfac)))

# CASE_VIOLATIONS
viol_raw <- extract_fec("CASE_VIOLATIONS.csv")
usvi_viol <- viol_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_viol, file.path(OUT_DIR, "fec_case_violations_vi.csv"))
cat(sprintf("  Saved: %d violation records\n", nrow(usvi_viol)))

# CASE_PROGRAMS
prog_raw <- extract_fec("CASE_PROGRAMS.csv")
usvi_prog <- prog_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_prog, file.path(OUT_DIR, "fec_case_programs_vi.csv"))
cat(sprintf("  Saved: %d program records\n", nrow(usvi_prog)))
cat("  Programs: "); print(table(usvi_prog$PROGRAM_DESC))

# CASE_LAW_SECTIONS
law_raw <- extract_fec("CASE_LAW_SECTIONS.csv")
usvi_law <- law_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_law, file.path(OUT_DIR, "fec_case_law_sections_vi.csv"))
cat(sprintf("  Saved: %d law section records\n", nrow(usvi_law)))

# CASE_MILESTONES
mile_raw <- extract_fec("CASE_MILESTONES.csv")
usvi_mile <- mile_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_mile, file.path(OUT_DIR, "fec_case_milestones_vi.csv"))
cat(sprintf("  Saved: %d milestone records\n", nrow(usvi_mile)))

# CASE_DEFENDANTS
def_raw <- extract_fec("CASE_DEFENDANTS.csv")
usvi_def <- def_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_def, file.path(OUT_DIR, "fec_case_defendants_vi.csv"))
cat(sprintf("  Saved: %d defendant records\n", nrow(usvi_def)))

# CASE_ENFORCEMENT_TYPE
type_raw <- extract_fec("CASE_ENFORCEMENT_TYPE.csv")
usvi_type <- type_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_type, file.path(OUT_DIR, "fec_case_enforcement_type_vi.csv"))
cat(sprintf("  Saved: %d enforcement type records\n", nrow(usvi_type)))

# CASE_RELIEF_SOUGHT
relief_raw <- extract_fec("CASE_RELIEF_SOUGHT.csv")
usvi_relief <- relief_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_relief, file.path(OUT_DIR, "fec_case_relief_sought_vi.csv"))
cat(sprintf("  Saved: %d relief sought records\n", nrow(usvi_relief)))

# EPA_INFORMAL_ENFORCEMENT_ACTIONS
existing_caa  <- tryCatch(read_csv("data/raw/echo_caa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_cwa  <- tryCatch(read_csv("data/raw/echo_cwa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_rcra <- tryCatch(read_csv("data/raw/echo_rcra_vi.csv", show_col_types = FALSE), error = function(e) NULL)
all_usvi_registry_ids <- unique(c(
  if (!is.null(existing_caa))  as.character(existing_caa$RegistryID),
  if (!is.null(existing_cwa))  as.character(existing_cwa$RegistryID),
  if (!is.null(existing_rcra)) as.character(existing_rcra$RegistryID),
  usvi_fec_registry
))
all_usvi_registry_ids <- all_usvi_registry_ids[!is.na(all_usvi_registry_ids) & all_usvi_registry_ids != ""]

informal_raw <- extract_fec("EPA_INFORMAL_ENFORCEMENT_ACTIONS.csv")
usvi_informal <- informal_raw |>
  filter(REGISTRY_ID %in% all_usvi_registry_ids |
         grepl("^VI", coalesce(PGM_SYS_ID, "")))
write_csv(usvi_informal, file.path(OUT_DIR, "fec_epa_informal_actions_vi.csv"))
cat(sprintf("  Saved: %d informal enforcement actions\n", nrow(usvi_informal)))

cat("\n=== FE&C EXTRACTION COMPLETE ===\n")
cat("Summary of Ritz-Carlton cases:\n")
ritz_ids <- case_fac |> filter(grepl("RITZ", FACILITY_NAME)) |> pull(ACTIVITY_ID)
usvi_enf |>
  filter(ACTIVITY_ID %in% ritz_ids) |>
  select(ACTIVITY_ID, CASE_NUMBER, ACTIVITY_NAME, FISCAL_YEAR,
         ACTIVITY_STATUS_DESC, TOTAL_PENALTY_ASSESSED_AMT, PRIMARY_LAW) |>
  print()

cat("\nSummary of VIWAPA cases (2015+):\n")
viwapa_ids <- case_fac |>
  filter(grepl("WATER.*POWER|WAPA", FACILITY_NAME)) |>
  pull(ACTIVITY_ID)
usvi_enf |>
  filter(ACTIVITY_ID %in% viwapa_ids, as.numeric(FISCAL_YEAR) >= 2015) |>
  select(ACTIVITY_ID, CASE_NUMBER, ACTIVITY_NAME, FISCAL_YEAR,
         ACTIVITY_STATUS_DESC, TOTAL_PENALTY_ASSESSED_AMT, PRIMARY_LAW) |>
  arrange(FISCAL_YEAR) |>
  print()

cat("\nDone.\n")
