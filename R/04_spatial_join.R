# R/04_spatial_join.R
# Spatial integration: join ECHO facilities to USVI census tracts.
#
# Steps:
#   1. Load facility master (coordinates from CWA, RCRA, CAA; not SDWA)
#   2. Convert to sf points; validate CRS
#   3. Inspect coordinates for outliers outside the USVI bounding box
#   4. Load 2020 census tract polygons (NAD83)
#   5. Perform point-in-polygon join
#   6. Identify unmatched facilities
#   7. Aggregate unique facilities per tract
#   8. Compute facilities per 1,000 residents
#   9. Join tract-level indicators to Census demographic data
#  10. Save analytical datasets

library(sf)
library(dplyr)
library(readr)
library(stringr)

# USVI approximate bounding box (generous margins)
USVI_LAT_MIN <- 17.6
USVI_LAT_MAX <- 18.5
USVI_LON_MIN <- -65.2
USVI_LON_MAX <- -64.4

# ---- Load data ----

master    <- read_csv("data/processed/facility_master.csv", show_col_types = FALSE)
prog_recs <- read_csv("data/processed/program_records.csv", show_col_types = FALSE)
tracts_sf <- readRDS("data/processed/census_tracts.rds")

cat("Facility master:", nrow(master), "facilities\n")
cat("With coordinates:", sum(!is.na(master$lat) & !is.na(master$lon)), "\n")
cat("Census tracts:", nrow(tracts_sf), "\n")

# ---- Subset to facilities with coordinates ----

fac_with_coords <- master |>
  filter(!is.na(lat) & !is.na(lon))

cat("\nFacilities with coordinates:", nrow(fac_with_coords), "\n")

# ---- Coordinate validation ----

bbox_valid <- fac_with_coords |>
  mutate(
    lat_ok = lat >= USVI_LAT_MIN & lat <= USVI_LAT_MAX,
    lon_ok = lon >= USVI_LON_MIN & lon <= USVI_LON_MAX,
    in_usvi_bbox = lat_ok & lon_ok
  )

cat("Coordinate QA:\n")
cat("  Within USVI bbox:", sum(bbox_valid$in_usvi_bbox), "\n")
cat("  Outside USVI bbox:", sum(!bbox_valid$in_usvi_bbox), "\n")

outside_bbox <- bbox_valid |> filter(!in_usvi_bbox)
if (nrow(outside_bbox) > 0) {
  cat("  Suspect coordinates:\n")
  print(outside_bbox |> select(frs_id, fac_name, lat, lon, programs))
}

fac_valid <- bbox_valid |> filter(in_usvi_bbox)
cat("\nFacilities passing bbox check:", nrow(fac_valid), "\n")

# ---- Convert to sf points ----
# ECHO coordinates use WGS84 (EPSG:4326); census tracts are NAD83 (EPSG:4269).
# Both are geographic CRS and are compatible for unprojected spatial ops.
# We'll transform tracts to WGS84 for consistency.

fac_sf <- st_as_sf(fac_valid, coords = c("lon", "lat"), crs = 4326, remove = FALSE)
tracts_wgs84 <- st_transform(tracts_sf, crs = 4326)

cat("\nFacility points CRS:", st_crs(fac_sf)$input, "\n")
cat("Tracts CRS (after transform):", st_crs(tracts_wgs84)$input, "\n")

# ---- Point-in-polygon spatial join ----

cat("\nRunning point-in-polygon join...\n")
fac_joined <- st_join(fac_sf, tracts_wgs84 |> select(GEOID, island.tract = island,
                                                      county = COUNTYFP),
                      join = st_within, left = TRUE)

matched   <- fac_joined |> filter(!is.na(GEOID))
unmatched <- fac_joined |> filter(is.na(GEOID))

cat("Matched to a tract:", nrow(matched), "\n")
cat("Unmatched (no tract found):", nrow(unmatched), "\n")

if (nrow(unmatched) > 0) {
  cat("\nUnmatched facilities:\n")
  unmatched_df <- st_drop_geometry(unmatched)
  print(unmatched_df |> select(frs_id, fac_name, lat, lon, programs, island) |> head(20))
}

# ---- Aggregate facility counts per tract ----

# All unique facilities
fac_per_tract_all <- st_drop_geometry(matched) |>
  group_by(GEOID) |>
  summarise(
    n_fac_all      = n_distinct(frs_id),
    any_violation  = as.integer(any(any_viol_flag == 1, na.rm = TRUE)),
    n_violations   = sum(any_viol_flag, na.rm = TRUE),
    .groups = "drop"
  )

# Active-only facilities (from program_records)
active_frs <- prog_recs |>
  filter(active == TRUE) |>
  pull(frs_id) |>
  unique()

fac_per_tract_active <- st_drop_geometry(matched) |>
  filter(frs_id %in% active_frs) |>
  group_by(GEOID) |>
  summarise(
    n_fac_active = n_distinct(frs_id),
    .groups = "drop"
  )

# Active non-SDWA facilities (more analogous to "regulated industrial/commercial facilities")
active_non_sdwa_frs <- prog_recs |>
  filter(active == TRUE, program != "SDWA") |>
  pull(frs_id) |>
  unique()

fac_per_tract_non_sdwa <- st_drop_geometry(matched) |>
  filter(frs_id %in% active_non_sdwa_frs) |>
  group_by(GEOID) |>
  summarise(
    n_fac_non_sdwa = n_distinct(frs_id),
    .groups = "drop"
  )

cat("\nTracts with any facility:", nrow(fac_per_tract_all), "\n")

# ---- Build tract-level analytical dataset ----

tract_analysis <- tracts_wgs84 |>
  left_join(fac_per_tract_all,      by = "GEOID") |>
  left_join(fac_per_tract_active,   by = "GEOID") |>
  left_join(fac_per_tract_non_sdwa, by = "GEOID") |>
  mutate(
    # Zero-fill tracts with no matched facilities
    n_fac_all      = coalesce(n_fac_all, 0L),
    n_fac_active   = coalesce(n_fac_active, 0L),
    n_fac_non_sdwa = coalesce(n_fac_non_sdwa, 0L),
    any_violation  = coalesce(any_violation, 0L),
    n_violations   = coalesce(n_violations, 0L),
    has_facility   = as.integer(n_fac_all > 0),
    has_active_fac = as.integer(n_fac_active > 0),
    # Rates per 1,000 residents (only where population > 0)
    fac_per_1000      = if_else(total_pop > 0, n_fac_all * 1000 / total_pop, NA_real_),
    active_per_1000   = if_else(total_pop > 0, n_fac_non_sdwa * 1000 / total_pop, NA_real_)
  )

cat("\n=== Tract analysis summary ===\n")
cat("Total tracts:", nrow(tract_analysis), "\n")
cat("Tracts with any facility:", sum(tract_analysis$has_facility), "\n")
cat("Tracts with active facility:", sum(tract_analysis$has_active_fac), "\n")
cat("Tracts without facilities:", sum(!tract_analysis$has_facility), "\n")
cat("\nFacility count by island:\n")
tract_analysis |>
  st_drop_geometry() |>
  group_by(island) |>
  summarise(
    tracts        = n(),
    total_pop_sum = sum(total_pop, na.rm = TRUE),
    fac_total     = sum(n_fac_all),
    .groups = "drop"
  ) |>
  print()

cat("\nTop 10 tracts by facility count:\n")
tract_analysis |>
  st_drop_geometry() |>
  arrange(desc(n_fac_all)) |>
  select(GEOID, NAME, island, total_pop, n_fac_all, n_fac_active, n_fac_non_sdwa) |>
  head(10) |>
  print()

# ---- Also save facility-with-tract assignments ----

fac_with_tract <- st_drop_geometry(matched) |>
  select(frs_id, fac_name, lat, lon, programs, n_programs, any_active,
         any_viol_flag, any_insp_5yr, island, coord_source, GEOID)

cat("\nFacility-tract assignment: ", nrow(fac_with_tract), "matched,",
    nrow(unmatched), "unmatched,",
    nrow(master) - nrow(fac_valid), "without coords\n")

# ---- Save outputs ----

cat("\n=== Saving outputs ===\n")

saveRDS(tract_analysis, "data/processed/tract_analysis.rds")
cat("Saved: data/processed/tract_analysis.rds (", nrow(tract_analysis), "tracts)\n")

write_csv(st_drop_geometry(tract_analysis), "data/processed/tract_analysis_table.csv")
cat("Saved: data/processed/tract_analysis_table.csv\n")

write_csv(fac_with_tract, "data/processed/facility_tract_assignments.csv")
cat("Saved: data/processed/facility_tract_assignments.csv (", nrow(fac_with_tract), "rows)\n")

if (nrow(unmatched) > 0) {
  unmatched_out <- st_drop_geometry(unmatched) |>
    select(frs_id, fac_name, lat, lon, programs, island)
  write_csv(unmatched_out, "data/processed/facilities_unmatched.csv")
  cat("Saved: data/processed/facilities_unmatched.csv (", nrow(unmatched_out), "rows)\n")
}

cat("\nDone.\n")
