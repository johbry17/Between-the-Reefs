# R/01_retrieve_echo.R
# Retrieve EPA ECHO facility data for all four regulatory programs in the USVI.
# Saves raw data to data/raw/. Run once; re-run to refresh.

library(echor)
library(dplyr)
library(readr)
library(httr)
library(jsonlite)

# ---- Helpers ----

save_raw <- function(df, name) {
  path <- file.path("data", "raw", paste0(name, ".csv"))
  write_csv(df, path)
  cat("  Saved:", path, "(", nrow(df), "rows,", ncol(df), "cols )\n")
  invisible(df)
}

echo_get <- function(label, expr) {
  cat("\nRetrieving:", label, "...\n")
  result <- tryCatch(
    expr,
    error = function(e) {
      cat("  ERROR:", conditionMessage(e), "\n")
      NULL
    }
  )
  if (!is.null(result)) cat("  Received:", nrow(result), "rows\n")
  result
}

# ---- CAA: Clean Air Act ----
# Default echoAirGetFacilityInfo returns only 7 columns (no coords, no FRS ID).
# Request a comprehensive column set via qcolumns.
#
# CAA column IDs (from echoAirGetMeta):
#   Basic identity : 1 (AIRName), 2 (SourceID), 3 (AIRStreet), 4 (AIRCity),
#                    5 (AIRState), 7 (AIRZip), 8 (RegistryID), 9 (AIRCounty),
#                    14 (FacFIPSCode)
#   Coordinates    : 25 (FacLat), 26 (FacLong)
#   Permit/status  : 29 (AIRStatus), 30 (AIRUniverse), 31 (AIRClassification),
#                    105 (AIRMajorFlag)
#   Cross-program  : 38 (CWAIDs), 39 (RCRAIDs)
#   Compliance     : 46 (AIRComplStatus), 47 (AIRHpvStatus), 49 (AIRQtrsWithHPV),
#                    50 (AIRQtrsWithViol), 52 (AIRRecentViolCnt), 53 (AIRLastViolDate),
#                    106 (AIR3yrComplQtrsHistory), 109 (CurrSvFlag),
#                    110 (ViolFlag), 111 (CurrVioFlag)
#   Inspections    : 54 (AIREvalCnt), 55 (AIRDaysLastEval), 56 (AIRLastEvalDate),
#                    59 (AIRFceCnt), 112 (Insp5yrFlag)
#   Enforcement    : 78 (AIRIeaCnt), 79 (AIRFeaCnt), 86 (AIRPenalties),
#                    87 (AIRLastPenaltyDate), 113 (Ea5yrFlag), 114 (Infea5yrFlag)

CAA_COLS <- paste(
  c(1,2,3,4,5,7,8,9,14,25,26,29,30,31,38,39,
    46,47,49,50,52,53,54,55,56,59,
    78,79,86,87,105,106,109,110,111,112,113,114),
  collapse = ","
)

caa_raw <- echo_get("CAA facilities (USVI)", {
  echoAirGetFacilityInfo(output = "df", p_st = "VI", qcolumns = CAA_COLS)
})

# ---- CWA: Clean Water Act (default 26-column pull) ----
# Default includes: RegistryID, FacLat, MasterExternalPermitNmbr,
#                   CWPTerminationDate, NPDESDataGroups, ViolFlag,
#                   CWPDaysLastInspection.

cwa_base <- echo_get("CWA facilities — base columns (USVI)", {
  echoWaterGetFacilityInfo(output = "df", p_st = "VI")
})

# Second CWA call: add compliance and permit-status columns not in default.
# CWA column IDs (from echoWaterGetMeta):
#   53 (CWPPermitStatusDesc), 56 (CWPPermitTypeDesc),
#   66 (CWPInspectionCount), 100 (CWPSNCStatus), 104 (CWPViolStatus),
#   105 (CWPQtrsWithSNC), 115 (CWPInformalEnfActCount),
#   194 (CWPSNCEventDesc), 195 (CWPDateLastPenalty), 208 (Insp5yrFlag)
#   Also: 1 (CWPName), 2 (SourceID) to join on
CWA_EXTRA_COLS <- "1,2,27,53,56,66,100,104,105,115,194,195,208"

cwa_extra <- echo_get("CWA facilities — extra compliance columns (USVI)", {
  echoWaterGetFacilityInfo(output = "df", p_st = "VI", qcolumns = CWA_EXTRA_COLS)
})

# Merge base and extra CWA data
if (!is.null(cwa_base) && !is.null(cwa_extra)) {
  # Drop duplicate name column from extra before joining
  extra_cols <- setdiff(names(cwa_extra), c("CWPName", "SourceID"))
  if (length(extra_cols) > 0) {
    cwa_raw <- left_join(
      cwa_base,
      cwa_extra |> select(SourceID, all_of(extra_cols)),
      by = "SourceID"
    )
  } else {
    cwa_raw <- cwa_base
  }
  cat("  CWA merged:", nrow(cwa_raw), "rows,", ncol(cwa_raw), "cols\n")
} else {
  cwa_raw <- cwa_base
}

# ---- SDWA: Safe Drinking Water Act ----
# Default echoSDWGetSystems returns 76 columns including all compliance indicators.
# Filter to active VI systems only.

sdwa_all <- echo_get("SDWA water systems (USVI, all activity)", {
  echoSDWGetSystems(output = "df", p_st = "VI")
})

if (!is.null(sdwa_all)) {
  sdwa_raw <- sdwa_all |> filter(StateCode == "VI")
  cat("  SDWA VI systems:", nrow(sdwa_raw), "(Active:",
      sum(sdwa_raw$PWSActivityDesc == "Active", na.rm = TRUE), ")\n")
} else {
  sdwa_raw <- sdwa_all
}

# ---- RCRA: Resource Conservation and Recovery Act ----
# No echor function for RCRA; query the ECHO REST API directly.
# Retrieve ALL USVI facilities (active and inactive), including compliance cols.

retrieve_rcra <- function(p_st = "VI") {
  cat("\nRetrieving: RCRA facilities via direct ECHO API ...\n")
  url <- paste0(
    "https://echodata.epa.gov/echo/rcra_rest_services.get_facility_info",
    "?output=JSON&p_st=", p_st
  )
  resp <- tryCatch(
    GET(url, timeout(60)),
    error = function(e) { cat("  ERROR:", conditionMessage(e), "\n"); NULL }
  )
  if (is.null(resp)) return(NULL)
  if (status_code(resp) != 200) {
    cat("  HTTP status:", status_code(resp), "\n"); return(NULL)
  }
  parsed <- fromJSON(content(resp, as = "text", encoding = "UTF-8"), flatten = TRUE)
  facs <- parsed$Results$Facilities
  if (is.null(facs)) {
    cat("  No Facilities element in response\n"); return(NULL)
  }
  cat("  QueryRows reported:", parsed$Results$QueryRows, "\n")
  cat("  Received:", nrow(facs), "rows,", ncol(facs), "cols\n")
  facs
}

rcra_raw <- retrieve_rcra()

# ---- Save raw files ----

cat("\n=== Saving raw data files ===\n")

if (!is.null(caa_raw))  save_raw(caa_raw,  "echo_caa_vi")
if (!is.null(cwa_raw))  save_raw(cwa_raw,  "echo_cwa_vi")
if (!is.null(sdwa_raw)) save_raw(sdwa_raw, "echo_sdwa_vi")
if (!is.null(rcra_raw)) save_raw(as.data.frame(rcra_raw), "echo_rcra_vi")

# ---- Quick summary ----

cat("\n=== Retrieval summary ===\n")
cat("CAA facilities      :", if (!is.null(caa_raw))  nrow(caa_raw)  else "FAILED", "\n")
cat("CWA facilities      :", if (!is.null(cwa_raw))  nrow(cwa_raw)  else "FAILED", "\n")
cat("SDWA systems (all)  :", if (!is.null(sdwa_raw)) nrow(sdwa_raw) else "FAILED", "\n")
cat("SDWA systems (active):", if (!is.null(sdwa_raw))
  sum(sdwa_raw$PWSActivityDesc == "Active", na.rm = TRUE) else "FAILED", "\n")
cat("RCRA facilities (all):", if (!is.null(rcra_raw)) nrow(rcra_raw) else "FAILED", "\n")

cat("\nDone.\n")
