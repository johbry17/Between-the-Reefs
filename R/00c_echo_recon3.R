# R/00c_echo_recon3.R  — column discovery for all programs

library(echor)
library(dplyr)
library(httr)
library(jsonlite)

# ---- CAA: find lat/long and compliance column IDs ----
cat("=== CAA all metadata columns ===\n")
air_meta <- echoAirGetMeta()
cat("Total columns available:", nrow(air_meta), "\n")
print(air_meta, n = Inf)

# ---- CWA: find compliance columns beyond the default 26 ----
cat("\n=== CWA all metadata columns ===\n")
water_meta <- echoWaterGetMeta()
cat("Total columns available:", nrow(water_meta), "\n")
# Look for compliance-relevant columns
compliance_cols <- water_meta |>
  filter(grepl("viol|snc|insp|enf|penalty|comply|SNC|QNTY|permit", ColumnName, ignore.case = TRUE))
print(compliance_cols, n = Inf)

# ---- RCRA: get all column names from API ----
cat("\n=== RCRA columns (full set) ===\n")
rcra_url <- paste0(
  "https://echodata.epa.gov/echo/rcra_rest_services.get_facility_info",
  "?output=JSON&p_st=VI&p_act=Y"
)
resp <- GET(rcra_url, timeout(30))
if (status_code(resp) == 200) {
  rcra_data <- fromJSON(content(resp, as = "text", encoding = "UTF-8"), flatten = TRUE)
  facs <- rcra_data$Results$Facilities
  cat("All RCRA columns (", ncol(facs), "):\n")
  cat(paste(names(facs), collapse = "\n"), "\n")
  cat("\nSample row:\n")
  print(head(facs, 1))
}

# ---- RCRA: also try without p_act filter to see inactive count ----
cat("\n=== RCRA all facilities (no active filter) ===\n")
rcra_all_url <- paste0(
  "https://echodata.epa.gov/echo/rcra_rest_services.get_facility_info",
  "?output=JSON&p_st=VI"
)
resp2 <- GET(rcra_all_url, timeout(30))
if (status_code(resp2) == 200) {
  rcra_all <- fromJSON(content(resp2, as = "text", encoding = "UTF-8"), flatten = TRUE)
  cat("QueryRows:", rcra_all$Results$QueryRows, "\n")
  if (!is.null(rcra_all$Results$Facilities)) {
    cat("Facility rows:", nrow(rcra_all$Results$Facilities), "\n")
    # Check activity/status columns
    facs_all <- rcra_all$Results$Facilities
    act_cols <- names(facs_all)[grepl("act|stat|active", names(facs_all), ignore.case = TRUE)]
    cat("Activity-related columns:", paste(act_cols, collapse = ", "), "\n")
    if (length(act_cols) > 0) {
      print(table(facs_all[[act_cols[1]]], useNA = "ifany"))
    }
  }
}
