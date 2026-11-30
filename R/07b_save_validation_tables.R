# R/07b_save_validation_tables.R
# Save compact validation tables as CSVs for downstream use in reports.

library(dplyr)
library(readr)
library(stringr)
library(tidyr)

caa     <- read_csv("data/raw/echo_caa_vi.csv",        show_col_types=FALSE)
cwa_raw <- read_csv("data/raw/echo_cwa_vi.csv",        show_col_types=FALSE)
cwa     <- read_csv("data/processed/cwa_clean.csv",    show_col_types=FALSE)
sdwa    <- read_csv("data/processed/sdwa_clean.csv",   show_col_types=FALSE)
sdwa_raw <- read_csv("data/raw/echo_sdwa_vi.csv",      show_col_types=FALSE)
rcra    <- read_csv("data/processed/rcra_clean.csv",   show_col_types=FALSE)

# ---- Table 1: CAA facility summary ----
caa_summary <- caa |>
  transmute(
    source_id      = SourceID,
    frs_id         = RegistryID,
    fac_name       = AIRName,
    island         = case_when(
      str_detect(FacFIPSCode, "^78030") ~ "St. Thomas",
      str_detect(FacFIPSCode, "^78010") ~ "St. Croix",
      str_detect(FacFIPSCode, "^78020") ~ "St. John",
      TRUE ~ NA_character_
    ),
    status         = AIRStatus,
    major_flag     = AIRMajorFlag,
    universe       = AIRUniverse,
    compl_status   = AIRComplStatus,
    hpv_status     = AIRHpvStatus,
    eval_cnt       = AIREvalCnt,
    insp_5yr_flag  = Insp5yrFlag,
    fea_cnt        = AIRFeaCnt,
    iea_cnt        = AIRIeaCnt,
    penalties      = AIRPenalties,
    penalty_date   = AIRLastPenaltyDate,
    ea_5yr_flag    = Ea5yrFlag,
    compl_history  = AIR3yrComplQtrsHistory
  )
write_csv(caa_summary, "data/processed/validation_caa_summary.csv")

# ---- Table 2: CWA compliance by permit type ----
cwa_by_type <- cwa |>
  group_by(permit_type) |>
  summarise(
    n_all         = n(),
    n_active      = sum(active, na.rm=TRUE),
    n_terminated  = sum(permit_terminated, na.rm=TRUE),
    n_viol_all    = sum(viol_flag==1, na.rm=TRUE),
    n_viol_active = sum(viol_flag==1 & active, na.rm=TRUE),
    pct_viol_active = round(100 * sum(viol_flag==1 & active) /
                              max(sum(active), 1), 1),
    n_snc         = sum(!is.na(snc_status) & snc_status!=""),
    n_penalty_dates = sum(!is.na(last_penalty_date)),
    n_insp_5yr    = sum(insp_5yr_flag==1, na.rm=TRUE),
    .groups = "drop"
  )
write_csv(cwa_by_type, "data/processed/validation_cwa_by_type.csv")

# ---- Table 3: CWA SNC detail ----
cwa_snc <- cwa |>
  filter(!is.na(snc_status) & snc_status != "") |>
  select(fac_name, echo_id, island, permit_type, active, snc_status,
         snc_event_desc, qtrs_with_snc, insp_count, days_last_insp,
         last_penalty_date)
write_csv(cwa_snc, "data/processed/validation_cwa_snc_detail.csv")

# ---- Table 4: SDWA compliance by system type ----
sdwa_active <- sdwa |> filter(active==TRUE)
sdwa_by_type <- sdwa_active |>
  group_by(pws_type) |>
  summarise(
    n               = n(),
    any_viol        = sum(viol_flag==1, na.rm=TRUE),
    pct_any         = round(100*mean(viol_flag==1, na.rm=TRUE), 1),
    curr_viol       = sum(curr_vio_flag==1, na.rm=TRUE),
    pct_curr        = round(100*mean(curr_vio_flag==1, na.rm=TRUE), 1),
    health_viol     = sum(health_flag==1, na.rm=TRUE),
    pct_health      = round(100*mean(health_flag==1, na.rm=TRUE), 1),
    snc             = sum(snc_flag==1, na.rm=TRUE),
    serious         = sum(serious_violator=="Yes", na.rm=TRUE),
    fea             = sum(fea_flag==1, na.rm=TRUE),
    iea             = sum(iea_flag==1, na.rm=TRUE),
    .groups="drop"
  )
write_csv(sdwa_by_type, "data/processed/validation_sdwa_by_type.csv")

# ---- Table 5: SDWA contaminant frequencies ----
sdwa_raw_vi <- sdwa_raw |> filter(StateCode=="VI", PWSActivityDesc=="Active")
contam_tbl <- sdwa_raw_vi |>
  select(PWSId, PWSName, PWSTypeDesc, SDWAContaminantsInCurViol) |>
  filter(!is.na(SDWAContaminantsInCurViol) & SDWAContaminantsInCurViol!="") |>
  mutate(parts = strsplit(SDWAContaminantsInCurViol, "; ")) |>
  unnest(parts) |>
  mutate(
    rule_code = str_extract(parts, "^[0-9]+"),
    rule_desc = str_trim(str_remove(parts, "^[0-9]+="))
  ) |>
  group_by(rule_code, rule_desc) |>
  summarise(n_systems = n_distinct(PWSId), .groups="drop") |>
  arrange(desc(n_systems))
write_csv(contam_tbl, "data/processed/validation_sdwa_contaminants.csv")

# ---- Table 6: RCRA active compliance ----
rcra_active_summary <- rcra |>
  filter(active==TRUE) |>
  group_by(rcra_universe, compl_status) |>
  summarise(
    n           = n(),
    snc         = sum(snc_flag==1, na.rm=TRUE),
    any_insp    = sum(insp_cnt>0, na.rm=TRUE),
    any_fea     = sum(fea_cnt>0, na.rm=TRUE),
    any_iea     = sum(iea_cnt>0, na.rm=TRUE),
    .groups="drop"
  )
write_csv(rcra_active_summary, "data/processed/validation_rcra_active.csv")

cat("Saved 6 validation tables to data/processed/validation_*.csv\n")
cat("Files:\n")
cat("  validation_caa_summary.csv\n")
cat("  validation_cwa_by_type.csv\n")
cat("  validation_cwa_snc_detail.csv\n")
cat("  validation_sdwa_by_type.csv\n")
cat("  validation_sdwa_contaminants.csv\n")
cat("  validation_rcra_active.csv\n")
