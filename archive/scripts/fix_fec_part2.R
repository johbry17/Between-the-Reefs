# archive/scripts/fix_fec_part2.R
# Continue FE&C extraction: extract enforcement conclusions, violations,
# programs, defendants, law sections, milestones, and informal actions.
# Run from project root. Requires fec_case_facilities_vi.csv and
# fec_case_enforcements_vi.csv already saved in data/raw/bulk_extracts/.

library(readr)
library(dplyr)
library(stringr)

OUT_DIR   <- "data/raw/bulk_extracts"
ECHO_BULK <- "data/raw/echo_bulk"
FEC_ZIP   <- file.path(ECHO_BULK, "case_downloads.zip")
TEMP_DIR  <- file.path(tempdir(), "fec_fix_work")
dir.create(TEMP_DIR, recursive = TRUE, showWarnings = FALSE)

extract_fec <- function(csv_name) {
  tmpf <- file.path(TEMP_DIR, csv_name)
  if (!file.exists(tmpf)) {
    cat(sprintf("  Extracting %s ...\n", csv_name))
    unzip(FEC_ZIP, files = csv_name, exdir = TEMP_DIR, overwrite = TRUE)
  }
  read_csv(tmpf, show_col_types = FALSE)
}

# Load activity IDs from saved CASE_FACILITIES
case_fac <- read_csv(file.path(OUT_DIR, "fec_case_facilities_vi.csv"), show_col_types = FALSE)
usvi_activity_ids      <- unique(case_fac$ACTIVITY_ID)
usvi_case_numbers      <- unique(case_fac$CASE_NUMBER)
usvi_fec_registry_ids  <- unique(case_fac$REGISTRY_ID[!is.na(case_fac$REGISTRY_ID)])
cat(sprintf("Activity IDs: %d  |  Registry IDs: %d\n\n",
            length(usvi_activity_ids), length(usvi_fec_registry_ids)))

# CASE_ENFORCEMENT_CONCLUSIONS
cat("Reading CASE_ENFORCEMENT_CONCLUSIONS...\n")
conc_raw <- extract_fec("CASE_ENFORCEMENT_CONCLUSIONS.csv")
usvi_conc <- conc_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
usvi_enf_conclusion_ids <- unique(usvi_conc$ENF_CONCLUSION_ID)
write_csv(usvi_conc, file.path(OUT_DIR, "fec_case_conclusions_vi.csv"))
cat(sprintf("  Saved: %d conclusions (%d unique ENF_CONCLUSION_IDs)\n",
            nrow(usvi_conc), length(usvi_enf_conclusion_ids)))

if (nrow(usvi_conc) > 0) {
  cat("  Penalty summary (FED_PENALTY_ASSESSED_AMT):\n")
  usvi_conc |>
    mutate(fed = as.numeric(FED_PENALTY_ASSESSED_AMT),
           sep = as.numeric(SEP_AMT)) |>
    filter(!is.na(fed) | !is.na(sep)) |>
    select(ACTIVITY_ID, CASE_NUMBER, ENF_CONCLUSION_ACTION_CODE,
           SETTLEMENT_FY = SETTLEMENT_FY, PRIMARY_LAW,
           FED_PENALTY_ASSESSED_AMT, SEP_AMT, COMPLIANCE_ACTION_COST) |>
    arrange(desc(as.numeric(FED_PENALTY_ASSESSED_AMT))) |>
    head(20) |>
    print()
}

# CASE_ENFORCEMENT_CONCLUSION_DOLLARS
cat("\nReading CASE_ENFORCEMENT_CONCLUSION_DOLLARS...\n")
dollars_raw <- extract_fec("CASE_ENFORCEMENT_CONCLUSION_DOLLARS.csv")
usvi_dollars <- dollars_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids | ENF_CONCLUSION_ID %in% usvi_enf_conclusion_ids)
write_csv(usvi_dollars, file.path(OUT_DIR, "fec_case_conclusion_dollars_vi.csv"))
cat(sprintf("  Saved: %d penalty dollar records\n", nrow(usvi_dollars)))
if (nrow(usvi_dollars) > 0) {
  cat("  Sample:\n")
  usvi_dollars |>
    mutate(across(where(is.character), ~ suppressWarnings(as.numeric(.)))) |>
    arrange(desc(coalesce(FED_PENALTY, 0))) |>
    head(10) |> print()
}

# CASE_ENFORCEMENT_CONCLUSION_FACILITIES
cat("\nReading CASE_ENFORCEMENT_CONCLUSION_FACILITIES...\n")
concfac_raw <- extract_fec("CASE_ENFORCEMENT_CONCLUSION_FACILITIES.csv")
usvi_concfac <- concfac_raw |>
  filter(ACTIVITY_ID %in% usvi_activity_ids | ENF_CONCLUSION_ID %in% usvi_enf_conclusion_ids)
write_csv(usvi_concfac, file.path(OUT_DIR, "fec_case_conclusion_facilities_vi.csv"))
cat(sprintf("  Saved: %d conclusion-facility records\n", nrow(usvi_concfac)))

# CASE_VIOLATIONS
cat("\nReading CASE_VIOLATIONS...\n")
viol_raw <- extract_fec("CASE_VIOLATIONS.csv")
usvi_viol <- viol_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_viol, file.path(OUT_DIR, "fec_case_violations_vi.csv"))
cat(sprintf("  Saved: %d violation type records\n", nrow(usvi_viol)))
if (nrow(usvi_viol) > 0) {
  cat("  Violation types: "); print(table(usvi_viol$VIOLATION_TYPE_DESC))
}

# CASE_PROGRAMS
cat("\nReading CASE_PROGRAMS...\n")
prog_raw <- extract_fec("CASE_PROGRAMS.csv")
usvi_prog <- prog_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_prog, file.path(OUT_DIR, "fec_case_programs_vi.csv"))
cat(sprintf("  Saved: %d program records\n", nrow(usvi_prog)))
if (nrow(usvi_prog) > 0) {
  cat("  Programs: "); print(sort(table(usvi_prog$PROGRAM_DESC), decreasing = TRUE))
}

# CASE_LAW_SECTIONS
cat("\nReading CASE_LAW_SECTIONS...\n")
law_raw <- extract_fec("CASE_LAW_SECTIONS.csv")
usvi_law <- law_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_law, file.path(OUT_DIR, "fec_case_law_sections_vi.csv"))
cat(sprintf("  Saved: %d law section records\n", nrow(usvi_law)))

# CASE_MILESTONES
cat("\nReading CASE_MILESTONES...\n")
mile_raw <- extract_fec("CASE_MILESTONES.csv")
usvi_mile <- mile_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_mile, file.path(OUT_DIR, "fec_case_milestones_vi.csv"))
cat(sprintf("  Saved: %d milestone records\n", nrow(usvi_mile)))

# CASE_DEFENDANTS
cat("\nReading CASE_DEFENDANTS...\n")
def_raw <- extract_fec("CASE_DEFENDANTS.csv")
usvi_def <- def_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_def, file.path(OUT_DIR, "fec_case_defendants_vi.csv"))
cat(sprintf("  Saved: %d defendant records\n", nrow(usvi_def)))

# CASE_ENFORCEMENT_TYPE
cat("\nReading CASE_ENFORCEMENT_TYPE...\n")
type_raw <- extract_fec("CASE_ENFORCEMENT_TYPE.csv")
usvi_type <- type_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_type, file.path(OUT_DIR, "fec_case_enforcement_type_vi.csv"))
cat(sprintf("  Saved: %d enforcement type records\n", nrow(usvi_type)))
if (nrow(usvi_type) > 0) {
  cat("  Types:\n"); print(sort(table(usvi_type$ENFORCEMENT_TYPE_DESC), decreasing = TRUE))
}

# CASE_RELIEF_SOUGHT
cat("\nReading CASE_RELIEF_SOUGHT...\n")
relief_raw <- extract_fec("CASE_RELIEF_SOUGHT.csv")
usvi_relief <- relief_raw |> filter(ACTIVITY_ID %in% usvi_activity_ids)
write_csv(usvi_relief, file.path(OUT_DIR, "fec_case_relief_sought_vi.csv"))
cat(sprintf("  Saved: %d relief sought records\n", nrow(usvi_relief)))

# EPA_INFORMAL_ENFORCEMENT_ACTIONS
cat("\nReading EPA_INFORMAL_ENFORCEMENT_ACTIONS...\n")
existing_caa  <- tryCatch(read_csv("data/raw/echo_caa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_cwa  <- tryCatch(read_csv("data/raw/echo_cwa_vi.csv",  show_col_types = FALSE), error = function(e) NULL)
existing_rcra <- tryCatch(read_csv("data/raw/echo_rcra_vi.csv", show_col_types = FALSE), error = function(e) NULL)
all_usvi_reg <- unique(c(
  if (!is.null(existing_caa))  as.character(existing_caa$RegistryID),
  if (!is.null(existing_cwa))  as.character(existing_cwa$RegistryID),
  if (!is.null(existing_rcra)) as.character(existing_rcra$RegistryID),
  usvi_fec_registry_ids
))
all_usvi_reg <- all_usvi_reg[!is.na(all_usvi_reg) & all_usvi_reg != ""]

informal_raw <- extract_fec("EPA_INFORMAL_ENFORCEMENT_ACTIONS.csv")
usvi_informal <- informal_raw |>
  filter(REGISTRY_ID %in% all_usvi_reg | str_starts(coalesce(PGM_SYS_ID, ""), "VI"))
write_csv(usvi_informal, file.path(OUT_DIR, "fec_epa_informal_actions_vi.csv"))
cat(sprintf("  Saved: %d informal enforcement records\n", nrow(usvi_informal)))
if (nrow(usvi_informal) > 0) {
  cat("  By statute:\n"); print(table(usvi_informal$STATUTE))
  cat("  By type:\n"); print(sort(table(usvi_informal$ENF_TYPE_DESC), decreasing = TRUE))
}

# ===========================================================================
# Summary analysis
# ===========================================================================
cat("\n=== FE&C SUMMARY ===\n")

enf <- read_csv(file.path(OUT_DIR, "fec_case_enforcements_vi.csv"), show_col_types = FALSE)
fac <- read_csv(file.path(OUT_DIR, "fec_case_facilities_vi.csv"),   show_col_types = FALSE)

cat(sprintf("Total USVI enforcement activities: %d\n", nrow(enf)))
cat(sprintf("Unique case numbers: %d\n", n_distinct(enf$CASE_NUMBER)))
cat(sprintf("Unique facilities (registry IDs): %d\n", n_distinct(fac$REGISTRY_ID[!is.na(fac$REGISTRY_ID)])))
cat("\nBy activity type:\n")
print(sort(table(enf$ACTIVITY_TYPE_DESC), decreasing = TRUE))
cat("\nBy status:\n")
print(sort(table(enf$ACTIVITY_STATUS_DESC), decreasing = TRUE))
cat("\nBy lead agency:\n")
print(table(enf$LEAD))

cat("\nTotal penalty assessed (all cases):\n")
enf |>
  mutate(pen = as.numeric(TOTAL_PENALTY_ASSESSED_AMT)) |>
  summarise(
    total = sum(pen, na.rm = TRUE),
    n_with_penalty = sum(!is.na(pen) & pen > 0),
    max_penalty = max(pen, na.rm = TRUE)
  ) |> print()

cat("\nRitz-Carlton cases:\n")
ritz_ids <- fac |> filter(str_detect(FACILITY_NAME, "RITZ")) |> pull(ACTIVITY_ID) |> unique()
enf |>
  filter(ACTIVITY_ID %in% ritz_ids) |>
  select(ACTIVITY_ID, CASE_NUMBER, FISCAL_YEAR, ACTIVITY_TYPE_DESC,
         ACTIVITY_STATUS_DESC, TOTAL_PENALTY_ASSESSED_AMT, ENF_OUTCOME_DESC) |>
  arrange(FISCAL_YEAR) |> print()

cat("\nVIWAPA cases (2015+):\n")
viwapa_ids <- fac |>
  filter(str_detect(FACILITY_NAME, "WATER.*POWER|WAPA")) |>
  pull(ACTIVITY_ID) |> unique()
enf |>
  filter(ACTIVITY_ID %in% viwapa_ids, as.numeric(FISCAL_YEAR) >= 2015) |>
  select(ACTIVITY_ID, CASE_NUMBER, FISCAL_YEAR, ACTIVITY_TYPE_DESC,
         ACTIVITY_STATUS_DESC, TOTAL_PENALTY_ASSESSED_AMT, ENF_OUTCOME_DESC) |>
  arrange(FISCAL_YEAR) |> print()

cat("\nTop 15 cases by penalty:\n")
enf |>
  mutate(pen = as.numeric(TOTAL_PENALTY_ASSESSED_AMT)) |>
  filter(!is.na(pen), pen > 0) |>
  left_join(fac |> distinct(ACTIVITY_ID, FACILITY_NAME) |>
              group_by(ACTIVITY_ID) |> slice(1) |> ungroup(),
            by = "ACTIVITY_ID") |>
  select(CASE_NUMBER, FISCAL_YEAR, FACILITY_NAME, pen, ACTIVITY_STATUS_DESC,
         ACTIVITY_TYPE_DESC, ENF_OUTCOME_DESC) |>
  arrange(desc(pen)) |>
  head(15) |>
  print(width = 120)

# Clean up
file.remove(list.files(TEMP_DIR, full.names = TRUE))
cat("\nDone.\n")
