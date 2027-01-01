# Between the Reefs

*Forty-four years of federal environmental enforcement. $1.6 billion in required compliance investments. One small island territory.*

An investigation into what the federal environmental enforcement record reveals about infrastructure, regulatory compliance, and the challenges of environmental protection in the U.S. Virgin Islands.

🔗 [Read the published study](https://johbry17.github.io/Between-The-Reefs/reports/overview.html)

## Contents

- [The Research](#the-research-question)
- [Key Findings](#key-findings)
- [Selected Figures](#selected-figures)
- [Research Design](#research-design)
- [Principal Data Sources](#principal-data-sources)
- [Tools and Technologies](#tools-and-technologies)
- [Pipeline and Execution](#pipeline-and-execution)
- [Repository Structure](#repository-structure)
- [Important Limitations](#important-limitations)
- [License and Attribution](#license-and-attribution)
- [Author](#author)

---

## The Research Question

What does four decades of federal environmental enforcement reveal about environmental protection in the U.S. Virgin Islands?

The territory's 87,000 residents are U.S. citizens subject to the same federal environmental framework as the fifty states. The enforcement record — 872 formal enforcement activities across all programs from 1982 to 2026 — tells a specific story: not primarily about bad actors but about a persistent gap between what federal standards require and what a small, remote, chronically under-resourced territory has been able to deliver.

---

## Key Findings

**The enforcement price tag is not in the penalties.** Since 1982, federal agencies have assessed approximately **$17 million in civil penalties** against USVI facilities. Over the same period, they have ordered approximately **$1.6 billion in compliance action costs** — the estimated investment required under consent decrees and administrative orders to bring facilities into compliance. Compliance costs are roughly 100× civil penalties. The gap reflects not regulatory failure but infrastructure reality.

**VIWAPA has been under continuous federal enforcement since 1982** — 31 cases across five programs (CAA, CWA, RCRA, SDWA, TSCA) over 44 years. As of December 2026, four active SDWA enforcement proceedings remain open. The most recent (case 02-2026-8051, FY2026) carries an estimated **$602.9 million** drinking water infrastructure compliance commitment for the St. Croix drinking water plant — roughly $7,000 per USVI resident.

**Half of active USVI water systems have health-based violations.** Of 255 active public water systems in ECHO, 125 (49%) carry current health-based violations. The dominant driver is the **Lead and Copper Rule Revisions of 2021**: 124 of 130 systems with current violations cite LCRR requirements. VIWAPA's two main utilities (serving ~79% of USVI residents) carry violation code **2E — Lead Service Line (LSL) Inventory** — a failure to submit the required inventory of lead service lines in their distribution systems. This is a data-and-reporting compliance failure, not a measured action-level exceedance.

**CWA informal enforcement is not zero.** ECHO's public interface reports zero informal enforcement actions for all USVI CWA facilities — a known field-level artifact. The ICIS-NPDES bulk database documents **2,809 informal enforcement actions** against 107 USVI facilities, including 1,924 by EPA and 885 by state agencies.

**84 of 126 CAA facilities have been evaluated**, not 18 as ECHO's `AIREvalCnt` field suggests. ECHO counts only Formal Compliance Evaluations (FCEs); the ICIS-AIR bulk database also captures Partial Compliance Evaluations (PCEs). Only 42 of 126 USVI CAA facilities have no evaluation record at all.

**The St. Croix refinery legacy continues.** HOVENSA (now Limetree Bay / Ocean Point Terminals / Port Hamilton Refining) has accumulated ~$5.9M in civil penalties and ~$743M in compliance costs since 1992, with active enforcement against successor companies continuing through 2024.

---

## Selected Figures

**Compliance costs dwarf civil penalties**

![Civil penalties and compliance action costs by EPA program](figures/light/penalty_vs_compliance.png#gh-light-mode-only)  
![Civil penalties and compliance action costs by EPA program](figures/dark/penalty_vs_compliance.png#gh-dark-mode-only)  
*Estimated compliance costs—the investments required to address environmental problems—are roughly 100 times the civil penalties assessed by federal agencies. The totals are dominated by HOVENSA ($700M, CAA, 2004) and VIWAPA's St. Croix water plant ($602.9M, SDWA, 2026).*

**VIWAPA under enforcement: 1982–2026**

![Timeline of 31 VIWAPA enforcement cases across five EPA programs](figures/light/viwapa_timeline.png#gh-light-mode-only)  
![Timeline of 31 VIWAPA enforcement cases across five EPA programs](figures/dark/viwapa_timeline.png#gh-dark-mode-only)  
*Thirty-one enforcement cases across five EPA programs over 44 years. Each point represents a case; point size indicates associated compliance costs. The 2026 SDWA case, with an estimated $602.9M compliance commitment, is the largest in the USVI enforcement record.*

**Half of USVI water systems have health-based violations**

![Health-based violation rates by USVI water system category](figures/light/sdwa_violations.png#gh-light-mode-only)  
![Health-based violation rates by USVI water system category](figures/dark/sdwa_violations.png#gh-dark-mode-only)  
*Violation rates are substantial across all three system categories: community (57%), non-transient non-community (69%), and transient (19%). The dominant driver is the Lead and Copper Rule Revisions.*

**Active regulated facilities by census tract**

![Map of active CAA, CWA, and RCRA facilities per 1,000 residents by USVI census tract](figures/light/facility_map.png#gh-light-mode-only)  
![Map of active CAA, CWA, and RCRA facilities per 1,000 residents by USVI census tract](figures/dark/facility_map.png#gh-dark-mode-only)  
*Active regulated facilities per 1,000 residents across the 29 USVI census tracts. St. Thomas commercial areas have the highest concentrations; every tract contains at least one active regulated facility.*

---

## Research Design

| Dimension | Description |
|-----------|-------------|
| **Approach** | Descriptive cross-sectional analysis |
| **Programs** | CAA, CWA, SDWA, RCRA (ECHO) + ICIS FE&C, ICIS-Air, ICIS-NPDES, SDWIS (bulk) |
| **Geography** | U.S. Virgin Islands (FIPS state 78) |
| **Facility universe** | 1,632 unique FRS IDs across four programs |
| **Enforcement universe** | 872 FE&C enforcement activities, 1982–2026 |
| **Spatial scope** | 29 of 32 USVI census tracts (cartographic geometry) |
| **Demographic source** | 2020 Decennial Census of Island Areas (DECENNIALDHCVI2020) |
| **Data retrieved** | ECHO: November 2026; ICIS bulk: December 28, 2026 |

---

## Principal Data Sources

| Source | Provider | Coverage |
|--------|----------|---------|
| EPA ECHO (CAA, CWA, SDWA, RCRA) | U.S. EPA | All USVI facilities in ECHO, November 2026 |
| ICIS-FE&C bulk (`case_downloads.zip`) | U.S. EPA | 872 USVI enforcement activities, 1982–2026 |
| ICIS-Air bulk (`ICIS-AIR_downloads.zip`) | U.S. EPA | 126 USVI CAA facilities, 865 FCE/PCE records |
| ICIS-NPDES bulk (`npdes_downloads.zip`) | U.S. EPA | 390 USVI NPDES facilities, 2,809 informal actions |
| SDWIS bulk (`SDWA_latest_downloads.zip`) | U.S. EPA | 830 USVI water systems, violation records, 2026Q3 |
| 2020 Census of Island Areas (DHC) | U.S. Census Bureau | 32 USVI census tracts; 2020 pop/race, 2019 income/poverty |

Compact USVI-only extracts from the national archives are retained at `data/raw/bulk_extracts/` (35 CSV files). The original national ZIP archives are temporary source material and are not retained. See `data/raw/bulk_extracts/README.md` for provenance.

---

## Tools and Technologies

- **R 4.4.1** — data processing, analysis, and visualization
- **Quarto 1.10** — publication and website rendering
- **R packages:** `echor` (ECHO API), `sf` + `tigris` (spatial), `ggplot2` + `scales` (visualization), `leaflet` (interactive map), `dplyr` + `readr` + `tidyr` + `stringr`, `knitr` + `kableExtra`
- **SCSS/Bootstrap** — Archipelago theme (light and dark variants)

---

## Pipeline and Execution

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

The ordinary pipeline does not require the original national EPA bulk archives — the compact USVI extracts in `data/raw/bulk_extracts/` are sufficient for steps 6–8.

**To re-extract from original archives** (requires `data/raw/echo_bulk/*.zip`):
```bash
Rscript archive/scripts/extract_usvi_bulk.R
Rscript archive/scripts/fix_fec_part2.R
Rscript archive/scripts/fix_npdes_extraction.R
```

Validation scripts (`R/05_data_quality.R`, `R/06_validate_compliance.R`, `R/06b_validate_deeper.R`, `R/07_validation_report.R`) are not part of the production pipeline but document the analytical process.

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
├── data/
│   ├── raw/
│   │   ├── echo_*.csv             # ECHO API data (4 programs)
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

1. **866 SDWA-only water systems cannot be spatially placed** — ECHO provides no coordinates for water systems; the spatial analysis covers only CAA, CWA, and RCRA facilities.
2. **LCR violations are reporting failures, not measured exceedances** — VIWAPA's health-based violation (code 2E) is failure to submit the required lead service line inventory under the 2021 LCRR. No recent tap sampling data is available to characterize current lead levels.
3. **CWA high violation rates primarily reflect reporting failures** — 13 of 21 significant-noncompliance records are DMR non-receipt violations, not documented discharge events.
4. **Compliance action costs are estimated, not independently verified** — The $602.9M VIWAPA SDWA compliance cost is from ICIS-FE&C records; the underlying administrative order document is not retained in this repository.
5. **Civil penalty status** — Assessed penalties are recorded; whether they were collected cannot be determined from available fields.
6. **Census income/poverty data are from 2019**, not contemporaneous with the 2026 analysis.
7. **ECHO CWPInformalEnfActCount = 0 is a field-level artifact** — The ICIS-NPDES bulk database documents 2,809 informal enforcement actions.

---

## License and Attribution

| Material | License |
|----------|---------|
| Original code | [MIT License](LICENSE-CODE.md) |
| Written content and figures | [CC BY 4.0](LICENSE.md) |
| EPA ECHO data | U.S. EPA public data (no restrictions) |
| U.S. Census Bureau data | Public domain |

## Author

**Bryan Johns** · January 2027  
[bryan.johns@informedwanderer.com](mailto:bryan.johns@informedwanderer.com) | [LinkedIn](https://www.linkedin.com/in/b-johns/) | [Portfolio](https://informedwanderer.com)  
— Fluent in Data. Fluent in Human.
