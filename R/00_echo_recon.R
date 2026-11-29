# R/00_echo_recon.R
# Reconnaissance: test ECHO API responses for USVI before writing the full pipeline.
# Run once interactively to verify endpoints and column availability.

library(echor)
library(dplyr)

# USVI state postal code is "VI"; FIPS 78.
# ECHO API parameter: p_st = state postal abbreviation

cat("=== CAA facilities via echoAirGetFacilityInfo ===\n")
caa_test <- tryCatch(
  echoAirGetFacilityInfo(output = "df", p_st = "VI"),
  error = function(e) { cat("ERROR:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(caa_test)) {
  cat("Rows:", nrow(caa_test), "\n")
  cat("Columns:", ncol(caa_test), "\n")
  cat("Names:", paste(names(caa_test), collapse=", "), "\n")
}

cat("\n=== CWA facilities via echoWaterGetFacilityInfo ===\n")
cwa_test <- tryCatch(
  echoWaterGetFacilityInfo(output = "df", p_st = "VI"),
  error = function(e) { cat("ERROR:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(cwa_test)) {
  cat("Rows:", nrow(cwa_test), "\n")
  cat("Columns:", ncol(cwa_test), "\n")
  cat("Names:", paste(names(cwa_test), collapse=", "), "\n")
}

cat("\n=== SDWA via echoSDWGetSystems ===\n")
sdwa_test <- tryCatch(
  echoSDWGetSystems(output = "df", p_st = "VI"),
  error = function(e) { cat("ERROR:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(sdwa_test)) {
  cat("Rows:", nrow(sdwa_test), "\n")
  cat("Columns:", ncol(sdwa_test), "\n")
  cat("Names:", paste(names(sdwa_test), collapse=", "), "\n")
}

cat("\n=== Multi-program via echoGetFacilities (caa) ===\n")
fac_caa <- tryCatch(
  echoGetFacilities(program = "caa", p_st = "VI"),
  error = function(e) { cat("ERROR:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(fac_caa)) {
  cat("Rows:", nrow(fac_caa), "\n")
  cat("Columns:", ncol(fac_caa), "\n")
}
