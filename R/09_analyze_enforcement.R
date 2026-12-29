# R/09_analyze_enforcement.R
# Analyze EPA enforcement history from ICIS bulk data extracts.
# Produces summary tables for use in reports and validation.
#
# Inputs:  data/raw/bulk_extracts/fec_*.csv
#          data/raw/bulk_extracts/air_*.csv
#          data/raw/bulk_extracts/npdes_*.csv
#          data/raw/bulk_extracts/sdwa_*.csv
#
# Outputs: data/processed/enforcement_summary.csv
#          data/processed/fec_cases_vi.csv
#          data/processed/caa_evaluations_vi.csv
#          data/processed/lcr_violation_detail_vi.csv
#          data/processed/npdes_informal_summary.csv
#          data/processed/coordinate_review.csv (unmatched facility review)
#
# Run after: 02_clean_echo.R

library(dplyr)
library(readr)
library(stringr)
library(tidyr)

BULK <- "data/raw/bulk_extracts"

# ===========================================================================
# 1. FE&C Enforcement Case Summary
# ===========================================================================

cat("=== 1. FE&C enforcement cases ===\n")

fac  <- read_csv(file.path(BULK, "fec_case_facilities_vi.csv"),    show_col_types = FALSE)
enf  <- read_csv(file.path(BULK, "fec_case_enforcements_vi.csv"),  show_col_types = FALSE)
conc <- read_csv(file.path(BULK, "fec_case_conclusions_vi.csv"),   show_col_types = FALSE)
prog <- read_csv(file.path(BULK, "fec_case_programs_vi.csv"),      show_col_types = FALSE)
viol <- read_csv(file.path(BULK, "fec_case_violations_vi.csv"),    show_col_types = FALSE)

cat("USVI enforcement activities:", nrow(enf), "\n")
cat("Unique case numbers:", n_distinct(enf$CASE_NUMBER), "\n")
cat("Unique facilities (registry IDs):", n_distinct(fac$REGISTRY_ID[!is.na(fac$REGISTRY_ID)]), "\n")

# Build a one-row-per-case summary with best available facility name
# (use first facility name alphabetically for multi-facility cases)
fac_primary <- fac |>
  filter(!is.na(FACILITY_NAME)) |>
  group_by(ACTIVITY_ID) |>
  arrange(FACILITY_NAME) |>
  slice(1) |>
  ungroup() |>
  select(ACTIVITY_ID, primary_facility = FACILITY_NAME,
         registry_id = REGISTRY_ID, city = CITY, state = STATE_CODE)

# Sum penalties per case across settlements (avoid double-counting)
conc_summary <- conc |>
  group_by(ACTIVITY_ID, CASE_NUMBER) |>
  summarise(
    total_fed_penalty     = sum(as.numeric(FED_PENALTY_ASSESSED_AMT), na.rm = TRUE),
    total_sep             = sum(as.numeric(SEP_AMT), na.rm = TRUE),
    total_compliance_cost = sum(as.numeric(COMPLIANCE_ACTION_COST), na.rm = TRUE),
    n_conclusions         = n(),
    primary_law           = first(PRIMARY_LAW[!is.na(PRIMARY_LAW)]),
    settlement_fy         = first(SETTLEMENT_FY[!is.na(SETTLEMENT_FY)]),
    .groups = "drop"
  )

# Programs per case
prog_per_case <- prog |>
  group_by(ACTIVITY_ID) |>
  summarise(
    programs = paste(sort(unique(PROGRAM_CODE)), collapse = ", "),
    .groups = "drop"
  )

# Combine into case-level summary
fec_cases <- enf |>
  select(ACTIVITY_ID, CASE_NUMBER, FISCAL_YEAR, ACTIVITY_TYPE_CODE, ACTIVITY_TYPE_DESC,
         ACTIVITY_STATUS_CODE, ACTIVITY_STATUS_DESC, LEAD,
         TOTAL_PENALTY_ASSESSED_AMT, ENF_OUTCOME_DESC, ENF_SUMMARY_TEXT) |>
  left_join(fac_primary, by = "ACTIVITY_ID") |>
  left_join(conc_summary |> select(-CASE_NUMBER), by = "ACTIVITY_ID") |>
  left_join(prog_per_case, by = "ACTIVITY_ID") |>
  mutate(
    # Use conclusion-level penalty when available (more detailed)
    best_fed_penalty = coalesce(total_fed_penalty, as.numeric(TOTAL_PENALTY_ASSESSED_AMT)),
    best_fed_penalty = if_else(best_fed_penalty == 0, NA_real_, best_fed_penalty)
  )

cat("\nTop 15 cases by federal penalty:\n")
fec_cases |>
  filter(!is.na(best_fed_penalty), best_fed_penalty > 0) |>
  select(CASE_NUMBER, FISCAL_YEAR, primary_facility, best_fed_penalty,
         ACTIVITY_STATUS_DESC, primary_law, ENF_OUTCOME_DESC) |>
  arrange(desc(best_fed_penalty)) |>
  head(15) |>
  print(width = 120)

cat("\nTotal penalties by program (top cases):\n")
fec_cases |>
  filter(!is.na(best_fed_penalty), best_fed_penalty > 0) |>
  group_by(primary_law) |>
  summarise(total = sum(best_fed_penalty), n = n(), .groups = "drop") |>
  arrange(desc(total)) |>
  print()

write_csv(fec_cases, "data/processed/fec_cases_vi.csv")
cat("Saved: data/processed/fec_cases_vi.csv (", nrow(fec_cases), "rows )\n")

# ===========================================================================
# 2. Ritz-Carlton and VIWAPA enforcement highlights
# ===========================================================================

cat("\n=== 2. Named facility enforcement highlights ===\n")

ritz_act_ids   <- fac |> filter(str_detect(FACILITY_NAME, "RITZ")) |> pull(ACTIVITY_ID) |> unique()
viwapa_act_ids <- fac |> filter(str_detect(FACILITY_NAME, "WATER.*POWER|WAPA")) |> pull(ACTIVITY_ID) |> unique()

cat("Ritz-Carlton enforcement history:\n")
conc |>
  filter(ACTIVITY_ID %in% ritz_act_ids) |>
  select(CASE_NUMBER, SETTLEMENT_FY, PRIMARY_LAW,
         FED_PENALTY_ASSESSED_AMT, SEP_AMT, COMPLIANCE_ACTION_COST) |>
  arrange(SETTLEMENT_FY) |>
  print()

cat("\nVIWAPA enforcement history (2015+):\n")
viwapa_enf <- enf |>
  filter(ACTIVITY_ID %in% viwapa_act_ids, as.numeric(FISCAL_YEAR) >= 2015)
conc_viwapa <- conc |>
  filter(ACTIVITY_ID %in% viwapa_act_ids) |>
  group_by(ACTIVITY_ID) |>
  summarise(total_compliance = sum(as.numeric(COMPLIANCE_ACTION_COST), na.rm = TRUE),
            primary_law = first(PRIMARY_LAW), .groups = "drop")
viwapa_enf |>
  left_join(conc_viwapa, by = "ACTIVITY_ID") |>
  select(CASE_NUMBER, FISCAL_YEAR, ACTIVITY_STATUS_DESC, ENF_OUTCOME_DESC,
         TOTAL_PENALTY_ASSESSED_AMT, total_compliance, primary_law) |>
  arrange(FISCAL_YEAR) |>
  print(width = 120)

# ===========================================================================
# 3. CAA evaluations — ECHO vs ICIS-AIR
# ===========================================================================

cat("\n=== 3. CAA evaluations ===\n")

air_fces   <- read_csv(file.path(BULK, "air_fces_pces_vi.csv"),    show_col_types = FALSE)
air_formal <- read_csv(file.path(BULK, "air_formal_actions_vi.csv"), show_col_types = FALSE)
caa_echo   <- read_csv("data/raw/echo_caa_vi.csv",                  show_col_types = FALSE)

# Evaluation summary per facility
eval_by_facility <- air_fces |>
  group_by(PGM_SYS_ID) |>
  summarise(
    n_evaluations   = n(),
    n_fce           = sum(str_starts(COMP_MONITOR_TYPE_CODE, "F"), na.rm = TRUE),
    n_pce           = sum(str_starts(COMP_MONITOR_TYPE_CODE, "P"), na.rm = TRUE),
    latest_eval     = max(ACTUAL_END_DATE, na.rm = TRUE),
    .groups = "drop"
  )

cat("ICIS-AIR evaluation summary:\n")
cat("  Total FCE/PCE records:", nrow(air_fces), "\n")
cat("  Facilities with any evaluation:", nrow(eval_by_facility), "of 126\n")
cat("  Facilities with FCE only:", sum(eval_by_facility$n_fce > 0), "\n")
cat("  Facilities with no evaluation:", 126 - nrow(eval_by_facility), "\n")
cat("\n  ECHO AIREvalCnt > 0:", sum(!is.na(caa_echo$AIREvalCnt) & caa_echo$AIREvalCnt > 0), "\n")
cat("  ECHO AIREvalCnt NA or 0:", sum(is.na(caa_echo$AIREvalCnt) | caa_echo$AIREvalCnt == 0), "\n")
cat("  Explanation: ECHO AIREvalCnt counts FCEs only, not PCEs.\n")

# Formal actions summary
cat("\nFormal CAA enforcement actions:\n")
cat("  Total records:", nrow(air_formal), "\n")
cat("  Unique facilities:", n_distinct(air_formal$PGM_SYS_ID), "\n")
penalties_air <- air_formal |>
  mutate(pen = as.numeric(PENALTY_AMOUNT)) |>
  filter(!is.na(pen), pen > 0)
cat("  With penalty > 0:", nrow(penalties_air), "\n")
cat("  Total CAA penalties from bulk:", format(sum(penalties_air$pen), big.mark = ","), "\n")

# Save evaluation table joined to ECHO facility info
caa_eval_tbl <- caa_echo |>
  select(PGM_SYS_ID = SourceID, fac_name = AIRName, fips = FacFIPSCode,
         echo_eval_cnt = AIREvalCnt, insp_5yr = Insp5yrFlag,
         compl_status = AIRComplStatus, penalties_echo = AIRPenalties) |>
  left_join(eval_by_facility, by = "PGM_SYS_ID") |>
  mutate(
    has_any_eval  = !is.na(n_evaluations),
    eval_category = case_when(
      !is.na(echo_eval_cnt) & echo_eval_cnt > 0 ~ "FCE on record (ECHO)",
      has_any_eval & n_fce == 0                  ~ "PCE only (ICIS-AIR)",
      has_any_eval & n_fce > 0                   ~ "FCE + PCE (ICIS-AIR)",
      TRUE                                        ~ "No evaluation found"
    )
  )

cat("\nEvaluation category distribution:\n")
print(table(caa_eval_tbl$eval_category))

write_csv(caa_eval_tbl, "data/processed/caa_evaluations_vi.csv")
cat("Saved: data/processed/caa_evaluations_vi.csv\n")

# ===========================================================================
# 4. LCR violation subtypes from SDWA bulk
# ===========================================================================

cat("\n=== 4. LCR violation detail ===\n")

sdwa_viol <- read_csv(file.path(BULK, "sdwa_violations_enforcement_vi.csv"),
                      show_col_types = FALSE)
ref_codes <- read_csv(file.path(BULK, "sdwa_ref_code_values.csv"),
                      show_col_types = FALSE)

# Reference code lookups
viol_code_desc <- ref_codes |>
  filter(VALUE_TYPE == "VIOLATION_CODE") |>
  select(VIOLATION_CODE = VALUE_CODE, viol_description = VALUE_DESCRIPTION)

rule_code_desc <- ref_codes |>
  filter(VALUE_TYPE == "RULE_CODE") |>
  select(RULE_CODE = VALUE_CODE, rule_description = VALUE_DESCRIPTION)

contam_code_desc <- ref_codes |>
  filter(VALUE_TYPE == "CONTAMINANT_CODE") |>
  select(CONTAMINANT_CODE = VALUE_CODE, contam_description = VALUE_DESCRIPTION)

# LCR violations (rule 350, 351, 352)
lcr_violations <- sdwa_viol |>
  mutate(
    RULE_CODE       = as.character(RULE_CODE),
    CONTAMINANT_CODE = as.character(CONTAMINANT_CODE),
    VIOLATION_CODE  = as.character(VIOLATION_CODE)
  ) |>
  filter(RULE_CODE %in% c("350", "351", "352") |
         RULE_GROUP_CODE %in% c("500", "520")) |>
  left_join(viol_code_desc,  by = "VIOLATION_CODE") |>
  left_join(rule_code_desc,  by = "RULE_CODE") |>
  left_join(contam_code_desc, by = "CONTAMINANT_CODE") |>
  mutate(
    most_recent_quarter = SUBMISSIONYEARQUARTER == max(SUBMISSIONYEARQUARTER, na.rm = TRUE)
  )

cat("LCR violation records (all history):", nrow(lcr_violations), "\n")
cat("LCR violation records (most recent quarter):",
    sum(lcr_violations$most_recent_quarter, na.rm = TRUE), "\n")

cat("\nLCR violation codes and descriptions:\n")
lcr_violations |>
  count(VIOLATION_CODE, viol_description, RULE_CODE, rule_description,
        IS_HEALTH_BASED_IND) |>
  arrange(desc(n)) |>
  print()

cat("\nLCR violations for VIWAPA systems:\n")
viwapa_pws <- c("VI0000097", "VI0000443", "VI0000554")
lcr_violations |>
  filter(PWSID %in% viwapa_pws) |>
  select(PWSID, VIOLATION_CODE, viol_description, RULE_CODE, rule_description,
         IS_HEALTH_BASED_IND, VIOLATION_STATUS, CONTAMINANT_CODE, contam_description) |>
  distinct() |>
  arrange(PWSID, RULE_CODE) |>
  print()

# Save LCR detail
write_csv(lcr_violations, "data/processed/lcr_violation_detail_vi.csv")
cat("Saved: data/processed/lcr_violation_detail_vi.csv\n")

# ===========================================================================
# 5. NPDES informal enforcement summary
# ===========================================================================

cat("\n=== 5. NPDES informal enforcement ===\n")

npdes_inf <- read_csv(file.path(BULK, "npdes_informal_enforcement_vi.csv"),
                      show_col_types = FALSE)

cat("Total informal enforcement records:", nrow(npdes_inf), "\n")
cat("By agency:\n"); print(table(npdes_inf$AGENCY))
cat("Unique facilities (NPDES_ID):", n_distinct(npdes_inf$NPDES_ID), "\n")

dated_inf <- npdes_inf |> filter(!is.na(ACHIEVED_DATE))
if (nrow(dated_inf) > 0) {
  dates <- sort(dated_inf$ACHIEVED_DATE)
  cat("Date range:", dates[1], "to", dates[length(dates)], "\n")
}

inf_summary <- npdes_inf |>
  group_by(NPDES_ID) |>
  summarise(
    n_actions    = n(),
    n_epa        = sum(AGENCY == "EPA", na.rm = TRUE),
    n_state      = sum(AGENCY == "State", na.rm = TRUE),
    action_types = paste(sort(unique(ENF_TYPE_DESC)), collapse = "; "),
    latest_action = max(ACHIEVED_DATE[!is.na(ACHIEVED_DATE)], na.rm = TRUE),
    .groups = "drop"
  )

write_csv(inf_summary, "data/processed/npdes_informal_summary.csv")
cat("Saved: data/processed/npdes_informal_summary.csv (", nrow(inf_summary), "facilities )\n")

cat("\nNote: ECHO CWPInformalEnfActCount = 0 for all facility records is a known\n")
cat("data quality limitation of the ECHO facility search endpoint. The ICIS-NPDES\n")
cat("bulk database contains", nrow(npdes_inf), "informal enforcement records for\n")
cat(n_distinct(npdes_inf$NPDES_ID), "unique USVI NPDES facilities.\n")

# ===========================================================================
# 6. Combined enforcement overview table
# ===========================================================================

cat("\n=== 6. Enforcement overview by program ===\n")

enforcement_overview <- tibble(
  program    = c("CWA (NPDES)",    "CWA (NPDES)",    "CAA",    "FE&C (all programs)"),
  source     = c("NPDES bulk",     "NPDES bulk",     "ICIS-AIR bulk", "ICIS-FE&C bulk"),
  metric     = c("Formal actions", "Informal actions", "Formal actions with penalty", "Enforcement activities"),
  n_records  = c(
    nrow(read_csv(file.path(BULK, "npdes_formal_enforcement_vi.csv"), show_col_types = FALSE)),
    nrow(npdes_inf),
    nrow(air_formal |> filter(as.numeric(PENALTY_AMOUNT) > 0, !is.na(PENALTY_AMOUNT))),
    nrow(enf)
  ),
  n_facilities = c(
    n_distinct(read_csv(file.path(BULK, "npdes_formal_enforcement_vi.csv"),
                        show_col_types = FALSE)$NPDES_ID),
    n_distinct(npdes_inf$NPDES_ID),
    n_distinct(air_formal |> filter(as.numeric(PENALTY_AMOUNT) > 0, !is.na(PENALTY_AMOUNT)) |> pull(PGM_SYS_ID)),
    n_distinct(fac$REGISTRY_ID[!is.na(fac$REGISTRY_ID)])
  )
)

print(enforcement_overview)
write_csv(enforcement_overview, "data/processed/enforcement_summary.csv")
cat("Saved: data/processed/enforcement_summary.csv\n")

cat("\nDone.\n")
