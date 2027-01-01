# Between the Reefs

**TL;DR:** The U.S. Virgin Islands has accumulated roughly $1.6 billion in federal environmental compliance commitments since 1982 — not in fines, but in infrastructure investment ordered under consent decrees. The territory's public utility has been under continuous EPA enforcement across five programs for 44 years, with the most recent action requiring an estimated $602.9 million in drinking water infrastructure upgrades.

---

## Project Links

- **[Published project](https://johbry17.github.io/Between-The-Reefs/)** — four-page Quarto data journalism publication
- **[Overview](https://johbry17.github.io/Between-The-Reefs/reports/overview.html)** — central narrative
- **[Analysis](https://johbry17.github.io/Between-The-Reefs/reports/analysis.html)** — enforcement history and program findings
- **[GitHub repository](https://github.com/johbry17/Between-the-Reefs)** — full pipeline and data

---

## Project Overview

The U.S. Virgin Islands is an American territory of roughly 87,000 people subject to the same federal environmental framework as the fifty states. This project asks: what does the full EPA enforcement record — not just the public compliance snapshot, but 44 years of bulk enforcement data — reveal about environmental regulation in a small, remote, chronically under-resourced jurisdiction?

The project combines ECHO API data (current compliance status across four programs: Clean Air Act, Clean Water Act, Safe Drinking Water Act, and RCRA) with historical ICIS bulk extracts downloaded from national EPA archives in December 2026. The bulk data — 35 CSV files covering enforcement cases, CAA evaluations, NPDES violations, and SDWA systems — reveals a substantially richer picture than the public-facing database alone.

The central finding is about scale: federal agencies have assessed approximately $17 million in civil penalties against USVI facilities since 1982. Over the same period, they have ordered approximately $1.6 billion in compliance action costs — the estimated investment required to actually fix the environmental infrastructure. For a territory this size, compliance costs are roughly 100× penalties. The largest commitments: $700 million for the St. Croix refinery (HOVENSA, 2004 CAA consent decree) and $602.9 million for VIWAPA's St. Croix drinking water plant (2026 SDWA Unilateral Administrative Order).

The drinking water story is the most consequential. Both of VIWAPA's main public utilities — serving roughly 79% of USVI residents — carry current health-based violations under the 2021 Lead and Copper Rule Revisions. The specific violation is code 2E: failure to submit the required lead service line inventory. It is a data-and-reporting compliance failure, not a measured lead concentration exceedance, but it is treated as health-based because knowing where lead pipes are is the prerequisite for corrosion control and service line replacement planning. As of late 2026, four active SDWA enforcement proceedings remain open against VIWAPA.

The project also documents several significant data quality issues in the ECHO public interface: the facility search endpoint reports zero informal CWA enforcement actions for all USVI facilities (the bulk data contains 2,809); ECHO's CAA evaluation count undercounts by 66 evaluated facilities (it counts only Formal Compliance Evaluations, missing Partial Compliance Evaluations).

---

## Gallery

**Compliance costs dwarf civil penalties**

![Paired bar chart comparing civil penalties versus compliance action costs by regulatory program. For every program, compliance costs — the investment required to fix the underlying environmental problem — are orders of magnitude larger than the civil penalties that show up in headline enforcement numbers. The SDWA bar is dominated by VIWAPA's 2026 $602.9M drinking water infrastructure commitment.](figures/light/penalty_vs_compliance.png)

*Civil penalties are what agencies assess for regulatory failure. Compliance costs are what it takes to fix the problem. The gap between them is the story.*

**VIWAPA under federal enforcement: 44 years**

![Timeline of VIWAPA enforcement cases from 1982 to 2026, plotted by year and regulatory program. Each point is one enforcement case, sized by compliance cost. Early cases address air quality and chemical storage; mid-period cases address wastewater discharges; recent cases address drinking water safety. The 2026 SDWA case is the largest compliance commitment dot.](figures/light/viwapa_timeline.png)

*The territory's essential public utility has been a named defendant in federal enforcement cases across every major environmental program for more than four decades.*

**Health-based violations in USVI water systems**

![Horizontal bar chart showing health-based violation rates by water system type. Community water systems (57%), non-transient non-community systems such as schools and offices (69%), and transient systems like hotels (19%) all show substantial rates. The dominant driver across all categories: Lead and Copper Rule Revisions.](figures/light/sdwa_violations.png)

*Nearly half of active USVI water systems carry health-based compliance failures. The dominant driver is the 2021 Lead and Copper Rule Revisions — specifically, failures to complete required lead service line inventories.*

**Active regulated facilities by census tract**

![Choropleth map of 29 USVI census tracts showing active non-SDWA regulated facilities per 1,000 residents. Darker tracts in the St. Thomas commercial corridor and near the Christiansted area on St. Croix show the highest facility concentrations.](figures/light/facility_map.png)

*All 29 USVI census tracts with boundary geometry contain at least one active regulated facility. The meaningful geographic question is intensity, not presence.*

---

## References

- **[EPA ECHO](https://echo.epa.gov/)** — Enforcement and Compliance History Online (facility-level compliance data, all four programs)
- **[EPA ICIS bulk downloads](https://echo.epa.gov/tools/data-downloads)** — ICIS-FE&C, ICIS-Air, ICIS-NPDES, SDWIS national archives (December 2026)
- **[2020 Decennial Census of Island Areas](https://www.census.gov/data/datasets/2020/dec/2020-island-areas.html)** — USVI tract-level demographics
- **[EPA Region 2 enforcement news](https://www.epa.gov/newsreleases/epa-fines-ritz-carlton-resort-st-thomas-usvi-violations-clean-water-act)** — 2023 Ritz-Carlton CWA press release (source document in repository)
- **[Lead and Copper Rule Revisions (LCRR)](https://www.epa.gov/ground-water-and-drinking-water/lead-and-copper-rule-revisions)** — 2021 LCRR documentation
- **echor R package** — ECHO API wrapper for data retrieval
- **sf, tigris R packages** — Spatial analysis and Census boundary files
