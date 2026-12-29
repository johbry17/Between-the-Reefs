# Between the Reefs
## Environmental Regulation and Compliance in the U.S. Virgin Islands

A field note examining what EPA regulatory compliance data reveals — and doesn't reveal — about environmental oversight across four federal programs in the USVI.

**[Overview](https://johbry17.github.io/Between-The-Reefs/reports/overview.html)** · **[Analysis](https://johbry17.github.io/Between-The-Reefs/reports/analysis.html)** · **[Data](https://johbry17.github.io/Between-The-Reefs/reports/data.html)** · **[Methods](https://johbry17.github.io/Between-The-Reefs/reports/methods.html)**

---

## The Research Question

The U.S. Virgin Islands is an American territory of roughly 87,000 people subject to federal environmental law — but operating under a different institutional reality than the fifty states. This study asks: what does publicly available EPA compliance data reveal about the regulated environmental universe in the USVI, and what does it leave unseen?

The answer turns out to involve a lot of water.

---

## Key Findings

**Drinking water is the most striking finding.** Of 255 active public water systems tracked in EPA's ECHO database, **125 (49%) have current health-based violations** — compliance failures under standards covering maximum contaminant levels and treatment technique requirements. The dominant driver is the **Lead and Copper Rule Revisions (LCRR)**: 124 of 130 systems with current violations cite LCR requirements.

Both of the territory's main public water utilities — VIWAPA systems on St. Thomas and St. Croix, collectively serving roughly **79% of USVI residents** — carry current health-based violations. Bulk SDWIS data reveals the specific violation type: **violation code 2E — Lead Service Line (LSL) Inventory** under the 2021 LCRR. Both utilities have not completed or submitted the required inventory of lead service lines. This is a data-and-reporting compliance failure, not an action-level exceedance, but it is the prerequisite for corrosion control planning and service line replacement. As of 2025–2026, EPA Region 2 has issued Unilateral Administrative Orders requiring both utilities to complete compliance schedules.

**CWA violation rates require careful reading.** The 61 active NPDES individual permit holders show an 88.5% violation flag rate — but 13 of 21 significant-noncompliance records are DMR non-receipt violations (failure to file monitoring reports). Only **6 facilities have documented effluent limit exceedances**. High nominal rates primarily reflect a monitoring-and-reporting failure, not confirmed discharges.

**CWA informal enforcement is not zero.** ECHO's facility endpoint shows zero informal actions — a known field-level artifact. The ICIS-NPDES bulk database documents **2,809 informal enforcement actions** against 107 USVI NPDES facilities, including 1,924 by EPA and 885 by state agencies.

**Air and hazardous waste show cleaner current records.** All 126 CAA-regulated facilities show no current violation in the most recent 12 quarters. 96.6% of 118 active RCRA facilities have no violation identified. The important caveat: ECHO's `AIREvalCnt` counts only Formal Compliance Evaluations (FCEs). ICIS-AIR bulk data shows **84 of 126** USVI CAA facilities (67%) have been evaluated in some capacity; only **42 have no evaluation record** at all — not 108 as the ECHO field suggests.

**The enforcement history tells a different story than current status.** ICIS-FE&C records 872 enforcement activities against USVI facilities: CAA penalties of $8.7M cumulative, RCRA $5.1M, CWA $2.7M, SDWA $242K. HOVENSA accounts for the two largest individual penalties ($5.1M CAA, 2004; $2.3M RCRA, 1996). VIWAPA appears as a defendant across all programs going back to 1982.

---

## Selected Figures

**Drinking water: health-based violations by system type**

![Health-based violation rates by USVI water system category. Community systems (permanent residents) are at 57%; non-transient systems (schools, offices) are at 69%.](figures/light/sdwa_violations.png)

**Facility density by census tract**

![Active CAA + CWA + RCRA facilities per 1,000 residents by 2020 census tract. St. Thomas commercial zones have the highest concentration.](figures/light/facility_map.png)

---

## Research Design

| Dimension | Description |
|-----------|-------------|
| **Approach** | Descriptive cross-sectional analysis |
| **Programs** | CAA, CWA, SDWA, RCRA (EPA ECHO) |
| **Geography** | U.S. Virgin Islands (FIPS state 78) |
| **Facility universe** | 1,632 unique FRS IDs across four programs |
| **Spatial scope** | 29 of 32 USVI census tracts (cartographic geometry) |
| **Demographic source** | 2020 Decennial Census of Island Areas (DECENNIALDHCVI2020) |
| **Data retrieved** | November 2026 (ECHO point-in-time snapshot) |

---

## Principal Data Sources

| Source | Provider | Coverage |
|--------|----------|---------|
| EPA ECHO (CAA, CWA, SDWA, RCRA) | U.S. EPA | All USVI facilities in ECHO, November 2026 |
| EPA ICIS bulk downloads (ICIS-Air, ICIS-NPDES, ICIS-FE&C, SDWIS) | U.S. EPA | USVI-only extracts in `data/raw/bulk_extracts/`; downloaded December 28, 2026 |
| 2020 Census of Island Areas (DHC) | U.S. Census Bureau | 32 USVI census tracts; 2020 pop/race, 2019 income/poverty |
| USVI tract geometry | Census/tigris | 29 of 32 tracts (cartographic boundary 2020) |

**National EPA archives are temporary source material.** The original national ZIP archives (`data/raw/echo_bulk/`) were downloaded for extraction only and are not retained in the repository. The compact USVI extracts in `data/raw/bulk_extracts/` (35 CSV files, ~4 MB total) are retained and are sufficient for the full analytical pipeline. See `data/raw/bulk_extracts/README.md` for provenance documentation.

---

## Tools and Technologies

- **R 4.4.1** — data processing, analysis, and visualization
- **Quarto 1.10** — publication and website rendering
- **R packages:** `echor` (ECHO API), `sf` + `tigris` (spatial), `ggplot2` + `scales` (visualization), `leaflet` (interactive map), `dplyr` + `readr` + `tidyr` + `stringr` (data wrangling), `knitr` + `kableExtra` (tables)
- **SCSS/Bootstrap** — Archipelago theme (light and dark variants)

---

## Pipeline and Execution Order

> API retrieval requires an internet connection. Census retrieval requires a Census API key in `~/.Renviron` as `CENSUS_API_KEY`.

```bash
# 1. Retrieve raw ECHO data (or use existing data/raw/*.csv)
Rscript R/01_retrieve_echo.R

# 2. Clean and build facility master
Rscript R/02_clean_echo.R

# 3. Retrieve Census demographics and tract geometry
Rscript R/03_retrieve_census.R

# 4. Spatial join: assign facilities to census tracts
Rscript R/04_spatial_join.R

# 5. Generate validation summary tables
Rscript R/07b_save_validation_tables.R

# 6. Analyze enforcement history from ICIS bulk extracts
Rscript R/09_analyze_enforcement.R

# 7. Generate publication figures (light + dark PNGs)
Rscript R/08_visualize.R

# 8. Render the Quarto website
quarto render
```

**The ordinary pipeline does not require the national EPA bulk archives.** The compact USVI extracts in `data/raw/bulk_extracts/` are retained in the repository and are sufficient for steps 6–8. The original national ZIP archives (`data/raw/echo_bulk/`) were temporary source material.

**To re-extract from original archives** (requires `data/raw/echo_bulk/*.zip`):

```bash
Rscript archive/scripts/extract_usvi_bulk.R
Rscript archive/scripts/fix_fec_part2.R
Rscript archive/scripts/fix_npdes_extraction.R
```

**Validation scripts** (`R/05_data_quality.R`, `R/06_validate_compliance.R`, `R/06b_validate_deeper.R`, `R/07_validation_report.R`) are not required for the production pipeline but document the analytical process and can be run for deeper inspection.

**Exploratory scripts** (`R/00_*.R`) are early-stage reconnaissance. Not part of either pipeline.

---

## Repository Structure

```
Between-the-Reefs/
├── R/
│   ├── 01_retrieve_echo.R         # API data retrieval
│   ├── 02_clean_echo.R            # Cleaning; facility master table
│   ├── 03_retrieve_census.R       # Census demographics + geometry
│   ├── 04_spatial_join.R          # Point-in-polygon; tract aggregation
│   ├── 05_data_quality.R          # Data quality diagnostics (optional)
│   ├── 06_validate_compliance.R   # Compliance indicator validation (optional)
│   ├── 06b_validate_deeper.R      # Deeper validation probes (optional)
│   ├── 07_validation_report.R     # Staged validation report (optional)
│   ├── 07b_save_validation_tables.R  # Produces validation CSVs
│   ├── 08_visualize.R             # Publication figures (light + dark)
│   └── 09_analyze_enforcement.R   # ICIS bulk enforcement analysis
├── archive/
│   └── scripts/                   # Bulk extraction scripts (require original archives)
│       ├── extract_usvi_bulk.R
│       ├── fix_fec_part2.R
│       └── fix_npdes_extraction.R
├── data/
│   ├── raw/
│   │   ├── echo_caa_vi.csv        # ECHO CAA raw (API)
│   │   ├── echo_cwa_vi.csv        # ECHO CWA raw (API)
│   │   ├── echo_sdwa_vi.csv       # ECHO SDWA raw (API)
│   │   ├── echo_rcra_vi.csv       # ECHO RCRA raw (API)
│   │   └── bulk_extracts/         # USVI-only ICIS bulk extracts (35 files)
│   └── processed/                 # Cleaned data, master tables, validation tables
├── figures/
│   ├── light/                     # Light-theme PNG exports
│   └── dark/                      # Dark-theme PNG exports
├── reports/
│   ├── overview.qmd               # Narrative overview page
│   ├── analysis.qmd               # Evidence page
│   ├── data.qmd                   # Data documentation
│   ├── methods.qmd                # Methods and decisions
│   ├── scripts/site.js            # Copyright year + scroll JS
│   └── themes/                    # SCSS themes (Archipelago light/dark)
├── docs/                          # Rendered HTML output (GitHub Pages)
├── _quarto.yml                    # Site configuration
└── README.md
```

---

## Important Limitations

1. **866 SDWA-only water systems cannot be spatially placed** — ECHO provides no coordinates for water systems, so the spatial analysis covers only CAA, CWA, and RCRA facilities (53% of unique regulated entities excluded from mapping).
2. **LCR violation type now known** — VIWAPA's health-based LCR violation is specifically violation code 2E (Lead Service Line Inventory) under the 2021 LCRR. It is a data-and-reporting compliance failure, not an action-level exceedance of lead concentrations.
3. **CWA high violation rates primarily reflect reporting failures**, not documented discharges.
4. **84 of 126 CAA facilities have been evaluated** (using ICIS-AIR FCE+PCE data). ECHO's `AIREvalCnt` counts only FCEs, so it shows only 18 as evaluated; 42 have no evaluation record at all.
5. **Census income/poverty data are from 2019**, not contemporaneous with the 2026 analysis.
6. **ECHO CWPInformalEnfActCount = 0 is a field-level artifact.** The ICIS-NPDES bulk database documents 2,809 informal enforcement actions against 107 USVI NPDES facilities.
7. **Data are a November/December 2026 snapshot** — ECHO is updated regularly.

---

## License and Attribution

| Material | License |
|----------|---------|
| Original code | [MIT License](LICENSE-CODE.md) |
| Written content and figures | [CC BY 4.0](LICENSE.md) |
| EPA ECHO data | U.S. EPA public data (no restrictions) |
| U.S. Census Bureau data | Public domain |

**Author:** Bryan Johns, January 2027  
[bryan.johns@informedwanderer.com](mailto:bryan.johns@informedwanderer.com) | [LinkedIn](https://www.linkedin.com/in/b-johns/) | [Portfolio](https://informedwanderer.com)  
— Fluent in Data. Fluent in Human.
