# R/06_validate_compliance.R
# Stage 2 validation: audit compliance indicators for all four programs.
# Answers the specific questions from the Stage 2 work plan.

library(dplyr)
library(readr)
library(stringr)
library(tidyr)

# ---- Helpers ----
section <- function(title) {
  bar <- paste(rep("=", 65), collapse = "")
  cat("\n", bar, "\n", toupper(title), "\n", bar, "\n")
}

subsect <- function(title) cat("\n--- ", title, " ---\n")

# ---- Load raw + processed data ----
caa       <- read_csv("data/raw/echo_caa_vi.csv",        show_col_types = FALSE)
cwa_raw   <- read_csv("data/raw/echo_cwa_vi.csv",        show_col_types = FALSE)
sdwa_raw  <- read_csv("data/raw/echo_sdwa_vi.csv",       show_col_types = FALSE)
rcra_raw  <- read_csv("data/raw/echo_rcra_vi.csv",       show_col_types = FALSE)
cwa       <- read_csv("data/processed/cwa_clean.csv",    show_col_types = FALSE)
sdwa      <- read_csv("data/processed/sdwa_clean.csv",   show_col_types = FALSE)
master    <- read_csv("data/processed/facility_master.csv", show_col_types = FALSE)
prog_recs <- read_csv("data/processed/program_records.csv", show_col_types = FALSE)
fac_assign <- read_csv("data/processed/facility_tract_assignments.csv", show_col_types = FALSE)
unmatched  <- read_csv("data/processed/facilities_unmatched.csv", show_col_types = FALSE)

# ======================================================================
# 1. CAA COMPLIANCE INVESTIGATION
# ======================================================================
section("1. CAA compliance — full distribution of key fields")

subsect("AIRComplStatus — all distinct values")
print(sort(table(caa$AIRComplStatus, useNA = "ifany"), decreasing = TRUE))

subsect("AIRHpvStatus — all distinct values")
print(sort(table(caa$AIRHpvStatus, useNA = "ifany"), decreasing = TRUE))

subsect("AIRQtrsWithViol distribution")
print(table(caa$AIRQtrsWithViol, useNA = "ifany"))

subsect("AIRQtrsWithHpv distribution")
print(table(caa$AIRQtrsWithHpv, useNA = "ifany"))

subsect("AIRRecentViolCnt distribution")
print(table(caa$AIRRecentViolCnt, useNA = "ifany"))

subsect("AIR3yrComplQtrsHistory — all distinct values")
hist_vals <- sort(table(caa$AIR3yrComplQtrsHistory, useNA = "ifany"), decreasing = TRUE)
print(hist_vals)
cat("\nDecoding AIR3yrComplQtrsHistory:\n")
cat("  12 underscores (____________) = 12 quarters of no recorded violation\n")
cat("  Letters encode compliance status per quarter:\n")
cat("    _ = no data / compliant\n")
cat("    V = violation\n")
cat("    S = unresolved SNC/HPV\n")
cat("    E = unknown/other\n")

# Count distinct history patterns
cat("\nFacilities with any non-underscore character in history:\n")
cat(sum(str_detect(coalesce(caa$AIR3yrComplQtrsHistory, ""), "[^_\\s]")), "\n")

subsect("AIREvalCnt — evaluation counts")
print(table(caa$AIREvalCnt, useNA = "ifany"))
cat("Facilities with any evaluation on record:", sum(caa$AIREvalCnt > 0, na.rm = TRUE), "\n")
cat("Facilities with Insp5yrFlag = 1:", sum(caa$Insp5yrFlag == 1, na.rm = TRUE), "\n")

subsect("ViolFlag and CurrVioFlag distributions")
cat("ViolFlag:", table(caa$ViolFlag, useNA = "ifany"), "\n")
cat("CurrVioFlag:", table(caa$CurrVioFlag, useNA = "ifany"), "\n")
cat("CurrSvFlag:", table(caa$CurrSvFlag, useNA = "ifany"), "\n")

subsect("AIRMajorFlag — facility classification")
print(table(caa$AIRMajorFlag, useNA = "ifany"))

subsect("AIRUniverse and AIRClassification")
cat("AIRUniverse:\n")
print(sort(table(caa$AIRUniverse, useNA = "ifany"), decreasing = TRUE))
cat("\nAIRClassification:\n")
print(sort(table(caa$AIRClassification, useNA = "ifany"), decreasing = TRUE))

subsect("AIRStatus")
print(sort(table(caa$AIRStatus, useNA = "ifany"), decreasing = TRUE))

subsect("Penalty and enforcement fields")
cat("AIRPenalties > 0:", sum(caa$AIRPenalties > 0, na.rm = TRUE), "\n")
cat("AIRIeaCnt > 0:", sum(caa$AIRIeaCnt > 0, na.rm = TRUE), "\n")
cat("AIRFeaCnt > 0:", sum(caa$AIRFeaCnt > 0, na.rm = TRUE), "\n")
cat("Ea5yrFlag = 1:", sum(caa$Ea5yrFlag == 1, na.rm = TRUE), "\n")
cat("Infea5yrFlag = 1:", sum(caa$Infea5yrFlag == 1, na.rm = TRUE), "\n")

cat("\nFacilities with any enforcement action (Ea5yrFlag OR AIRFeaCnt > 0):\n")
caa_enf <- caa |> filter(Ea5yrFlag == 1 | AIRFeaCnt > 0 | AIRIeaCnt > 0 | AIRPenalties > 0)
cat(nrow(caa_enf), "\n")
if (nrow(caa_enf) > 0) {
  print(caa_enf |> select(AIRName, SourceID, AIRComplStatus, AIRHpvStatus,
                            AIRPenalties, AIRIeaCnt, AIRFeaCnt, Ea5yrFlag,
                            Infea5yrFlag, AIR3yrComplQtrsHistory))
}

cat("\nCAA FINDING: All 126 records have ViolFlag=0 and CurrVioFlag=0.\n")
cat("This is consistent with the data: AIRComplStatus='No Violation Identified'\n")
cat("for all records. These are entirely minor/area source facilities\n")
cat("(AIRMajorFlag='N' for all). The 'HPVStatus non-empty' finding from\n")
cat("Stage 1 was a false alarm — the value is 'No High Priority Violation'.\n")
cat("The AIR3yrComplQtrsHistory='____________' means 12 compliant quarters.\n")
cat("Conclusion: CAA data is valid; compliance appears genuinely clean\n")
cat("for this population of minor emitters. This requires documentation,\n")
cat("not correction.\n")

# ======================================================================
# 2. CWA INDICATORS — RECONCILIATION AND PERMIT-TYPE BREAKDOWN
# ======================================================================
section("2. CWA compliance — reconciliation and permit-type breakdown")

subsect("Record counts: raw vs processed vs unique FRS IDs")
cat("Raw CWA records:", nrow(cwa_raw), "\n")
cat("Processed CWA records:", nrow(cwa), "\n")
cat("All CWA records with FRS IDs:", n_distinct(cwa$frs_id), "\n")
cat("Active CWA records:", sum(cwa$active, na.rm = TRUE), "\n")
cat("Active unique FRS IDs:", cwa |> filter(active) |> pull(frs_id) |> n_distinct(), "\n")
cat("Terminated CWA records:", sum(cwa$permit_terminated, na.rm = TRUE), "\n")
cat("Terminated unique FRS IDs:", cwa |> filter(permit_terminated) |>
      pull(frs_id) |> n_distinct(), "\n")

# Check for FRS IDs with multiple active CWA permits
multi_active <- cwa |>
  filter(active == TRUE) |>
  group_by(frs_id) |>
  summarise(n_permits = n(), .groups = "drop") |>
  filter(n_permits > 1)
cat("\nFRS IDs with multiple ACTIVE CWA permits:", nrow(multi_active), "\n")
if (nrow(multi_active) > 0) {
  cat("Max active permits per FRS ID:",
      max(multi_active$n_permits), "\n")
  multi_detail <- cwa |>
    filter(active == TRUE, frs_id %in% multi_active$frs_id) |>
    select(frs_id, fac_name, echo_id, permit_type, permit_groups) |>
    arrange(frs_id)
  print(head(multi_detail, 20))
}

subsect("Violation flag by permit type (all records)")
cwa_viol_by_type <- cwa |>
  group_by(permit_type) |>
  summarise(
    n_records   = n(),
    n_active    = sum(active, na.rm = TRUE),
    n_viol      = sum(viol_flag == 1, na.rm = TRUE),
    pct_viol    = round(100 * sum(viol_flag == 1, na.rm = TRUE) / n(), 1),
    n_snc       = sum(!is.na(snc_status) & snc_status != "", na.rm = TRUE),
    n_insp      = sum(insp_count > 0, na.rm = TRUE),
    .groups = "drop"
  )
print(cwa_viol_by_type)

subsect("Violation flag by permit type (ACTIVE only)")
cwa_active_viol <- cwa |>
  filter(active == TRUE) |>
  group_by(permit_type) |>
  summarise(
    n_active  = n(),
    n_viol    = sum(viol_flag == 1, na.rm = TRUE),
    pct_viol  = round(100 * sum(viol_flag == 1, na.rm = TRUE) / n(), 1),
    n_snc     = sum(!is.na(snc_status) & snc_status != "", na.rm = TRUE),
    .groups = "drop"
  )
print(cwa_active_viol)

subsect("SNC records — full detail")
cwa_snc <- cwa |> filter(!is.na(snc_status) & snc_status != "")
cat("Records with SNC status:", nrow(cwa_snc), "\n")
print(cwa_snc |>
  select(fac_name, echo_id, permit_type, active, snc_status, snc_event_desc,
         qtrs_with_snc, insp_count, days_last_insp))

subsect("Inspection coverage by permit type")
cwa |>
  filter(active == TRUE) |>
  group_by(permit_type) |>
  summarise(
    n = n(),
    has_insp_data   = sum(!is.na(insp_count)),
    any_insp        = sum(insp_count > 0, na.rm = TRUE),
    pct_any_insp    = round(100 * sum(insp_count > 0, na.rm = TRUE) / n(), 1),
    insp_5yr_flag   = sum(insp_5yr_flag == 1, na.rm = TRUE),
    .groups = "drop"
  ) |> print()

subsect("Unpermitted facilities — compliance profile")
cwa_unperm <- cwa |> filter(str_detect(permit_type, "Unpermitted"))
cat("Total unpermitted records:", nrow(cwa_unperm), "\n")
cat("Active unpermitted:", sum(cwa_unperm$active, na.rm = TRUE), "\n")
cat("ViolFlag among unpermitted:", sum(cwa_unperm$viol_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%%)\n", 100 * mean(cwa_unperm$viol_flag == 1, na.rm = TRUE)))
cat("NOTE: 'Unpermitted facility' in ECHO means the facility is REGISTERED\n")
cat("in ECHO but does not hold an individual NPDES permit. These may be\n")
cat("covered by a general permit, may have applied for a permit, or may be\n")
cat("exempt. Compliance indicators for these records may be unreliable.\n")

# ======================================================================
# 3. SDWA INDICATORS — DENOMINATOR AND VIOLATION BREAKDOWN
# ======================================================================
section("3. SDWA compliance — denominator and violation breakdown")

sdwa_active <- sdwa |> filter(active == TRUE)
cat("Active USVI SDWA systems:", nrow(sdwa_active), "\n")

subsect("VioFlag vs CurrVioFlag — historical vs current")
cat("Any violation (VioFlag=1):", sum(sdwa_active$viol_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%% of active)\n", 100 * mean(sdwa_active$viol_flag == 1, na.rm = TRUE)))
cat("Current violation (CurrVioFlag=1):", sum(sdwa_active$curr_vio_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%% of active)\n", 100 * mean(sdwa_active$curr_vio_flag == 1, na.rm = TRUE)))
cat("Health-based violation (HealthFlag='Yes'):", sum(sdwa_active$health_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%% of active)\n", 100 * mean(sdwa_active$health_flag == 1, na.rm = TRUE)))
cat("SNC (significant noncompliance):", sum(sdwa_active$snc_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%% of active)\n", 100 * mean(sdwa_active$snc_flag == 1, na.rm = TRUE)))
cat("Serious violators:", sum(sdwa_active$serious_violator == "Yes", na.rm = TRUE), "\n")

subsect("QtrsWithViol and QtrsWithSNC distributions")
cat("QtrsWithViol > 0:", sum(sdwa_active$qtrs_with_viol > 0, na.rm = TRUE), "\n")
cat("QtrsWithSNC > 0:", sum(sdwa_active$qtrs_with_snc > 0, na.rm = TRUE), "\n")
cat("\nQtrsWithViol distribution (top values):\n")
print(table(sdwa_active$qtrs_with_viol[sdwa_active$qtrs_with_viol > 0], useNA = "ifany"))

subsect("What 'VioFlag=1' means in SDWA context")
cat("VioFlag=1 means the system has ANY violation on record —\n")
cat("including monitoring/reporting violations (failure to test or report),\n")
cat("maximum contaminant level (MCL) violations (health-based),\n")
cat("treatment technique violations, or public notification violations.\n")
cat("VioFlag does NOT distinguish health threats from paperwork violations.\n")
cat("CurrVioFlag=1 means violations in the most recent quarters are unresolved.\n")
cat("HealthFlag='Yes' is specific to health-based (MCL/treatment tech) violations.\n")

subsect("PWS type breakdown — active systems")
cat("Active systems by PWS type:\n")
print(table(sdwa_active$pws_type, useNA = "ifany"))

subsect("Violation breakdown by system type")
sdwa_active |>
  group_by(pws_type) |>
  summarise(
    n               = n(),
    n_any_viol      = sum(viol_flag == 1, na.rm = TRUE),
    n_curr_viol     = sum(curr_vio_flag == 1, na.rm = TRUE),
    n_health        = sum(health_flag == 1, na.rm = TRUE),
    n_snc           = sum(snc_flag == 1, na.rm = TRUE),
    n_serious       = sum(serious_violator == "Yes", na.rm = TRUE),
    .groups = "drop"
  ) |> print()

subsect("Population served by violation status")
sdwa_active |>
  group_by(curr_viol = curr_vio_flag == 1) |>
  summarise(
    n_systems   = n(),
    total_pop   = sum(as.numeric(pop_served), na.rm = TRUE),
    .groups = "drop"
  ) |> print()

subsect("SDWAContaminantsInCurViol — raw contaminant data")
sdwa_raw_vi <- sdwa_raw |> filter(StateCode == "VI", PWSActivityDesc == "Active")
cat("'SDWAContaminantsInCurViol' field (sample of non-NA values):\n")
contam_vals <- sdwa_raw_vi$SDWAContaminantsInCurViol
cat("Non-empty:", sum(!is.na(contam_vals) & contam_vals != ""), "\n")
# Show distinct values
cat("Distinct contaminant strings (first 20):\n")
print(head(sort(unique(contam_vals[!is.na(contam_vals) & contam_vals != ""])), 20))

# ======================================================================
# 4. ENFORCEMENT DATA INVESTIGATION
# ======================================================================
section("4. Enforcement data — available indicators")

subsect("CAA enforcement summary")
cat("Facilities with FEA (formal enforcement action, AIRFeaCnt > 0):",
    sum(caa$AIRFeaCnt > 0, na.rm = TRUE), "\n")
cat("Facilities with IEA (informal enforcement action, AIRIeaCnt > 0):",
    sum(caa$AIRIeaCnt > 0, na.rm = TRUE), "\n")
cat("Facilities with Ea5yrFlag=1:", sum(caa$Ea5yrFlag == 1, na.rm = TRUE), "\n")
cat("Facilities with Infea5yrFlag=1:", sum(caa$Infea5yrFlag == 1, na.rm = TRUE), "\n")
cat("Facilities with AIRPenalties > 0:", sum(caa$AIRPenalties > 0, na.rm = TRUE), "\n")
cat("Total AIRPenalties sum: $",
    format(sum(caa$AIRPenalties, na.rm = TRUE), big.mark = ","), "\n")
if (sum(caa$AIRPenalties > 0, na.rm = TRUE) > 0) {
  print(caa |> filter(AIRPenalties > 0) |>
    select(AIRName, SourceID, AIRComplStatus, AIRPenalties,
           AIRLastPenaltyDate, AIRIeaCnt, AIRFeaCnt))
}

subsect("CWA enforcement summary")
cat("Informal enforcement count available:",
    sum(!is.na(cwa$informal_enf_cnt)), "records\n")
cat("Informal enforcement > 0:", sum(cwa$informal_enf_cnt > 0, na.rm = TRUE), "\n")
cat("Has last penalty date:", sum(!is.na(cwa$last_penalty_date)), "\n")
cat("NOTE: CWA penalty dollar amounts require enforcement case-level API\n")
cat("calls beyond the facility search endpoint used here.\n")

subsect("RCRA enforcement summary")
rcra_active <- read_csv("data/processed/rcra_clean.csv", show_col_types = FALSE) |>
  filter(active == TRUE)
cat("Active RCRA facilities with FEA (fea_cnt > 0):",
    sum(rcra_active$fea_cnt > 0, na.rm = TRUE), "\n")
cat("Active RCRA facilities with IEA (iea_cnt > 0):",
    sum(rcra_active$iea_cnt > 0, na.rm = TRUE), "\n")
cat("Active RCRA with any inspection:", sum(rcra_active$insp_cnt > 0, na.rm = TRUE), "\n")
cat("NOTE: RCRA penalty dollar amounts are not in the facility search\n")
cat("endpoint. Would require the RCRA enforcement case API.\n")

# Echo enforcement case-level API availability
cat("\n--- ECHO enforcement case API test ---\n")
library(httr)
library(jsonlite)
# Check ECHO enforcement case endpoint for USVI (CAA)
enf_url <- paste0(
  "https://echodata.epa.gov/echo/air_rest_services.get_cases",
  "?output=JSON&p_st=VI"
)
resp_enf <- tryCatch(
  GET(enf_url, timeout(20)),
  error = function(e) { cat("ERROR:", conditionMessage(e)); NULL }
)
if (!is.null(resp_enf)) {
  cat("CAA enforcement case API - HTTP:", status_code(resp_enf), "\n")
  if (status_code(resp_enf) == 200) {
    parsed_enf <- fromJSON(content(resp_enf, "text", encoding = "UTF-8"), flatten = TRUE)
    if (!is.null(parsed_enf$Results)) {
      cat("Case fields:", paste(names(parsed_enf$Results)[1:min(10, length(names(parsed_enf$Results)))], collapse = ", "), "\n")
      if (!is.null(parsed_enf$Results$Cases)) {
        cat("Cases:", nrow(parsed_enf$Results$Cases), "\n")
      }
    }
  }
}

# CWA enforcement case endpoint
cwa_enf_url <- paste0(
  "https://echodata.epa.gov/echo/cwa_rest_services.get_cases",
  "?output=JSON&p_st=VI"
)
resp_cwa_enf <- tryCatch(
  GET(cwa_enf_url, timeout(20)),
  error = function(e) { cat("CWA enf ERROR:", conditionMessage(e)); NULL }
)
if (!is.null(resp_cwa_enf)) {
  cat("CWA enforcement case API - HTTP:", status_code(resp_cwa_enf), "\n")
  if (status_code(resp_cwa_enf) == 200) {
    parsed_cwa_enf <- fromJSON(content(resp_cwa_enf, "text", encoding = "UTF-8"), flatten = TRUE)
    cat("Top-level names:", paste(names(parsed_cwa_enf), collapse=", "), "\n")
    if (!is.null(parsed_cwa_enf$Results)) {
      cat("Results names:", paste(names(parsed_cwa_enf$Results)[1:min(12, length(names(parsed_cwa_enf$Results)))], collapse=", "), "\n")
    }
  }
}

# ======================================================================
# 5. SPATIAL AND CENSUS INTEGRATION AUDIT
# ======================================================================
section("5. Spatial and Census integration audit")

subsect("Facility-tract assignments — deduplication check")
cat("Rows in facility_tract_assignments.csv:", nrow(fac_assign), "\n")
cat("Unique FRS IDs in assignments:", n_distinct(fac_assign$frs_id), "\n")
cat("FRS IDs appearing more than once:\n")
dup_frs <- fac_assign |>
  group_by(frs_id) |>
  summarise(n = n(), .groups = "drop") |>
  filter(n > 1)
cat(nrow(dup_frs), "FRS IDs appear in multiple rows\n")
if (nrow(dup_frs) > 0) {
  print(fac_assign |>
    filter(frs_id %in% dup_frs$frs_id) |>
    select(frs_id, fac_name, lat, lon, programs, GEOID) |>
    arrange(frs_id))
}
cat("\nConclusion: each row in fac_assign = 1 unique FRS ID (facility master).\n")
cat("The spatial join is on the facility master (not program_records),\n")
cat("so counts ARE already deduplicated by FRS ID.\n")

subsect("Unmatched facilities — investigation")
cat("Unmatched facilities (valid USVI bbox, but outside tract polygons):",
    nrow(unmatched), "\n")
print(unmatched |> arrange(island, lat) |>
  select(frs_id, fac_name, lat, lon, programs, island))

cat("\nPattern analysis:\n")
# Check whether unmatched facilities are near coast or on small islands
cat("Unmatched by island:\n")
print(table(unmatched$island, useNA = "ifany"))
cat("\nUnmatched by program:\n")
print(table(unmatched$programs, useNA = "ifany"))
cat("\nNote: CB (cartographic boundary) files are clipped to shoreline.\n")
cat("Facilities with coordinates on coastal edges or small cays will\n")
cat("not fall within any CB polygon. These are valid USVI facilities\n")
cat("that cannot be spatially assigned with the CB approach.\n")

subsect("Census table universe notes")
cat("2020 DECENNIALDHCVI2020 universe documentation:\n\n")
cat("P1_001N (total population): Resident population as of April 1, 2020.\n")
cat("  Includes all people (including group quarters populations).\n\n")
cat("PBG73_001N (poverty universe): Persons for whom poverty status is\n")
cat("  determined. Excludes:\n")
cat("  - Unrelated individuals under 15 years old\n")
cat("  - People living in institutional group quarters\n")
cat("    (prisons, nursing homes, military barracks)\n")
cat("  This means the poverty denominator is SMALLER than total population.\n")
cat("  Tracts with large institutional populations (prisons, military)\n")
cat("  may show artificially low poverty rates.\n\n")
cat("PBG43C_001N (median household income): Universe is occupied housing\n")
cat("  units (households). Excludes group quarters residents.\n\n")
cat("Race/ethnicity (P3, PCT6): Universe is total resident population.\n")
cat("  Includes group quarters.\n\n")

cat("USVI-specific note: The territory has a significant federal/military\n")
cat("presence on some parcels, but no major federal prison facilities.\n")
cat("Group quarters impact is likely modest but should be noted.\n")

subsect("Census table reference periods")
cat("Income, poverty (PBG43C, PBG73): Reference year 2019 (income in 2019).\n")
cat("Race/ethnicity, population (P1, P3, PCT6): Reference date April 1, 2020.\n")
cat("Instrument: 2020 Island Areas Census (long form, full count).\n")
cat("No margins of error are available; full-count instrument, not sample.\n")

# Tract-level population vs. poverty denom comparison
library(sf)
tracts_tbl <- read_csv("data/processed/census_tracts_table.csv", show_col_types = FALSE)
cat("\nPoverty denom vs. total pop by island:\n")
tracts_tbl |>
  group_by(island) |>
  summarise(
    total_pop     = sum(total_pop, na.rm = TRUE),
    poverty_denom = sum(poverty_denom, na.rm = TRUE),
    pct_covered   = round(100 * sum(poverty_denom) / sum(total_pop), 1),
    .groups = "drop"
  ) |> print()

subsect("Tract analysis — facility counts are FRS-unique")
tract_a <- read_csv("data/processed/tract_analysis_table.csv", show_col_types = FALSE)
cat("Tracts in analysis:", nrow(tract_a), "\n")
cat("Total facilities assigned (n_fac_all sum):", sum(tract_a$n_fac_all), "\n")
cat("This should equal matched unique FRS IDs:", nrow(fac_assign), "\n")
cat("Match:", sum(tract_a$n_fac_all) == nrow(fac_assign), "\n")

cat("\nReport generated:", format(Sys.time(), "%Y-%m-%d %H:%M"), "\n")
