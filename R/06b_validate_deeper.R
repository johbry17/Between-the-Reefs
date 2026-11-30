# R/06b_validate_deeper.R
# Deeper probes on specific open questions from Stage 2 validation.

library(dplyr)
library(readr)
library(stringr)
library(echor)
library(httr)
library(jsonlite)

cwa_raw <- read_csv("data/raw/echo_cwa_vi.csv",   show_col_types = FALSE)
cwa     <- read_csv("data/processed/cwa_clean.csv", show_col_types = FALSE)
sdwa    <- read_csv("data/processed/sdwa_clean.csv", show_col_types = FALSE)
caa     <- read_csv("data/raw/echo_caa_vi.csv",    show_col_types = FALSE)

section <- function(t) cat("\n", paste(rep("=", 60), collapse=""), "\n",
                           toupper(t), "\n", paste(rep("=", 60), collapse=""), "\n")

# ======================================================================
# 1. CWA informal enforcement column — is it genuinely zero?
# ======================================================================
section("CWA informal enforcement column audit")

# Column 115 should be CWPInformalEnfActCount
# Check if the column exists and what values it has
cat("CWP informal_enf_cnt column type:", class(cwa$informal_enf_cnt), "\n")
cat("All values: min=", min(cwa$informal_enf_cnt, na.rm=TRUE),
    "max=", max(cwa$informal_enf_cnt, na.rm=TRUE),
    "NA:", sum(is.na(cwa$informal_enf_cnt)), "\n")
cat("Distribution:\n")
print(table(cwa$informal_enf_cnt, useNA="ifany"))

# Also check raw columns
cat("\nRaw CWA column 'CWPInformalEnfActCount' exists:",
    "CWPInformalEnfActCount" %in% names(cwa_raw), "\n")
# The column may have a different name after the merge
raw_cols <- names(cwa_raw)[grepl("Informal|informal|enf", names(cwa_raw), ignore.case=TRUE)]
cat("Informal-related columns in raw CWA:", paste(raw_cols, collapse=", "), "\n")

# 44 facilities have penalty dates — how many have penalties in NNCR data?
cat("\nCWA facilities with last_penalty_date populated:", sum(!is.na(cwa$last_penalty_date)), "\n")
# Show the ones with penalty dates
cwa_with_pen <- cwa |> filter(!is.na(last_penalty_date)) |>
  select(fac_name, echo_id, permit_type, active, viol_flag, snc_status,
         last_penalty_date, insp_count, days_last_insp)
cat("Sample CWA facilities with penalty dates (active ones):\n")
print(cwa_with_pen |> filter(active) |> head(15))

# ======================================================================
# 2. CWA NNCR — try echor NNCR functions for violation detail
# ======================================================================
section("echor NNCR — NPDES noncompliance report")

cat("Checking available NNCR quarters...\n")
quarters <- tryCatch(echoNNCRGetQuarters(), error=function(e) {
  cat("NNCR quarters error:", conditionMessage(e), "\n"); NULL
})
if (!is.null(quarters)) {
  cat("Available fiscal quarters:\n")
  print(head(quarters, 8))
}

# Search NNCR for USVI
cat("\nSearching NNCR for USVI...\n")
nncr_search <- tryCatch(
  echoNNCRGetSearch(p_st="VI"),
  error=function(e) { cat("NNCR search error:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(nncr_search)) {
  cat("NNCR search rows:", nrow(nncr_search), "\n")
  cat("Columns:", paste(names(nncr_search), collapse=", "), "\n")
}

# ======================================================================
# 3. SDWA population served arithmetic check
# ======================================================================
section("SDWA population served — arithmetic check")

sdwa_active <- sdwa |> filter(active == TRUE)
cat("Active systems:", nrow(sdwa_active), "\n")
cat("pop_served class:", class(sdwa_active$pop_served), "\n")
cat("pop_served NA:", sum(is.na(sdwa_active$pop_served)), "\n")
cat("pop_served = 0:", sum(as.numeric(sdwa_active$pop_served) == 0, na.rm=TRUE), "\n")

sdwa_active <- sdwa_active |>
  mutate(pop_served_n = as.numeric(pop_served))

cat("\nTotal pop_served (all active systems):",
    format(sum(sdwa_active$pop_served_n, na.rm=TRUE), big.mark=","), "\n")
cat("USVI 2020 total population: 87,146\n")
cat("\nExplanation: SDWA pop_served sums across all system types including\n")
cat("transient non-community systems (hotels, restaurants, etc.) that\n")
cat("report maximum daily customers/visitors, not residents. Double-\n")
cat("counting of permanent residents across overlapping systems is also\n")
cat("possible. Pop_served is not equivalent to permanent population served.\n")

cat("\nPop served by system type:\n")
sdwa_active |>
  group_by(pws_type) |>
  summarise(
    n_systems     = n(),
    total_pop_srv = sum(pop_served_n, na.rm=TRUE),
    median_pop    = median(pop_served_n, na.rm=TRUE),
    .groups = "drop"
  ) |> print()

cat("\nCommunity water systems — largest by pop served:\n")
sdwa_active |>
  filter(pws_type == "Community water system") |>
  arrange(desc(pop_served_n)) |>
  select(fac_name, island, pop_served_n, curr_vio_flag, health_flag) |>
  head(10) |>
  print()

# ======================================================================
# 4. CAA major facilities — identify the 10
# ======================================================================
section("CAA major-source facilities")

caa_major <- caa |> filter(AIRMajorFlag == "Y") |>
  select(AIRName, SourceID, AIRCity, AIRCounty, AIRUniverse,
         AIRComplStatus, AIREvalCnt, AIRIeaCnt, AIRFeaCnt,
         AIRPenalties, Insp5yrFlag, AIRStatus, CWAIDs, RCRAIDs)
cat("Major CAA facilities (AIRMajorFlag='Y'):", nrow(caa_major), "\n")
print(caa_major)

# ======================================================================
# 5. CWA SNC event descriptions — full distribution
# ======================================================================
section("CWA SNC event descriptions — full distribution")

cwa_all <- bind_rows(
  cwa |> select(fac_name, echo_id, permit_type, active, viol_flag,
                snc_status, snc_event_desc, qtrs_with_snc)
)
cat("SNC status distribution (all CWA):\n")
print(table(cwa_all$snc_status[!is.na(cwa_all$snc_status) & cwa_all$snc_status != ""],
            useNA = "ifany"))
cat("\nSNC event description distribution:\n")
print(table(cwa_all$snc_event_desc[!is.na(cwa_all$snc_event_desc) & cwa_all$snc_event_desc != ""],
            useNA = "ifany"))

# ======================================================================
# 6. CWA ViolStatus distribution
# ======================================================================
section("CWA CWPViolStatus — full distribution")
cat("Active CWA CWP viol status distribution:\n")
print(table(cwa$cwp_viol_status[cwa$active], useNA="ifany"))

# ======================================================================
# 7. SDWA current violation contaminant breakdown
# ======================================================================
section("SDWA contaminant breakdown — parsed")

sdwa_raw_vi <- read_csv("data/raw/echo_sdwa_vi.csv", show_col_types=FALSE) |>
  filter(StateCode == "VI", PWSActivityDesc == "Active")

# Parse contaminant strings
contam_data <- sdwa_raw_vi |>
  select(PWSId, PWSName, PWSTypeDesc, SDWAContaminantsInCurViol) |>
  filter(!is.na(SDWAContaminantsInCurViol) & SDWAContaminantsInCurViol != "") |>
  mutate(contam_parts = strsplit(SDWAContaminantsInCurViol, "; ")) |>
  tidyr::unnest(contam_parts) |>
  mutate(
    rule_code = str_extract(contam_parts, "^[0-9]+"),
    rule_desc = str_trim(str_remove(contam_parts, "^[0-9]+="))
  )

cat("Current violation contaminant rule frequency:\n")
rule_freq <- sort(table(contam_data$rule_desc), decreasing=TRUE)
print(rule_freq)

cat("\nSystems with Lead/Copper Rule violations in current violations:\n")
lcr_systems <- contam_data |>
  filter(str_detect(rule_desc, "LEAD AND COPPER|Lead and Copper")) |>
  pull(PWSId) |>
  unique()
cat(length(lcr_systems), "systems\n")

# ======================================================================
# 8. Verify CWA FacLong is populated (check raw column name)
# ======================================================================
section("CWA FacLong column check in raw data")
cat("CWA raw column 'FacLong':", "FacLong" %in% names(cwa_raw), "\n")
cat("CWA raw FacLong non-NA:", sum(!is.na(cwa_raw$FacLong)), "/", nrow(cwa_raw), "\n")
cat("CWA raw FacLat range:", range(cwa_raw$FacLat, na.rm=TRUE), "\n")
cat("CWA raw FacLong range:", range(cwa_raw$FacLong, na.rm=TRUE), "\n")

cat("\nReport generated:", format(Sys.time(), "%Y-%m-%d %H:%M"), "\n")
