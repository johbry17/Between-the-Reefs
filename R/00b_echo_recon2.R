# R/00b_echo_recon2.R  — deeper API investigation

library(echor)
library(dplyr)
library(httr)
library(jsonlite)

# ---- SDWA: check state distribution (1080 seems too high for VI) ----
cat("=== SDWA state distribution ===\n")
sdwa <- echoSDWGetSystems(output = "df", p_st = "VI")
cat("Total rows:", nrow(sdwa), "\n")
cat("StateCode distribution:\n")
print(table(sdwa$StateCode, useNA = "ifany"))
cat("\nPWSActivityDesc:\n")
print(table(sdwa$PWSActivityDesc, useNA = "ifany"))
cat("\nActive VI-only systems:\n")
active_vi <- sdwa |> filter(StateCode == "VI", PWSActivityDesc == "Active")
cat("Count:", nrow(active_vi), "\n")

# ---- CWA: breakdown by statute/system ----
cat("\n=== CWA breakdown ===\n")
cwa <- echoWaterGetFacilityInfo(output = "df", p_st = "VI")
cat("Total rows:", nrow(cwa), "\n")
cat("Statute:\n")
print(table(cwa$Statute, useNA = "ifany"))
cat("\nEPASystem:\n")
print(table(cwa$EPASystem, useNA = "ifany"))
cat("\nViolFlag:\n")
print(table(cwa$ViolFlag, useNA = "ifany"))
cat("\nRegistryID non-empty:", sum(!is.na(cwa$RegistryID) & cwa$RegistryID != ""), "\n")
cat("FacLat non-NA:", sum(!is.na(cwa$FacLat)), "\n")

# ---- CAA: need more columns - get metadata first ----
cat("\n=== CAA metadata (first 20 columns) ===\n")
air_meta <- echoAirGetMeta()
cat("Air metadata columns:", ncol(air_meta), "\n")
print(head(air_meta, 20))

# ---- RCRA: direct ECHO REST API ----
cat("\n=== RCRA via direct ECHO API ===\n")
rcra_url <- paste0(
  "https://echodata.epa.gov/echo/rcra_rest_services.get_facility_info",
  "?output=JSON&p_st=VI&p_act=Y"
)
resp <- tryCatch(
  GET(rcra_url, timeout(30)),
  error = function(e) { cat("RCRA request error:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(resp) && status_code(resp) == 200) {
  rcra_data <- fromJSON(content(resp, as = "text", encoding = "UTF-8"), flatten = TRUE)
  cat("RCRA JSON top-level names:", paste(names(rcra_data), collapse = ", "), "\n")
  if (!is.null(rcra_data$Results)) {
    cat("RCRA Results names:", paste(names(rcra_data$Results), collapse = ", "), "\n")
    if (!is.null(rcra_data$Results$Facilities)) {
      facs <- rcra_data$Results$Facilities
      cat("RCRA facilities (active, VI):", nrow(facs), "\n")
      cat("RCRA columns:", paste(names(facs)[1:min(15, ncol(facs))], collapse=", "), "\n")
    }
  }
} else {
  cat("RCRA HTTP status:", if (!is.null(resp)) status_code(resp) else "NULL", "\n")
}
