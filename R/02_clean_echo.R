# R/02_clean_echo.R
# Clean raw ECHO data, resolve island assignment, build:
#   (a) facility-program records table  — one row per facility × program
#   (b) facility master table           — one row per unique facility (FRS ID)
# Saves processed CSVs to data/processed/.

library(dplyr)
library(readr)
library(tidyr)
library(stringr)

# ---- Load raw data ----

caa  <- read_csv("data/raw/echo_caa_vi.csv",  show_col_types = FALSE)
cwa  <- read_csv("data/raw/echo_cwa_vi.csv",  show_col_types = FALSE)
sdwa <- read_csv("data/raw/echo_sdwa_vi.csv", show_col_types = FALSE)
rcra <- read_csv("data/raw/echo_rcra_vi.csv", show_col_types = FALSE)

cat("Raw counts  — CAA:", nrow(caa), " CWA:", nrow(cwa),
    " SDWA:", nrow(sdwa), " RCRA:", nrow(rcra), "\n")

# ---- Island assignment helper ----
# USVI county FIPS: 78010 = St. Croix, 78020 = St. John, 78030 = St. Thomas
# FacFIPSCode / RCRACounty fields contain county name or FIPS; we map both.

assign_island <- function(fips_col, county_col = NULL) {
  island <- case_when(
    str_detect(as.character(fips_col), "^78010") ~ "St. Croix",
    str_detect(as.character(fips_col), "^78020") ~ "St. John",
    str_detect(as.character(fips_col), "^78030") ~ "St. Thomas",
    TRUE ~ NA_character_
  )
  if (!is.null(county_col)) {
    island <- case_when(
      !is.na(island) ~ island,
      str_detect(str_to_lower(as.character(county_col)), "croix")     ~ "St. Croix",
      str_detect(str_to_lower(as.character(county_col)), "st. john|st john") ~ "St. John",
      str_detect(str_to_lower(as.character(county_col)), "thomas")    ~ "St. Thomas",
      TRUE ~ island
    )
  }
  island
}

# ---- CAA cleaning ----

caa_clean <- caa |>
  mutate(
    program = "CAA",
    frs_id  = as.character(RegistryID),
    echo_id = as.character(SourceID),
    fac_name = AIRName,
    street   = AIRStreet,
    city     = AIRCity,
    state    = AIRState,
    zip      = AIRZip,
    lat      = FacLat,
    lon      = FacLong,
    island   = assign_island(FacFIPSCode, AIRCounty),
    # Active flag: AIRStatus contains status text
    active   = !str_detect(str_to_lower(coalesce(AIRStatus, "")),
                           "not operating|closed|inactive|shutdown|revoked"),
    permit_status = AIRStatus,
    major_flag    = AIRMajorFlag,
    # Compliance
    viol_flag          = as.integer(coalesce(ViolFlag, 0L)),
    curr_vio_flag      = as.integer(coalesce(CurrVioFlag, 0L)),
    curr_sv_flag       = as.integer(coalesce(CurrSvFlag, 0L)),
    qtrs_with_viol     = AIRQtrsWithViol,
    qtrs_with_hpv      = AIRQtrsWithHpv,
    compl_status       = AIRComplStatus,
    hpv_status         = AIRHpvStatus,
    compl_history_3yr  = AIR3yrComplQtrsHistory,
    recent_viol_cnt    = AIRRecentViolCnt,
    last_viol_date     = AIRLastViolDate,
    # Inspections
    eval_cnt           = AIREvalCnt,
    days_last_eval     = AIRDaysLastEval,
    last_eval_date     = AIRLastEvalDate,
    fce_cnt            = AIRFceCnt,
    insp_5yr_flag      = as.integer(coalesce(Insp5yrFlag, 0L)),
    # Enforcement
    iea_cnt            = AIRIeaCnt,
    fea_cnt            = AIRFeaCnt,
    penalties_assessed = AIRPenalties,
    last_penalty_date  = AIRLastPenaltyDate,
    ea_5yr_flag        = as.integer(coalesce(Ea5yrFlag, 0L)),
    infea_5yr_flag     = as.integer(coalesce(Infea5yrFlag, 0L)),
    # Cross-program IDs
    cwa_ids  = CWAIDs,
    rcra_ids = RCRAIDs
  ) |>
  select(program, frs_id, echo_id, fac_name, street, city, state, zip,
         lat, lon, island, active, permit_status, major_flag,
         viol_flag, curr_vio_flag, curr_sv_flag, qtrs_with_viol, qtrs_with_hpv,
         compl_status, hpv_status, compl_history_3yr, recent_viol_cnt,
         last_viol_date, eval_cnt, days_last_eval, last_eval_date, fce_cnt,
         insp_5yr_flag, iea_cnt, fea_cnt, penalties_assessed, last_penalty_date,
         ea_5yr_flag, infea_5yr_flag, cwa_ids, rcra_ids)

cat("\nCAA clean:", nrow(caa_clean), "— island NA:",
    sum(is.na(caa_clean$island)), "\n")
print(table(caa_clean$island, useNA = "ifany"))

# ---- CWA cleaning ----

cwa_clean <- cwa |>
  mutate(
    program = "CWA",
    frs_id  = as.character(RegistryID),
    echo_id = as.character(SourceID),
    fac_name = CWPName,
    street   = CWPStreet,
    city     = CWPCity,
    state    = CWPState,
    zip      = CWPZip,
    lat      = FacLat,
    lon      = FacLong,
    island   = assign_island(NA, FacStdCountyName),
    # Permit status: terminated = CWPTerminationDate present
    permit_terminated = !is.na(CWPTerminationDate),
    active            = is.na(CWPTerminationDate),
    permit_status     = coalesce(CWPPermitStatusDesc, if_else(is.na(CWPTerminationDate),
                                                             "Active", "Terminated")),
    permit_type       = CWPPermitTypeDesc,
    permit_groups     = NPDESDataGroupsDescs,
    # Compliance
    viol_flag          = as.integer(coalesce(ViolFlag, 0L)),
    cwp_viol_status    = CWPViolStatus,
    snc_status         = CWPSNCStatus,
    snc_event_desc     = CWPSNCEventDesc,
    qtrs_with_snc      = CWPQtrsWithSNC,
    # Inspections
    insp_count         = CWPInspectionCount,
    days_last_insp     = CWPDaysLastInspection,
    insp_5yr_flag      = as.integer(coalesce(Insp5yrFlag, 0L)),
    # Enforcement
    informal_enf_cnt   = CWPInformalEnfActCount,
    last_penalty_date  = CWPDateLastPenalty
  ) |>
  select(program, frs_id, echo_id, fac_name, street, city, state, zip,
         lat, lon, island, active, permit_terminated, permit_status, permit_type,
         permit_groups, viol_flag, cwp_viol_status, snc_status, snc_event_desc,
         qtrs_with_snc, insp_count, days_last_insp, insp_5yr_flag,
         informal_enf_cnt, last_penalty_date)

cat("\nCWA clean:", nrow(cwa_clean), "— active:", sum(cwa_clean$active, na.rm = TRUE),
    "terminated:", sum(cwa_clean$permit_terminated, na.rm = TRUE), "\n")
cat("Island distribution:\n")
print(table(cwa_clean$island, useNA = "ifany"))
cat("Permit type:\n")
print(table(cwa_clean$permit_type, useNA = "ifany"))

# ---- SDWA cleaning ----

sdwa_clean <- sdwa |>
  filter(StateCode == "VI") |>
  mutate(
    program   = "SDWA",
    frs_id    = as.character(RegistryID),
    echo_id   = as.character(PWSId),
    fac_name  = PWSName,
    street    = NA_character_,
    city      = CitiesServed,
    state     = StateCode,
    zip       = ZipCodesServed,
    lat       = NA_real_,
    lon       = NA_real_,
    island    = case_when(
      str_detect(str_to_lower(coalesce(CountiesServed, "")), "croix")  ~ "St. Croix",
      str_detect(str_to_lower(coalesce(CountiesServed, "")), "st. john|st john") ~ "St. John",
      str_detect(str_to_lower(coalesce(CountiesServed, "")), "thomas") ~ "St. Thomas",
      TRUE ~ NA_character_
    ),
    active         = PWSActivityDesc == "Active",
    pws_type       = PWSTypeDesc,
    pop_served     = PopulationServedCount,
    # Compliance
    viol_flag         = as.integer(coalesce(VioFlag, 0L)),
    curr_vio_flag     = as.integer(coalesce(CurrVioFlag, 0L)),
    snc_flag          = as.integer(coalesce(SNCFlag, 0L)),
    health_flag       = as.integer(coalesce(HealthFlag, "No") == "Yes"),
    qtrs_with_viol    = QtrsWithVio,
    qtrs_with_snc     = QtrsWithSNC,
    serious_violator  = SeriousViolator,
    rules_viol_3yr    = RulesVio3yr,
    # Inspections / site visits
    insp_5yr_flag     = as.integer(coalesce(Insp5yrFlag, 0L)),
    site_visits_5yr   = SiteVisits5yrAll,
    last_visit_date   = SDWDateLastVisit,
    sansurvey_5yr     = Sansurvey5yr,
    last_sansurvey    = DateLastSansurvey,
    # Enforcement
    fea_flag          = as.integer(coalesce(FeaFlag, 0L)),
    iea_flag          = as.integer(coalesce(IeaFlag, 0L))
  ) |>
  select(program, frs_id, echo_id, fac_name, street, city, state, zip,
         lat, lon, island, active, pws_type, pop_served,
         viol_flag, curr_vio_flag, snc_flag, health_flag,
         qtrs_with_viol, qtrs_with_snc, serious_violator, rules_viol_3yr,
         insp_5yr_flag, site_visits_5yr, last_visit_date,
         sansurvey_5yr, last_sansurvey, fea_flag, iea_flag)

cat("\nSDWA clean:", nrow(sdwa_clean), "— active:", sum(sdwa_clean$active, na.rm = TRUE), "\n")
cat("Island distribution:\n")
print(table(sdwa_clean$island, useNA = "ifany"))

# ---- RCRA cleaning ----

rcra_clean <- rcra |>
  mutate(
    program   = "RCRA",
    frs_id    = as.character(RegistryID),
    echo_id   = as.character(SourceID),
    fac_name  = RCRAName,
    street    = RCRAStreet,
    city      = RCRACity,
    state     = RCRAState,
    zip       = RCRAZip,
    lat       = as.numeric(FacLat),
    lon       = as.numeric(FacLong),
    island    = assign_island(FacFIPSCode, RCRACounty),
    active    = str_detect(str_to_lower(coalesce(as.character(RCRAStatus), "")), "^active"),
    permit_status = as.character(RCRAStatus),
    rcra_universe = RCRAUniverse,
    # Compliance
    viol_flag         = case_when(
      coalesce(as.character(RCRAComplStatus), "") == "No Violation Identified" ~ 0L,
      coalesce(as.character(RCRAComplStatus), "") == ""                        ~ NA_integer_,
      TRUE ~ 1L
    ),
    compl_status       = as.character(RCRAComplStatus),
    snc_flag           = as.integer(coalesce(as.character(RCRASNC) == "Yes", FALSE)),
    qtrs_with_nc       = as.numeric(RCRAQtrsWithNC),
    qtrs_with_snc      = as.numeric(RCRAQtrsWithSNC),
    viol_types         = as.character(RCRAViolationTypes),
    oldest_open_vio    = as.character(RCRAOldestOpenVioDate),
    # Inspections
    insp_cnt           = as.numeric(RCRAInspCnt),
    days_last_insp     = as.numeric(RCRADaysLastInspection),
    last_insp_date     = as.character(RCRALastInspectionDate),
    # Enforcement
    fea_cnt            = as.numeric(RCRAFeaCnt),
    iea_cnt            = as.numeric(RCRAIeaCnt),
    last_iea_date      = as.character(RCRALastIeaDate),
    # Cross-program IDs
    air_ids  = as.character(AIRIDs),
    cwa_ids  = as.character(CWAIDs)
  ) |>
  select(program, frs_id, echo_id, fac_name, street, city, state, zip,
         lat, lon, island, active, permit_status, rcra_universe,
         viol_flag, compl_status, snc_flag, qtrs_with_nc, qtrs_with_snc,
         viol_types, oldest_open_vio,
         insp_cnt, days_last_insp, last_insp_date,
         fea_cnt, iea_cnt, last_iea_date, air_ids, cwa_ids)

cat("\nRCRA clean:", nrow(rcra_clean), "— active:", sum(rcra_clean$active, na.rm = TRUE), "\n")
cat("Island distribution:\n")
print(table(rcra_clean$island, useNA = "ifany"))
cat("RCRA universe:\n")
print(table(rcra_clean$rcra_universe, useNA = "ifany"))

# ---- Build facility-program records table ----
# One row per facility × program. Shared columns only.

shared_cols <- c("program", "frs_id", "echo_id", "fac_name", "street", "city",
                 "state", "zip", "lat", "lon", "island", "active",
                 "viol_flag", "insp_5yr_flag")

# Normalize: each program df may not have all shared cols
normalize_to_shared <- function(df) {
  missing <- setdiff(shared_cols, names(df))
  for (col in missing) df[[col]] <- NA
  df |> select(all_of(shared_cols))
}

# CWA has insp_5yr_flag; CAA, SDWA also. RCRA doesn't have insp_5yr_flag.
rcra_for_shared <- rcra_clean |>
  mutate(insp_5yr_flag = as.integer(!is.na(insp_cnt) & insp_cnt > 0))

program_records <- bind_rows(
  normalize_to_shared(caa_clean),
  normalize_to_shared(cwa_clean),
  normalize_to_shared(sdwa_clean |> mutate(insp_5yr_flag = insp_5yr_flag)),
  normalize_to_shared(rcra_for_shared)
)

cat("\n=== Facility-program records table ===\n")
cat("Total rows:", nrow(program_records), "\n")
cat("By program:\n")
print(table(program_records$program))
cat("Active records:\n")
print(table(program_records$program, program_records$active, useNA = "ifany"))

# ---- Build facility master table ----
# Deduplicate by FRS ID (RegistryID). Prioritize programs with better data for
# coordinates and names (CWA and RCRA have the most reliable coordinates).
# For facilities in multiple programs, aggregate program list and union flags.

# Priority for coordinate source: CWA > RCRA > CAA > SDWA (SDWA lacks coords)
coord_priority <- c("CWA" = 1, "RCRA" = 2, "CAA" = 3, "SDWA" = 4)

program_records_ranked <- program_records |>
  mutate(coord_rank = coord_priority[program])

# Best coordinates per FRS ID
best_coords <- program_records_ranked |>
  filter(!is.na(lat) & !is.na(lon)) |>
  arrange(coord_rank) |>
  group_by(frs_id) |>
  slice(1) |>
  ungroup() |>
  select(frs_id, lat, lon, coord_source = program)

# Best name/address per FRS ID (CWA preferred)
best_identity <- program_records_ranked |>
  filter(!is.na(fac_name)) |>
  arrange(coord_rank) |>
  group_by(frs_id) |>
  slice(1) |>
  ungroup() |>
  select(frs_id, fac_name, street, city, state, zip, island,
         primary_program = program, primary_echo_id = echo_id)

# Aggregate per-FRS: programs list, combined flags
agg_flags <- program_records |>
  group_by(frs_id) |>
  summarise(
    programs           = paste(sort(unique(program)), collapse = ", "),
    n_programs         = n_distinct(program),
    any_active         = any(active, na.rm = TRUE),
    any_viol_flag      = as.integer(any(viol_flag == 1, na.rm = TRUE)),
    any_insp_5yr       = as.integer(any(insp_5yr_flag == 1, na.rm = TRUE)),
    .groups = "drop"
  )

facility_master <- best_identity |>
  left_join(best_coords, by = "frs_id") |>
  left_join(agg_flags, by = "frs_id")

cat("\n=== Facility master table ===\n")
cat("Unique facilities (by FRS ID):", nrow(facility_master), "\n")
cat("\nPrograms per facility:\n")
print(table(facility_master$n_programs))
cat("\nFacilities by program combination:\n")
print(sort(table(facility_master$programs), decreasing = TRUE))
cat("\nIsland distribution (master):\n")
print(table(facility_master$island, useNA = "ifany"))
cat("\nFacilities with coordinates:", sum(!is.na(facility_master$lat)), "\n")
cat("Facilities with no FRS ID:\n")
no_frs <- program_records |> filter(is.na(frs_id) | frs_id == "")
cat(" ", nrow(no_frs), "program records lack RegistryID\n")

# ---- Save processed files ----

cat("\n=== Saving processed data ===\n")

write_csv(caa_clean,        "data/processed/caa_clean.csv")
write_csv(cwa_clean,        "data/processed/cwa_clean.csv")
write_csv(sdwa_clean,       "data/processed/sdwa_clean.csv")
write_csv(rcra_clean,       "data/processed/rcra_clean.csv")
write_csv(program_records,  "data/processed/program_records.csv")
write_csv(facility_master,  "data/processed/facility_master.csv")

cat("  Saved: caa_clean.csv (", nrow(caa_clean), "rows )\n")
cat("  Saved: cwa_clean.csv (", nrow(cwa_clean), "rows )\n")
cat("  Saved: sdwa_clean.csv (", nrow(sdwa_clean), "rows )\n")
cat("  Saved: rcra_clean.csv (", nrow(rcra_clean), "rows )\n")
cat("  Saved: program_records.csv (", nrow(program_records), "rows )\n")
cat("  Saved: facility_master.csv (", nrow(facility_master), "rows )\n")

cat("\nDone.\n")
