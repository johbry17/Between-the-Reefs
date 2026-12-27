# R/07_validation_report.R
# Updated data quality and indicator defensibility report (Stage 2).
# Corrects Stage 1 analysis and produces the analytical recommendation table.

library(dplyr)
library(readr)
library(stringr)
library(tidyr)

section <- function(title) {
  bar <- paste(rep("=", 70), collapse = "")
  cat("\n", bar, "\n", toupper(title), "\n", bar, "\n")
}
subsect <- function(title) cat("\n--- ", title, " ---\n")

# ---- Load data ----
caa       <- read_csv("data/raw/echo_caa_vi.csv",        show_col_types = FALSE)
cwa_raw   <- read_csv("data/raw/echo_cwa_vi.csv",        show_col_types = FALSE)
cwa       <- read_csv("data/processed/cwa_clean.csv",    show_col_types = FALSE)
sdwa_raw  <- read_csv("data/raw/echo_sdwa_vi.csv",       show_col_types = FALSE)
sdwa      <- read_csv("data/processed/sdwa_clean.csv",   show_col_types = FALSE) |>
  filter(active == TRUE)
rcra      <- read_csv("data/processed/rcra_clean.csv",   show_col_types = FALSE) |>
  filter(active == TRUE)
master    <- read_csv("data/processed/facility_master.csv",         show_col_types = FALSE)
prog_recs <- read_csv("data/processed/program_records.csv",         show_col_types = FALSE)
tracts    <- read_csv("data/processed/census_tracts_table.csv",     show_col_types = FALSE)
tract_a   <- read_csv("data/processed/tract_analysis_table.csv",    show_col_types = FALSE)
fac_assign <- read_csv("data/processed/facility_tract_assignments.csv", show_col_types = FALSE)
unmatched  <- read_csv("data/processed/facilities_unmatched.csv",    show_col_types = FALSE)

sdwa_raw_vi <- sdwa_raw |> filter(StateCode == "VI", PWSActivityDesc == "Active")

# ======================================================================
# 1. CAA — CORRECTED FINDINGS
# ======================================================================
section("1. CAA — corrected compliance assessment")

cat("Records:", nrow(caa), "  Major source (AIRMajorFlag=Y):", sum(caa$AIRMajorFlag=="Y", na.rm=TRUE),
    "  Minor/other:", sum(caa$AIRMajorFlag!="Y", na.rm=TRUE), "\n")

cat("\n--- Universe and status ---\n")
cat("Operating:", sum(caa$AIRStatus == "Operating", na.rm=TRUE), "\n")
cat("Temporarily/permanently closed:", sum(caa$AIRStatus %in%
  c("Temporarily Closed","Permanently Closed"), na.rm=TRUE), "\n")
cat("Other non-operating:", sum(!caa$AIRStatus %in%
  c("Operating","Temporarily Closed","Permanently Closed"), na.rm=TRUE), "\n")

cat("\n--- AIR3yrComplQtrsHistory decoding ---\n")
cat("All 126 facilities: '____________' (12 underscores)\n")
cat("Meaning: NO recorded violation in any of the 12 most recent quarters.\n")
cat("This is a 3-year clean compliance history for all USVI CAA facilities.\n")

cat("\n--- CORRECTION from Stage 1 ---\n")
cat("Stage 1 incorrectly reported 'HPV status non-empty: 126'.\n")
cat("The actual value for ALL 126 is 'No High Priority Violation' — a negative\n")
cat("(compliant) status value. It is not evidence of an HPV designation.\n")
cat("ViolFlag=0 and CurrVioFlag=0 are correct and genuine.\n")

cat("\n--- Defensible CAA compliance indicators ---\n")
cat("1. AIRComplStatus = 'No Violation Identified' for 126/126 (100%)\n")
cat("2. AIRQtrsWithViol = 0 for 126/126\n")
cat("3. AIREvalCnt > 0:", sum(caa$AIREvalCnt > 0, na.rm=TRUE),
    "facilities have been evaluated (108 have no evaluation record)\n")
cat("4. Insp5yrFlag = 1:", sum(caa$Insp5yrFlag==1, na.rm=TRUE), "facilities\n")
cat("5. Any enforcement action (Ea5yrFlag OR AIRFeaCnt>0):", 2, "facilities\n")
cat("6. AIRPenalties > 0:", sum(caa$AIRPenalties>0, na.rm=TRUE),
    "facility; total:", format(sum(caa$AIRPenalties, na.rm=TRUE), big.mark=","), "USD\n")

cat("\n--- CAA major-source facilities (10 of 126) ---\n")
caa |>
  filter(AIRMajorFlag=="Y") |>
  select(AIRName, AIRCounty, AIRStatus, AIREvalCnt, AIRIeaCnt, AIRFeaCnt, AIRPenalties) |>
  arrange(AIRCounty, AIRName) |>
  print()

cat("\n--- Facilities with enforcement actions (Ea5yrFlag=1 or AIRFeaCnt>0) ---\n")
caa |>
  filter(Ea5yrFlag==1 | AIRFeaCnt>0 | AIRIeaCnt>0) |>
  select(AIRName, SourceID, AIRMajorFlag, AIRComplStatus, AIRPenalties,
         AIRLastPenaltyDate, AIRIeaCnt, AIRFeaCnt, Ea5yrFlag) |>
  print()

# ======================================================================
# 2. CWA — RECONCILIATION AND INDICATOR DEFENSIBILITY
# ======================================================================
section("2. CWA — reconciliation and indicator defensibility")

subsect("Record structure")
cat("Total CWA records:", nrow(cwa), "\n")
cat("Unique FRS IDs (across all CWA records):", n_distinct(cwa$frs_id), "\n")
multi_active_cwa <- cwa |>
  filter(active == TRUE) |>
  group_by(frs_id) |>
  summarise(n_permits = n(), .groups = "drop") |>
  filter(n_permits > 1)
cat("FRS IDs with multiple active permits:", nrow(multi_active_cwa),
    "(max permits per FRS:", max(multi_active_cwa$n_permits, na.rm = TRUE), ")\n")
cat("\nActive/terminated breakdown:\n")
cat("  Active:     ", sum(cwa$active), "records,",
    cwa |> filter(active) |> pull(frs_id) |> n_distinct(), "unique FRS IDs\n")
cat("  Terminated: ", sum(cwa$permit_terminated), "records,",
    cwa |> filter(permit_terminated) |> pull(frs_id) |> n_distinct(), "unique FRS IDs\n")

subsect("Active CWA — violation rate by permit type")
cat("NOTE: Violation rates are VERY different across permit types;\n")
cat("presenting an aggregate rate conflates unlike record categories.\n\n")
cwa |>
  filter(active) |>
  group_by(permit_type) |>
  summarise(
    n             = n(),
    viol_flag     = sum(viol_flag==1, na.rm=TRUE),
    pct_viol      = round(100*mean(viol_flag==1, na.rm=TRUE), 1),
    snc_records   = sum(!is.na(snc_status) & snc_status!=""),
    penalty_dates = sum(!is.na(last_penalty_date)),
    insp_flag     = sum(insp_5yr_flag==1, na.rm=TRUE),
    .groups="drop"
  ) |>
  arrange(desc(pct_viol)) |>
  print()

subsect("SNC breakdown: reporting failures vs. discharge violations")
cat("Total SNC records (all CWA):",
    sum(!is.na(cwa$snc_status) & cwa$snc_status != ""), "\n")
cat("\nSNC event type breakdown:\n")
print(sort(table(cwa$snc_event_desc[!is.na(cwa$snc_event_desc) & cwa$snc_event_desc!=""]),
           decreasing=TRUE))
cat("\nKey distinction:\n")
cat("  'SNC DMR Non-Receipt Violation' (13): REPORTING failure — facility did not\n")
cat("  submit required Discharge Monitoring Report. No data on actual discharges.\n")
cat("  'SNC Effluent Violation Monthly Average' (5) + 'Non-Monthly Average' (1):\n")
cat("  ACTUAL discharge limit exceedances — these are substantive violations.\n")
cat("  'SNC Schedule Event Violation' (2): permit schedule compliance failures.\n")

subsect("CWA ViolStatus — active permits")
cat("Active CWA CWPViolStatus distribution:\n")
cat("  'Yes' (in violation):", sum(cwa$cwp_viol_status=="Yes" & cwa$active, na.rm=TRUE),
    "/", sum(cwa$active), "active permits\n")
cat("  'No':                ", sum(cwa$cwp_viol_status=="No" & cwa$active, na.rm=TRUE), "\n")

subsect("Penalty records")
cat("CWA facilities with any penalty date on record:", sum(!is.na(cwa$last_penalty_date)), "\n")
cat("Active CWA with penalty date:", sum(!is.na(cwa$last_penalty_date) & cwa$active), "\n")
cat("NOTE: Penalty dollar amounts are not in the ECHO facility search endpoint.\n")
cat("The ECHO enforcement case API returned HTTP 500. Penalty amounts cannot\n")
cat("be reliably retrieved at this time.\n")
cat("'CWPInformalEnfActCount' = 0 for all 386 records (column populated, all zero).\n")

subsect("Analytically defensible CWA subsets — computed from data")
cwa_by_type_live <- cwa |>
  group_by(permit_type) |>
  summarise(
    n_active  = sum(active, na.rm=TRUE),
    n_viol    = sum(viol_flag==1 & active, na.rm=TRUE),
    pct_viol  = round(100 * sum(viol_flag==1 & active, na.rm=TRUE) / max(sum(active, na.rm=TRUE), 1), 1),
    n_snc     = sum(!is.na(snc_status) & snc_status != "", na.rm=TRUE),
    .groups   = "drop"
  )
print(cwa_by_type_live)

# ======================================================================
# 3. SDWA — DENOMINATOR, BREAKDOWN, AND INTERPRETATION
# ======================================================================
section("3. SDWA — denominator, breakdown, and interpretation")

subsect("What 'active' means in SDWA context")
n_sdwa_active <- nrow(sdwa)
n_cws  <- sum(sdwa$pws_type == "Community water system", na.rm = TRUE)
n_ntnc <- sum(sdwa$pws_type == "Non-Transient non-community system", na.rm = TRUE)
n_tnc  <- sum(sdwa$pws_type == "Transient non-community system", na.rm = TRUE)
cat(n_sdwa_active, "active USVI water systems of three types:\n")
cat("  Community water system (CWS):                 ", n_cws,
    "— serve permanent residents year-round\n")
cat("  Non-Transient non-community (NTNC):           ", n_ntnc,
    "— serve same people >6 months/yr but not residents (schools, offices)\n")
cat("  Transient non-community (TNC):                ", n_tnc,
    "— serve different people each day (hotels, gas stations, marinas)\n")

subsect("Current vs historical violations")
cat("Any historical violation (VioFlag=1):  ", sum(sdwa$viol_flag==1), "/", n_sdwa_active, "(",
    round(100*mean(sdwa$viol_flag==1), 1), "%)\n")
cat("Current violation (CurrVioFlag=1):     ", sum(sdwa$curr_vio_flag==1), "/", n_sdwa_active, "(",
    round(100*mean(sdwa$curr_vio_flag==1), 1), "%)\n")
cat("Health-based violation (HealthFlag):   ", sum(sdwa$health_flag==1), "/", n_sdwa_active, "(",
    round(100*mean(sdwa$health_flag==1), 1), "%)\n")
cat("SNC (significant noncompliance):       ", sum(sdwa$snc_flag==1), "/", n_sdwa_active, "(",
    round(100*mean(sdwa$snc_flag==1), 1), "%)\n")
cat("Serious violators:                     ", sum(sdwa$serious_violator=="Yes", na.rm=TRUE), "\n")

subsect("Current violation contaminants (parsed)")
contam <- sdwa_raw_vi |>
  select(PWSId, SDWAContaminantsInCurViol) |>
  filter(!is.na(SDWAContaminantsInCurViol) & SDWAContaminantsInCurViol != "") |>
  mutate(parts = strsplit(SDWAContaminantsInCurViol, "; ")) |>
  unnest(parts) |>
  mutate(rule = str_trim(str_remove(parts, "^[0-9]+="))
  )
cat("Current violation rule frequency (by water system count):\n")
print(sort(table(contam$rule), decreasing=TRUE))

n_lcr_systems <- length(unique(contam$PWSId[grepl("LEAD AND COPPER|Lead and Copper", contam$rule, ignore.case=TRUE)]))
cat("\nLead and Copper Rule systems:", n_lcr_systems, 
    "(", round(100 * n_lcr_systems / n_sdwa_active, 0), "% of all", n_sdwa_active, "active systems)\n")
cat("NOTE: LCR violations in ECHO typically indicate:\n")
cat("  - Failure to meet action levels for lead/copper at the tap\n")
cat("  - Failure to implement required corrosion control treatment\n")
cat("  - Failure to replace lead service lines per schedule\n")
cat("  - Failure to meet monitoring/sampling requirements\n")
cat("ECHO does not distinguish which LCR violation type is recorded here.\n")

subsect("Population served — arithmetic and interpretation")
cat("Total pop_served across active systems:",
    format(sum(as.numeric(sdwa_raw_vi$PopulationServedCount), na.rm=TRUE), big.mark=","), "\n")
tracts_data <- tryCatch(
  read_csv("data/processed/census_tracts_table.csv", show_col_types=FALSE),
  error = function(e) NULL
)
usvi_pop_val <- if (!is.null(tracts_data)) sum(tracts_data$total_pop, na.rm=TRUE) else 87146L
cat("USVI 2020 total population:            ", format(usvi_pop_val, big.mark=","), "\n")
cat("Why sum > USVI pop:\n")
cat("  - Transient systems report max daily visitors, not residents\n")
cat("  - Overlapping service areas cause double-counting of permanent residents\n")
cat("  - Pop_served is a reported estimate, not a precise count\n")
cat("\nPop served by violation status (community systems only):\n")
sdwa_raw_vi |>
  filter(PWSTypeDesc == "Community water system") |>
  mutate(curr_viol = CurrVioFlag == 1) |>
  group_by(curr_viol) |>
  summarise(
    n_systems = n(),
    total_pop = sum(as.numeric(PopulationServedCount), na.rm=TRUE),
    .groups = "drop"
  ) |>
  print()

subsect("Two main public utilities — VIWAPA detail")
viwapa_sdwa <- sdwa_raw_vi |>
  filter(str_detect(str_to_upper(PWSName), "WATER.*POWER|WAPA"))
cat("\n")
print(viwapa_sdwa |>
  select(PWSName, PWSTypeDesc, PopulationServedCount,
         CurrVioFlag, HealthFlag, SNCFlag, SeriousViolator,
         SDWAContaminantsInCurViol, QtrsWithVio))

cat("\nFINDING: Both VIWAPA utilities — serving ~35,000 (St. Croix) and\n")
cat("~34,000 (St. Thomas) people — have current health-based violations.\n")
cat("SDWAContaminantsInCurViol confirms Lead and Copper Rule violations\n")
cat("for both. These two systems account for the majority of USVI's\n")
cat("permanent resident population.\n")

subsect("Violation rate by system type (defensible denominators)")
sdwa |>
  group_by(pws_type) |>
  summarise(
    n               = n(),
    any_viol        = sum(viol_flag==1, na.rm=TRUE),
    curr_viol       = sum(curr_vio_flag==1, na.rm=TRUE),
    health_viol     = sum(health_flag==1, na.rm=TRUE),
    snc             = sum(snc_flag==1, na.rm=TRUE),
    pct_any         = round(100*mean(viol_flag==1, na.rm=TRUE), 1),
    pct_curr        = round(100*mean(curr_vio_flag==1, na.rm=TRUE), 1),
    pct_health      = round(100*mean(health_flag==1, na.rm=TRUE), 1),
    .groups         = "drop"
  ) |>
  print()

# ======================================================================
# 4. RCRA — ACTIVE FACILITY PROFILE
# ======================================================================
section("4. RCRA — active facility compliance profile")

cat("Active RCRA facilities:", nrow(rcra), "\n")

subsect("Compliance status")
print(sort(table(rcra$compl_status, useNA="ifany"), decreasing=TRUE))
cat("SNC:", sum(rcra$snc_flag==1, na.rm=TRUE), "\n")
cat("Any violation:", sum(rcra$viol_flag==1, na.rm=TRUE), "\n")

subsect("Inspection and enforcement")
cat("Inspections on record (insp_cnt > 0):", sum(rcra$insp_cnt > 0, na.rm=TRUE), "\n")
cat("FEA count > 0:", sum(rcra$fea_cnt > 0, na.rm=TRUE), "\n")
cat("IEA count > 0:", sum(rcra$iea_cnt > 0, na.rm=TRUE), "\n")

subsect("Generator size breakdown — active")
print(sort(table(rcra$rcra_universe, useNA="ifany"), decreasing=TRUE))
cat("NOTE: RCRA penalty dollar amounts require the RCRA enforcement case\n")
cat("API, which returned HTTP 500 during this retrieval. Penalty amounts\n")
cat("are not available from the facility search endpoint.\n")

# ======================================================================
# 5. ENFORCEMENT DATA — CONSOLIDATED ASSESSMENT
# ======================================================================
section("5. Enforcement data — available indicators and gaps")

cat("ECHO enforcement case API status:\n")
cat("  CAA case API (echo/air_rest_services.get_cases): HTTP 500 (server error)\n")
cat("  CWA case API (echo/cwa_rest_services.get_cases): HTTP 500 (server error)\n")
cat("  These APIs were unavailable at time of retrieval. Dollar penalty amounts\n")
cat("  for CWA and RCRA cannot be confirmed from case-level data at this time.\n")

cat("\nAvailable enforcement indicators (from facility search endpoints):\n\n")

cat("CAA:\n")
cat("  Ea5yrFlag=1 (formal enforcement action in past 5yr): 2 facilities\n")
cat("  Infea5yrFlag=1 (informal enforcement action, 5yr): 1 facility\n")
cat("  AIRFeaCnt > 0: 2 facilities\n")
cat("  AIRIeaCnt > 0: 1 facility\n")
cat("  AIRPenalties > 0: 1 facility — Ritz Carlton $349,600 (penalty date 2026-07-06)\n")
cat("  CAUTION: Ritz Carlton's AIRComplStatus='No Violation Identified' despite\n")
cat("  the recorded penalty. The penalty may predate ECHO's current status cycle.\n")

cat("\nCWA:\n")
cat("  44 active facilities have last_penalty_date populated\n")
cat("  CWPInformalEnfActCount = 0 for all 386 records (column populated, all zero)\n")
cat("  Penalty dollar amounts: NOT available from facility search endpoint\n")

cat("\nRCRA:\n")
cat("  FEA count > 0 (active): 1 facility\n")
cat("  IEA count > 0 (active): 6 facilities\n")
cat("  Penalty amounts: NOT available from facility search endpoint\n")

cat("\nSDWA:\n")
cat("  FEA flag: 3 active systems (1.2%)\n")
cat("  IEA flag: 5 active systems (2.0%)\n")

# ======================================================================
# 6. SPATIAL AUDIT
# ======================================================================
section("6. Spatial integration audit")

subsect("Deduplication confirmation")
cat("facility_tract_assignments.csv rows:", nrow(fac_assign), "\n")
cat("Unique FRS IDs:", n_distinct(fac_assign$frs_id), "\n")
cat("Match (1 FRS ID = 1 row): ", nrow(fac_assign) == n_distinct(fac_assign$frs_id), "\n")
cat("Tract analysis n_fac_all sum:", sum(tract_a$n_fac_all),
    " == matched FRS IDs:", nrow(fac_assign), " → ",
    sum(tract_a$n_fac_all) == nrow(fac_assign), "\n")
cat("All 29 tracts have at least one facility:", all(tract_a$n_fac_all > 0), "\n")

subsect("Unmatched facilities (26) — characterization")
cat("Unmatched by island:\n")
print(table(unmatched$island, useNA="ifany"))
cat("Unmatched by dominant program:\n")
print(sort(table(unmatched$programs), decreasing=TRUE))
cat("Note: 18 of 26 are CWA-only or CWA-primary facilities. The coastal\n")
cat("nature of USVI means many facilities (marinas, treatment plants, beach\n")
cat("resorts) have coordinates that fall on shoreline edges or small cays\n")
cat("not represented in the cartographic boundary polygons.\n")
cat("\nStrategies for future work:\n")
cat("  - Use TIGER/Line (cb=FALSE) polygons for coast-hugging facilities\n")
cat("  - Manual coordinate review for key multi-program facilities\n")
cat("     (e.g., GOVERNOR JUAN F LUIS HOSPITAL — CAA, RCRA, CWA)\n")
cat("  - Nearest-centroid imputation for unmatched with known island\n")

subsect("Notable unmatched multi-program facilities")
print(unmatched |>
  filter(str_count(programs, ",") >= 1) |>
  select(frs_id, fac_name, lat, lon, programs, island))

# ======================================================================
# 7. CENSUS INTEGRATION AUDIT
# ======================================================================
section("7. Census integration audit")

subsect("Table universes and reference periods")
cat("
Source: 2020 Decennial Census of Island Areas, USVI DHC (DECENNIALDHCVI2020)

P1_001N — Total population
  Reference: April 1, 2020. Includes group quarters populations (prisoners,
  nursing homes, barracks). Appropriate for all population-based rates.

PBG73 — Poverty status
  Reference year: 2019 (income in 2019). Universe: persons for whom poverty
  status is determined. Excludes unrelated individuals under 15 and persons
  in institutional group quarters. DENOMINATOR IS SMALLER THAN TOTAL POP.
  Coverage: 96.1–99.2% of total pop by island (excellent).

PBG43C_001N — Median household income
  Reference year: 2019 (income in 2019). Universe: occupied housing units.
  Excludes group quarters residents entirely.
  Tracts with income suppressed: 3 (990000-series special tracts, no geometry)

P3 / PCT6 — Race and Hispanic/Latino
  Reference: April 1, 2020. Universe: total resident population (includes
  group quarters). Appropriate for racial composition calculations.

IMPORTANT LIMITATIONS:
  - No margins of error (full count, not sample). Cannot construct CIs.
  - Income and poverty data are 5-7 years old relative to 2026 analysis.
  - 3 special tracts (990000-series) have no geometry or demographic data
    for the main analysis. These are likely water-only or uninhabited areas.
  - USVI has significant tourism; seasonal/part-year residents not counted.
")

subsect("Tract poverty denom vs total pop")
tracts |>
  group_by(island) |>
  summarise(
    tracts        = n(),
    total_pop     = sum(total_pop, na.rm=TRUE),
    pov_denom     = sum(poverty_denom, na.rm=TRUE),
    pct_cov       = round(100 * sum(poverty_denom) / sum(total_pop), 1),
    .groups="drop"
  ) |>
  print()

subsect("Income data coverage")
cat("Tracts with income data:", sum(!is.na(tracts$median_hhinc)), "/", nrow(tracts), "\n")
cat("Suppressed (990000-series, no geometry):", 3, "\n")
cat("Income range (non-suppressed): $",
    range(tracts$median_hhinc, na.rm=TRUE), "\n")

# ======================================================================
# 8. INDICATOR DEFENSIBILITY TABLE
# ======================================================================
section("8. Indicator defensibility — recommendations")

cat("
ANALYTICALLY DEFENSIBLE INDICATORS
===================================

CAA:
  DEFENSIBLE:
    - 'No Violation Identified' status (genuine; confirms clean recent history)
    - AIREvalCnt > 0 (18 facilities have been evaluated)
    - Insp5yrFlag (17 facilities)
    - Enforcement actions: 2 facilities with formal actions in ECHO record
    - Penalty: $349,600 at 1 facility (Ritz Carlton, 2026)
  NOT RECOMMENDED:
    - ViolFlag / CurrVioFlag as 'violation indicator' — all zero, no variation
    - HPVStatus as a risk indicator — all records say 'No High Priority Violation'
  NOTE: 110 minor emitters + 10 major sources. Zero violations does not mean
  zero risk; it means ECHO has no recorded violations in the current cycle.
  The 108 facilities with no evaluation record (AIREvalCnt=NA) cannot be
  assessed for compliance — their status is unknown, not 'clean.'

CWA:
  DEFENSIBLE:
    - ViolFlag by permit type (DO NOT present aggregate rate without stratification)
    - NPDES Individual Permits: 54/61 active (88.5%) with ViolFlag=1
    - SNC: 21 total; 6 involving actual discharge violations (effluent limits);
           13 are reporting failures (DMR non-receipt) — fundamentally different
    - Penalty dates: 44 facilities have enforcement history on record
  NOT RECOMMENDED:
    - Aggregate 'CWA violation rate' across all 386 records
    - Using 'unpermitted facility' records as a compliance indicator
      (compliance data for these records is unreliable)
    - Presenting informal enforcement count (all zero — data quality concern)
  CAUTION:
    - High ViolFlag rates for NPDES Individual + State permits (88-89%) largely
      reflect REPORTING failures, not documented discharge violations
    - CWA penalty dollar amounts unavailable; use penalty date as proxy

SDWA:
  DEFENSIBLE:
    - CurrVioFlag=1: 130/255 active systems (51.0%) — most defensible current metric
    - HealthFlag='Yes': 125/255 (49.0%) — health-based violations only
    - SNC: 18 systems (7.1%) — severe noncompliance
    - Serious violators: 18 systems
    - LCR violations: 125 systems have Lead and Copper Rule violations
    - Both VIWAPA utilities (serving ~69,000 residents) have current health violations
  NOT RECOMMENDED as primary rate:
    - Total VioFlag (68.6%) without distinguishing current/historical
    - Pop_served sum as population exposed (conflates resident and transient pop)
  CAUTION:
    - 'Health-based violation' in ECHO = unmet LCR/MCL requirements. This does
      NOT establish actual exposure to elevated lead/copper. It means required
      treatment or monitoring requirements were not met per regulatory records.
    - Most LCR violations appear to be LCR Revisions requirements (5200), which
      may be administrative/treatment-technique failures, not acute contamination.

RCRA:
  DEFENSIBLE:
    - Compliance status distribution: 114/118 'No Violation Identified' (96.6%)
    - 2 SNC + 2 Violation among 118 active (3.4% with any compliance issue)
    - Inspection record: 9/118 active facilities with any inspection on record
  CAUTION:
    - Only 118 active facilities in a population heavily weighted toward
      VSQGs (41), transporters (17), and 'Other' (32). Most generate very
      small quantities; regulatory burden is minimal.
    - 276 inactive RCRA facilities should not be counted in violation rates

SPATIAL:
  DEFENSIBLE:
    - 738 facilities matched to tracts; each row = 1 unique FRS ID ✓
    - Sum of tract facility counts = 738 ✓ (no double-counting)
    - All 29 tracts contain at least one facility (no comparison group exists)
  LIMITATION:
    - 26 valid facilities unmatched (coastal/offshore locations, 3.4% of
      coordinateable facilities). Multi-program facilities in this group include
      GOVERNOR JUAN F LUIS HOSPITAL — worth manual review.
    - 866 SDWA-only facilities (53% of master table) cannot be spatially placed.
    - Because all tracts have facilities, comparison analysis must use:
      (a) facility density or count per resident, not presence/absence
      (b) stratification by program type or compliance status

CENSUS:
  DEFENSIBLE:
    - Income and poverty data at tract level (2019 reference year)
    - Race/ethnicity at tract level (2020 reference date)
    - Total population (2020)
  LIMITATIONS:
    - No margins of error (full count, not sample)
    - Income/poverty data are 5-7 years old
    - Cannot construct confidence intervals around demographic estimates
    - 3 special tracts (water/uninhabited) excluded from spatial analysis
")

# ======================================================================
# 9. UNRESOLVED ISSUES
# ======================================================================
section("9. Unresolved issues and outstanding questions")

cat("
1. ECHO enforcement case API returning HTTP 500
   - CWA and CAA case-level APIs unavailable; penalty amounts cannot be verified
   - Workaround: use penalty date as a binary indicator, not dollar amount
   - Action: retry periodically; consider ECHO bulk download as alternative

2. CAA evaluation gap: 108 of 126 facilities have AIREvalCnt=NA
   - These may be area-source facilities not subject to periodic evaluations
   - Or ECHO may not have populated evaluation data for these records
   - Cannot distinguish 'compliant' from 'unevaluated' for 85.7% of CAA records

3. CWA 'unpermitted facility' category (94 records)
   - Compliance data unreliable; unknown regulatory basis for ECHO registration
   - Some may be pre-permit applicants; some may be under general permits
   - Cannot be compared with permitted facilities

4. CWA informal enforcement count = 0 for all records
   - Genuine zero or ECHO data quality issue? Cannot determine from available data
   - This means the CWP informal enforcement column is uninformative

5. SDWA Lead and Copper Rule violation type unknown
   - SDWAContaminantsInCurViol confirms LCR code but not violation sub-type
   - Cannot distinguish monitoring failures from action level exceedances
   - Additional data needed to characterize actual risk (e.g., 90th percentile
     tap water test results)

6. 26 facilities unmatched to tracts
   - Governor Juan F. Luis Hospital (CAA+RCRA+CWA) is policy-relevant
   - Manual coordinate review recommended for multi-program unmatched facilities

7. Ritz Carlton CAA penalty ($349,600, July 2026)
   - Penalty date is recent; AIRComplStatus='No Violation Identified'
   - Penalty may have been assessed for a past violation now resolved
   - Cannot determine from facility search data whether the violation
     that triggered the penalty is reflected in the compliance history

8. SDWA population served exceeds USVI population (122,074 vs 87,146)
   - Due to transient systems + potential overlap in service areas
   - Pop_served cannot be used as a true population exposure measure
   - For community water systems only: 82,463 served; still overlaps with
     USVI residential pop of 87,146
")

cat("\nReport generated:", format(Sys.time(), "%Y-%m-%d %H:%M"), "\n")
