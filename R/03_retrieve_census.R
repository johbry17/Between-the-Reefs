# R/03_retrieve_census.R
# Retrieve Census demographic data for USVI census tracts.
#
# The U.S. Virgin Islands is a territory, not a state, and is NOT included
# in the standard ACS 5-year API (HTTP 204 for all years, all geographies).
# We use instead:
#   - 2020 Decennial Census of Island Areas for USVI (DECENNIALDHCVI2020),
#     which collected detailed demographics plus 2019-reference income/poverty
#     via a long-form census instrument.
#   - 32 census tracts: all have population, race, poverty, and income data.
#   - Tract geometry from tigris (2020 cartographic boundary files; 29 of 32
#     tracts have CB geometry — the 3 without are documented separately).
#
# No margins of error: this is a full-count instrument, not an ACS sample.

library(httr)
library(jsonlite)
library(dplyr)
library(readr)
library(sf)
library(stringr)
library(tigris)

readRenviron("~/.Renviron")
CENSUS_KEY <- Sys.getenv("CENSUS_API_KEY")
if (nchar(CENSUS_KEY) == 0) stop("CENSUS_API_KEY not found")
options(tigris_use_cache = TRUE)

# ---- Variable definitions ----
# DECENNIALDHCVI2020 variables at census-tract level
#   P1_001N   : Total population
#   P3_001N   : Total (race universe, same as total pop)
#   P3_003N   : Black or African American alone
#   P3_019N   : White alone
#   P3_020N   : Asian alone
#   P3_021N   : American Indian and Alaska Native alone
#   P3_023N   : Some Other Race alone
#   P3_024N   : Two or More Races
#   PCT6_001N : Total (Hispanic/Latino universe = total pop)
#   PCT6_003N : Hispanic or Latino
#   PBG73_001N: Poverty status universe (persons)
#   PBG73_002N: Below poverty level (2019 reference)
#   PBG43C_001N: Median household income, 2019 (dollars)

DHC_VARS <- c(
  "P1_001N",    # total population
  "P3_001N",    # race universe
  "P3_003N",    # Black or African American
  "P3_019N",    # White
  "P3_020N",    # Asian
  "P3_021N",    # AIAN
  "P3_023N",    # Some Other Race
  "P3_024N",    # Two or More Races
  "PCT6_001N",  # Hispanic universe
  "PCT6_003N",  # Hispanic or Latino
  "PBG73_001N", # poverty universe
  "PBG73_002N", # below poverty
  "PBG43C_001N" # median household income
)

vars_param <- paste(c(DHC_VARS, "NAME"), collapse = ",")

# ---- Fetch tract-level data from Census API ----

cat("Fetching 2020 USVI DHC tract data...\n")
url <- paste0(
  "https://api.census.gov/data/2020/dec/dhcvi",
  "?get=", utils::URLencode(vars_param),
  "&for=tract:*&in=state:78",
  "&key=", CENSUS_KEY
)

resp <- tryCatch(GET(url, timeout(30)), error = function(e) {
  cat("ERROR:", conditionMessage(e), "\n"); NULL
})
if (is.null(resp) || status_code(resp) != 200) {
  stop("Census API request failed: HTTP ", status_code(resp))
}

raw_mat <- fromJSON(content(resp, "text", encoding = "UTF-8"), flatten = TRUE)
col_names <- raw_mat[1, ]
dhc_df <- as.data.frame(raw_mat[-1, , drop = FALSE], stringsAsFactors = FALSE)
names(dhc_df) <- col_names

cat("Rows:", nrow(dhc_df), "  Cols:", ncol(dhc_df), "\n")

# ---- Parse and compute rates ----

dhc_clean <- dhc_df |>
  mutate(
    GEOID = paste0(state, county, tract),
    across(all_of(DHC_VARS), as.numeric),
    island = case_when(
      county == "010" ~ "St. Croix",
      county == "020" ~ "St. John",
      county == "030" ~ "St. Thomas",
      TRUE ~ NA_character_
    ),
    # Rates
    poverty_rate  = if_else(PBG73_001N > 0, PBG73_002N / PBG73_001N, NA_real_),
    pct_black     = if_else(P3_001N > 0, P3_003N / P3_001N, NA_real_),
    pct_white     = if_else(P3_001N > 0, P3_019N / P3_001N, NA_real_),
    pct_non_white = if_else(P3_001N > 0, (P3_001N - P3_019N) / P3_001N, NA_real_),
    pct_hisp      = if_else(PCT6_001N > 0, PCT6_003N / PCT6_001N, NA_real_),
    pct_other_race = if_else(P3_001N > 0,
                             (P3_020N + P3_021N + P3_023N + P3_024N) / P3_001N,
                             NA_real_),
    # Rename for clarity
    total_pop       = P1_001N,
    poverty_denom   = PBG73_001N,
    poverty_num     = PBG73_002N,
    # -666666666 is the Census Bureau's sentinel for suppressed/N/A numeric values
    median_hhinc    = if_else(PBG43C_001N == -666666666, NA_real_, PBG43C_001N),
    race_total      = P3_001N,
    race_black      = P3_003N,
    race_white      = P3_019N,
    race_asian      = P3_020N,
    race_aian       = P3_021N,
    race_other      = P3_023N,
    race_multi      = P3_024N,
    hisp_num        = PCT6_003N,
    hisp_denom      = PCT6_001N
  ) |>
  select(GEOID, NAME, state, county, tract, island,
         total_pop, poverty_denom, poverty_num, poverty_rate,
         median_hhinc,
         race_total, race_black, race_white, race_asian,
         race_aian, race_other, race_multi,
         hisp_num, hisp_denom,
         pct_black, pct_white, pct_non_white, pct_hisp, pct_other_race)

cat("\nTract count by island:\n")
print(table(dhc_clean$island, useNA = "ifany"))
cat("\nMedian HH income range: $", range(dhc_clean$median_hhinc, na.rm = TRUE), "\n")
cat("Poverty rate range:", round(range(dhc_clean$poverty_rate, na.rm = TRUE)*100, 1), "%\n")
cat("Total population:", sum(dhc_clean$total_pop), "\n")

# ---- Fetch tract geometries from tigris ----

cat("\nFetching USVI tract geometry from tigris...\n")
tracts_vi <- tryCatch(
  tigris::tracts(state = "VI", year = 2020, cb = TRUE),
  error = function(e) { cat("ERROR:", conditionMessage(e), "\n"); NULL }
)

if (is.null(tracts_vi)) {
  cat("CB failed, trying TIGER/Line...\n")
  tracts_vi <- tryCatch(
    tigris::tracts(state = "VI", year = 2020, cb = FALSE),
    error = function(e) { cat("TIGER ERROR:", conditionMessage(e), "\n"); NULL }
  )
}

if (!is.null(tracts_vi)) {
  cat("Geometry tracts:", nrow(tracts_vi), " CRS:", st_crs(tracts_vi)$input, "\n")
}

# ---- Join geometry to demographic data ----

# Check GEOID overlap
dhc_geoids <- dhc_clean$GEOID
geo_geoids <- tracts_vi$GEOID
in_both   <- intersect(dhc_geoids, geo_geoids)
dhc_only  <- setdiff(dhc_geoids, geo_geoids)
geo_only  <- setdiff(geo_geoids, dhc_geoids)

cat("\nGEOID overlap summary:\n")
cat("DHC tracts:", length(dhc_geoids), "\n")
cat("Geometry tracts:", length(geo_geoids), "\n")
cat("Matched:", length(in_both), "\n")
cat("DHC only (no geometry):", length(dhc_only), "—", paste(dhc_only, collapse = ", "), "\n")
cat("Geometry only (no data):", length(geo_only), "—", paste(geo_only, collapse = ", "), "\n")

# Join: geometry as the base (keeps all geometry rows)
tracts_sf <- tracts_vi |>
  select(GEOID, COUNTYFP, TRACTCE, ALAND, AWATER) |>
  left_join(dhc_clean, by = "GEOID")

cat("\nMerged sf object:", nrow(tracts_sf), "tracts\n")
cat("Has demographic data:", sum(!is.na(tracts_sf$total_pop)), "\n")
cat("Missing demographic data:", sum(is.na(tracts_sf$total_pop)), "\n")

# ---- Save outputs ----

cat("\n=== Saving outputs ===\n")

saveRDS(tracts_sf, "data/processed/census_tracts.rds")
cat("Saved: data/processed/census_tracts.rds (sf, ", nrow(tracts_sf), "tracts)\n")

write_csv(dhc_clean, "data/processed/census_tracts_table.csv")
cat("Saved: data/processed/census_tracts_table.csv (", nrow(dhc_clean), "rows)\n")

# Document the DHC-only tracts (no geometry)
if (length(dhc_only) > 0) {
  no_geom <- dhc_clean |> filter(GEOID %in% dhc_only)
  write_csv(no_geom, "data/processed/census_tracts_no_geometry.csv")
  cat("Saved: data/processed/census_tracts_no_geometry.csv (", nrow(no_geom), "tracts)\n")
}

cat("\nDone.\n")
