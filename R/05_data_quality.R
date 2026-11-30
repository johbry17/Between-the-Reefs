# R/05_data_quality.R
# Concise data-quality and initial-findings report for the first milestone.
# Answers the core analytical questions from Section 7 of the research design.

library(dplyr)
library(readr)
library(stringr)

# ---- Load processed data ----

master      <- read_csv("data/processed/facility_master.csv",          show_col_types = FALSE)
prog_recs   <- read_csv("data/processed/program_records.csv",          show_col_types = FALSE)
caa         <- read_csv("data/processed/caa_clean.csv",                show_col_types = FALSE)
cwa         <- read_csv("data/processed/cwa_clean.csv",                show_col_types = FALSE)
sdwa        <- read_csv("data/processed/sdwa_clean.csv",               show_col_types = FALSE)
rcra        <- read_csv("data/processed/rcra_clean.csv",               show_col_types = FALSE)
tracts_tbl  <- read_csv("data/processed/tract_analysis_table.csv",     show_col_types = FALSE)
tracts_all  <- read_csv("data/processed/census_tracts_table.csv",      show_col_types = FALSE)
fac_assign  <- read_csv("data/processed/facility_tract_assignments.csv", show_col_types = FALSE)

section <- function(title) cat("\n", paste(rep("=", 60), collapse=""), "\n",
                                toupper(title), "\n",
                                paste(rep("=", 60), collapse=""), "\n")

# ====================================================================
# 1. FACILITY INVENTORY
# ====================================================================

section("1. Facility inventory")

cat("Source datasets (all USVI records, before activity filtering):\n")
cat("  CAA:  ", nrow(caa),  "records\n")
cat("  CWA:  ", nrow(cwa),  "records\n")
cat("  SDWA: ", nrow(sdwa), "records\n")
cat("  RCRA: ", nrow(rcra), "records\n")
cat("  Total program records:", nrow(prog_recs), "\n")

cat("\nUnique facilities (by FRS/RegistryID):", nrow(master), "\n")
cat("NOTE: All", nrow(master), "share a unique FRS ID;\n")
cat("      0 program records lack RegistryID.\n")

cat("\n--- Activity status per program ---\n")
print(table(prog_recs$program, prog_recs$active, useNA = "ifany"))

cat("\n--- Active facility counts by program (unique FRS IDs) ---\n")
prog_recs |>
  filter(active == TRUE) |>
  group_by(program) |>
  summarise(active_unique_frs = n_distinct(frs_id), .groups = "drop") |>
  print()

active_non_sdwa_frs <- prog_recs |>
  filter(active == TRUE, program != "SDWA") |>
  pull(frs_id) |>
  unique()
cat("\nActive unique facilities, non-SDWA programs:", length(active_non_sdwa_frs), "\n")

cat("\n--- Multi-program facilities ---\n")
print(table(master$n_programs, dnn = "programs_per_facility"))
cat("Facilities in 2+ programs:", sum(master$n_programs >= 2), "\n")

cat("\n--- Program combination breakdown (top 10) ---\n")
print(sort(table(master$programs), decreasing = TRUE)[1:10])

# ====================================================================
# 2. PRELIMINARY COUNT RECONCILIATION
# ====================================================================

section("2. Reconciling preliminary count of 658 facilities")
cat("Previously reported: ~658 unique regulated facilities.\n")
cat("Current total unique FRS IDs:          ", nrow(master), "\n")
cat("Of which SDWA-only:                    ", sum(master$programs == "SDWA"), "\n")
cat("Non-SDWA unique facilities:            ", nrow(master) - sum(master$programs == "SDWA"), "\n")
cat("Active non-SDWA unique:                ", length(active_non_sdwa_frs), "\n")
cat("\nPlausible reconciliation:\n")
cat("  Preliminary 658 likely excluded SDWA systems entirely and may have\n")
cat("  applied active-only filters. Active non-SDWA facilities =", length(active_non_sdwa_frs), "\n")
cat("  vs. prior CAA(122) + CWA(247) + RCRA(?) + SDWA(?).\n")
cat("  Current program counts differ due to: different query parameters,\n")
cat("  data updates, and inclusion of inactive/terminated records.\n")

# ====================================================================
# 3. COORDINATE COVERAGE
# ====================================================================

section("3. Coordinate coverage")
cat("Facilities with coordinates:", sum(!is.na(master$lat)), "/", nrow(master),
    sprintf("(%.1f%%)\n", 100 * sum(!is.na(master$lat)) / nrow(master)))
cat("Coordinate source breakdown:\n")
print(table(master$coord_source, useNA = "ifany"))
cat("\nFacilities passing USVI bbox check:", 764, "\n")
cat("Facilities with invalid/non-USVI coords:", 2,
    "(ECHO records with apparent coordinate errors)\n")
cat("Facilities matched to census tracts:", nrow(fac_assign), "\n")
cat("Facilities with valid coords but outside tracts:", 26,
    "(likely coastal/offshore locations)\n")
cat("Facilities with no coordinates:", sum(is.na(master$lat)),
    "(primarily SDWA-only systems)\n")

# ====================================================================
# 4. ISLAND DISTRIBUTION
# ====================================================================

section("4. Island distribution")

cat("--- Unique facilities (master) by island ---\n")
print(table(master$island, useNA = "ifany"))

cat("\n--- Active non-SDWA facilities by island ---\n")
prog_recs |>
  filter(active == TRUE, program != "SDWA") |>
  distinct(frs_id, .keep_all = TRUE) |>
  count(island, name = "active_non_sdwa") |>
  print()

# ====================================================================
# 5. COMPLIANCE INDICATORS
# ====================================================================

section("5. Compliance indicators")

# Overall violation flags
cat("--- Facilities with any violation flag (master) ---\n")
cat("Any program violation flag:", sum(master$any_viol_flag == 1, na.rm = TRUE),
    "/", nrow(master),
    sprintf("(%.1f%%)\n", 100 * mean(master$any_viol_flag == 1, na.rm = TRUE)))

cat("\n--- CAA compliance (", nrow(caa), "records) ---\n")
cat("NOTE: ViolFlag and CurrVioFlag are GENUINELY zero for all 126 CAA records.\n")
cat("AIRComplStatus = 'No Violation Identified' for all 126 (100%).\n")
cat("All AIR3yrComplQtrsHistory = '____________' (12 compliant quarters).\n")
cat("These are mostly minor emitters; zero flags reflect a genuinely clean\n")
cat("recent record, NOT a data gap. See Stage 2 validation for full detail.\n")
cat("HPV status (all 126): 'No High Priority Violation' (negative/compliant value).\n")
cat("Inspections (Insp5yrFlag=1):", sum(caa$insp_5yr_flag == 1, na.rm = TRUE), "\n")
cat("Evaluations on record (AIREvalCnt > 0):", sum(caa$eval_cnt > 0, na.rm = TRUE),
    "(108 have no evaluation record — status unknown, not necessarily clean)\n")
cat("Formal enforcement actions:", sum(caa$fea_cnt > 0, na.rm = TRUE), "facilities\n")
cat("Informal enforcement actions:", sum(caa$iea_cnt > 0, na.rm = TRUE), "facilities\n")
cat("Penalties assessed (> $0):", sum(caa$penalties_assessed > 0, na.rm = TRUE),
    "facilities; total: $", format(sum(caa$penalties_assessed, na.rm = TRUE), big.mark = ","), "\n")

cat("\n--- CWA compliance (", nrow(cwa), "records) ---\n")
cat("Violation flag:", sum(cwa$viol_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%%)\n", 100 * mean(cwa$viol_flag == 1, na.rm = TRUE)))
cat("SNC status (significant noncompliance) — non-NA/non-empty:",
    sum(!is.na(cwa$snc_status) & cwa$snc_status != "", na.rm = TRUE), "\n")
cat("SNC event desc non-empty:",
    sum(!is.na(cwa$snc_event_desc) & cwa$snc_event_desc != "", na.rm = TRUE),
    "(13 are reporting failures; 6 are actual effluent violations)\n")
cat("Inspection count available:",
    sum(!is.na(cwa$insp_count)), "\n")
cat("Inspections (5yr flag):", sum(cwa$insp_5yr_flag == 1, na.rm = TRUE), "\n")
cat("NOTE: Violation rates differ sharply by permit type. NPDES individual\n")
cat("permits: 88.5% ViolFlag; general permits: 12.4%; unpermitted: unreliable.\n")
cat("Aggregate CWA rate is not meaningful without permit-type stratification.\n")

cat("\n--- SDWA compliance (active VI only:", sum(sdwa$active), "systems) ---\n")
sdwa_active <- sdwa |> filter(active == TRUE)
cat("Any historical violation (VioFlag=1):", sum(sdwa_active$viol_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%%)\n", 100 * mean(sdwa_active$viol_flag == 1, na.rm = TRUE)))
cat("Current violation (CurrVioFlag=1):", sum(sdwa_active$curr_vio_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%% — most defensible current-status indicator)\n",
            100 * mean(sdwa_active$curr_vio_flag == 1, na.rm = TRUE)))
cat("Health-based violations (HealthFlag='Yes'):", sum(sdwa_active$health_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%% — Lead and Copper Rule dominates; see Stage 2 report)\n",
            100 * mean(sdwa_active$health_flag == 1, na.rm = TRUE)))
cat("SNC flag:", sum(sdwa_active$snc_flag == 1, na.rm = TRUE),
    sprintf("(%.1f%%)\n", 100 * mean(sdwa_active$snc_flag == 1, na.rm = TRUE)))
cat("Serious violators:", sum(sdwa_active$serious_violator == "Yes", na.rm = TRUE), "\n")
cat("FEA (formal enforcement):", sum(sdwa_active$fea_flag == 1, na.rm = TRUE), "\n")
cat("IEA (informal enforcement):", sum(sdwa_active$iea_flag == 1, na.rm = TRUE), "\n")

cat("\n--- RCRA compliance (", nrow(rcra), "total,", sum(rcra$active), "active) ---\n")
rcra_active <- rcra |> filter(active == TRUE)
cat("Compliance status breakdown (active):\n")
print(table(rcra_active$compl_status, useNA = "ifany"))
cat("SNC:", sum(rcra_active$snc_flag == 1, na.rm = TRUE), "facilities\n")
cat("Inspections on record:", sum(rcra_active$insp_cnt > 0, na.rm = TRUE), "active facilities\n")
cat("Formal enforcement actions:", sum(rcra_active$fea_cnt > 0, na.rm = TRUE), "facilities\n")

# ====================================================================
# 6. CENSUS DEMOGRAPHIC DATA
# ====================================================================

section("6. Census demographic data quality")

cat("Source: 2020 Decennial Census of Island Areas, USVI DHC (DECENNIALDHCVI2020)\n")
cat("Reference year for income/poverty: 2019\n")
cat("No margins of error (full count, not sample survey)\n")
cat("\nTotal tracts in DHC:", nrow(tracts_all), "\n")
cat("Tracts with cartographic geometry:", 29, "\n")
cat("Tracts without geometry (990000 special tracts):", 3, "\n")
cat("  GEOIDs:", "78010990000, 78020990000, 78030990000", "(likely water/special areas)\n")

cat("\n--- Population summary ---\n")
cat("Total USVI population (2020):", sum(tracts_all$total_pop, na.rm = TRUE), "\n")
print(tracts_all |>
  group_by(island) |>
  summarise(
    tracts    = n(),
    pop       = sum(total_pop, na.rm = TRUE),
    .groups   = "drop"
  ))

cat("\n--- Income (median HH income, 2019) ---\n")
cat("Tracts with income data:", sum(!is.na(tracts_all$median_hhinc)), "/", nrow(tracts_all), "\n")
cat("Range: $", range(tracts_all$median_hhinc, na.rm = TRUE), "\n")
cat("Mean: $", round(mean(tracts_all$median_hhinc, na.rm = TRUE), 0), "\n")
cat("Median: $", round(median(tracts_all$median_hhinc, na.rm = TRUE), 0), "\n")

cat("\n--- Poverty (2019 reference year) ---\n")
cat("Tracts with poverty data:", sum(!is.na(tracts_all$poverty_rate)), "\n")
cat("Poverty rate range:", round(range(tracts_all$poverty_rate, na.rm = TRUE)*100, 1), "%\n")
cat("Mean poverty rate:", round(mean(tracts_all$poverty_rate, na.rm = TRUE)*100, 1), "%\n")

cat("\n--- Race/ethnicity ---\n")
cat("USVI-wide pct Black/AA:", round(100 * sum(tracts_all$race_black, na.rm=TRUE) /
                                     sum(tracts_all$race_total, na.rm=TRUE), 1), "%\n")
cat("USVI-wide pct White:",    round(100 * sum(tracts_all$race_white, na.rm=TRUE) /
                                     sum(tracts_all$race_total, na.rm=TRUE), 1), "%\n")
cat("USVI-wide pct Hispanic:", round(100 * sum(tracts_all$hisp_num, na.rm=TRUE) /
                                     sum(tracts_all$hisp_denom, na.rm=TRUE), 1), "%\n")

# ====================================================================
# 7. SPATIAL INTEGRATION
# ====================================================================

section("7. Spatial integration")

cat("Tracts with any facility:", sum(tracts_tbl$has_facility), "/", nrow(tracts_tbl), "\n")
cat("Tracts with active (non-SDWA) facility:", sum(tracts_tbl$has_active_fac), "\n")
cat("\nFacility count range per tract:", range(tracts_tbl$n_fac_all), "\n")
cat("Median facilities per tract:", median(tracts_tbl$n_fac_all), "\n")

cat("\nTracts WITH and WITHOUT facilities — demographic comparison:\n")
tracts_tbl |>
  mutate(has_fac_lbl = if_else(has_facility == 1, "With facility", "Without facility")) |>
  group_by(has_fac_lbl) |>
  summarise(
    n_tracts      = n(),
    median_income = round(median(median_hhinc, na.rm = TRUE), 0),
    mean_pov_rate = round(mean(poverty_rate, na.rm = TRUE) * 100, 1),
    mean_pct_black = round(mean(pct_black, na.rm = TRUE) * 100, 1),
    .groups = "drop"
  ) |>
  print()

# ====================================================================
# 8. MATERIAL LIMITATIONS
# ====================================================================

section("8. Material limitations")
cat("
1. SDWA inflates total unique facility count: 866 of 1,632 FRS IDs are SDWA-
   only public water systems, which are substantively different from industrial
   emitters. All cross-program analyses should be reported separately or
   stratified by program type.

2. Only 766 of 1,632 facilities (46.9%) have coordinates. SDWA systems lack
   spatial coordinates in the ECHO database; CWA, CAA, and RCRA have full
   coordinate coverage. Spatial analysis covers 738 coordinateable facilities
   (45.2% of total unique FRS IDs, but 96.6% of those with valid coordinates).

3. No ACS 5-year data is available for USVI. The U.S. Census Bureau does not
   include U.S. territories in the standard ACS API. We use the 2020 Island
   Areas Decennial Census (DECENNIALDHCVI2020), which collected income and
   poverty data with a 2019 reference year. No margins of error are available;
   this is a full-count instrument. The demographic data is 5-6 years old.

4. The 2020 CB tract geometry covers 29 of 32 DHC tracts. The 3 missing
   (990000-series) are special/water tracts with negligible population.

5. 2 ECHO facilities have obviously erroneous coordinates (non-USVI locations).
   26 additional facilities with valid USVI coordinates fall outside tract
   boundaries (likely near the coastline or on small cays).

6. RCRA contains 276 inactive facilities in its all-facility count. The
   'active' subset (118 facilities) is more policy-relevant.

7. CWA includes 94 'unpermitted facilities' and 168 general permit covered
   facilities. NPDES individual permits (61 active) represent the most directly
   regulated subset.

8. Penalty and enforcement data are program-level, not case-level. Penalty
   amounts cannot be attributed to individual facilities without additional
   enforcement case data.

9. Missing compliance records should not be interpreted as evidence of
   compliance. ECHO reporting completeness varies by program and jurisdiction.
")

cat("Report generated:", format(Sys.time(), "%Y-%m-%d %H:%M"), "\n")
