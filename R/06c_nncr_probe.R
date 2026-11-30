# R/06c_nncr_probe.R — NNCR quarters and VIWAPA detail

library(echor)
library(dplyr)
library(readr)
library(stringr)

section <- function(t) cat("\n", paste(rep("-",60), collapse=""), "\n",
                           toupper(t), "\n", paste(rep("-",60), collapse=""), "\n")

# Get all available NNCR quarters
section("Available NNCR quarters")
quarters <- echoNNCRGetQuarters()
cat("Quarters returned:", nrow(quarters), "\n")
print(quarters)

# Try latest available public quarter
latest_public <- quarters |>
  filter(public_release == "Y") |>
  tail(1)
cat("\nLatest public quarter:", latest_public$fy_quarter, "\n")

# Search NNCR for USVI in the latest quarter
section("NNCR USVI search — latest quarter")
nncr <- tryCatch(
  echoNNCRGetSearch(p_st = "VI", fy_quarter = latest_public$fy_quarter),
  error = function(e) { cat("Error:", conditionMessage(e), "\n"); NULL }
)
if (!is.null(nncr)) {
  cat("NNCR rows for USVI:", nrow(nncr), "\n")
  if (nrow(nncr) > 0) {
    cat("Columns:", paste(names(nncr)[1:min(15,ncol(nncr))], collapse=", "), "\n")
    print(nncr)
  }
}

# Check VIWAPA permits more closely
section("VIWAPA CWA permit detail")
cwa_raw <- read_csv("data/raw/echo_cwa_vi.csv", show_col_types=FALSE)
viwapa <- cwa_raw |>
  filter(str_detect(str_to_upper(CWPName), "WATER.*POWER|WAPA|VIWAPA"))
cat("VIWAPA CWA records:", nrow(viwapa), "\n")
viwapa_cols <- c("CWPName","SourceID","RegistryID","CWPPermitStatusDesc",
                 "CWPPermitTypeDesc","CWPTerminationDate","ViolFlag",
                 "CWPSNCStatus","CWPSNCEventDesc","CWPQtrsWithSNC",
                 "CWPInspectionCount","CWPDaysLastInspection","CWPDateLastPenalty",
                 "NPDESDataGroupsDescs","CWPNAICSCodes")
print(viwapa |> select(any_of(viwapa_cols)))

# VIWAPA in SDWA
section("VIWAPA SDWA records")
sdwa_raw <- read_csv("data/raw/echo_sdwa_vi.csv", show_col_types=FALSE)
sdwa_vi <- sdwa_raw |> filter(StateCode=="VI")
viwapa_sdwa <- sdwa_vi |>
  filter(str_detect(str_to_upper(PWSName), "WATER.*POWER|WAPA|VIWAPA"))
cat("VIWAPA SDWA records:", nrow(viwapa_sdwa), "\n")
print(viwapa_sdwa |>
  select(PWSName, PWSId, PWSTypeDesc, PWSActivityDesc, PopulationServedCount,
         VioFlag, CurrVioFlag, HealthFlag, SNCFlag, SeriousViolator,
         SDWAContaminantsInCurViol, QtrsWithVio))
