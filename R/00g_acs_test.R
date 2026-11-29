library(tidycensus)
readRenviron("~/.Renviron")
options(tigris_use_cache = TRUE)

# Test 1: basic tract-level retrieval for USVI
cat("Test 1: minimal tract pull\n")
t1 <- tryCatch(
  get_acs(geography="tract", variables="B01003_001", state="78",
          year=2023, survey="acs5", show_call=TRUE),
  error=function(e) { cat("ERROR:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(t1)) cat("Rows:", nrow(t1), "Cols:", ncol(t1), "\n")

# Test 2: without geometry
cat("\nTest 2: poverty without geometry\n")
t2 <- tryCatch(
  get_acs(geography="tract", variables=c("B17001_001","B17001_002"),
          state="78", year=2023, survey="acs5"),
  error=function(e) { cat("ERROR:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(t2)) cat("Rows:", nrow(t2), "\n")

# Test 3: with geometry
cat("\nTest 3: with geometry\n")
t3 <- tryCatch(
  get_acs(geography="tract", variables="B01003_001", state="78",
          year=2023, survey="acs5", geometry=TRUE),
  error=function(e) { cat("ERROR:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(t3)) cat("Rows:", nrow(t3), "CRS:", sf::st_crs(t3)$input, "\n")
