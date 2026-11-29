library(tigris)
library(sf)
options(tigris_use_cache = TRUE)

tracts_vi <- tryCatch(
  tracts(state = "VI", year = 2020, cb = TRUE),
  error = function(e) { cat("ERROR:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(tracts_vi)) {
  cat("Tracts:", nrow(tracts_vi), "\n")
  cat("CRS:", st_crs(tracts_vi)$input, "\n")
  cat("Columns:", paste(names(tracts_vi), collapse=", "), "\n")
  cat("Sample GEOIDs:", paste(head(tracts_vi$GEOID, 5), collapse=", "), "\n")
} else {
  # Try 2010 vintage
  tracts_vi_2010 <- tryCatch(
    tracts(state = "VI", year = 2010),
    error = function(e) { cat("2010 ERROR:", conditionMessage(e), "\n"); NULL }
  )
  if (!is.null(tracts_vi_2010)) cat("2010 tracts:", nrow(tracts_vi_2010), "\n")
}
