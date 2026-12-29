# EPA ECHO Bulk Data Extracts — USVI Records

## Purpose

This directory contains compact USVI-only extracts from national EPA bulk-download
archives. These files are the analytical inputs for the enforcement and program-detail
investigations documented in the Between the Reefs project.

The original national archives were downloaded on **December 28, 2026** and are
temporary source material. They are not retained in the repository. The files in
this directory are sufficient to reproduce the full analytical pipeline.

To regenerate these extracts from the original national archives, run:

```
Rscript archive/scripts/extract_usvi_bulk.R
Rscript archive/scripts/fix_fec_part2.R
Rscript archive/scripts/fix_npdes_extraction.R
```

The national archives must be present at `data/raw/echo_bulk/` for extraction.
See `data/raw/echo_bulk/data_sources.md` for original download URLs.

---

## Sources and Download Information

| Archive | Source URL | Downloaded |
|---------|-----------|-----------|
| `case_downloads.zip` | https://echo.epa.gov/files/echodownloads/case_downloads.zip | December 28, 2026 |
| `ICIS-AIR_downloads.zip` | https://echo.epa.gov/files/echodownloads/ICIS-AIR_downloads.zip | December 28, 2026 |
| `SDWA_latest_downloads.zip` | https://echo.epa.gov/files/echodownloads/SDWA_latest_downloads.zip | December 28, 2026 |
| `npdes_downloads.zip` | https://echo.epa.gov/files/echodownloads/npdes_downloads.zip | December 28, 2026 |

Reporting vintage: EPA ECHO 2026Q3 (July–September 2026 submission quarter for SDWA);
other archives reflect ECHO database state as of December 2026.

---

## File Inventory

### ICIS-FE&C Enforcement Cases (`case_downloads.zip`)

| File | Rows | Description |
|------|------|-------------|
| `fec_case_facilities_vi.csv` | 1,137 | Case-facility links; 389 unique FRS registry IDs. Geographic filter: STATE_CODE = "VI". Primary identifier for USVI case universe. |
| `fec_case_enforcements_vi.csv` | 872 | Enforcement activity records for all USVI cases. NOTE: STATE_CODE in this table reflects the EPA regional office, not the facility state; filtered via ACTIVITY_ID from fec_case_facilities_vi. |
| `fec_case_conclusions_vi.csv` | 846 | Settlement/conclusion records; includes FED_PENALTY_ASSESSED_AMT, SEP_AMT, COMPLIANCE_ACTION_COST, PRIMARY_LAW. |
| `fec_case_conclusion_dollars_vi.csv` | 846 | Penalty dollar detail per conclusion. |
| `fec_case_conclusion_facilities_vi.csv` | 983 | Conclusion-to-facility linkage. |
| `fec_case_violations_vi.csv` | 857 | Violation type records per case. |
| `fec_case_programs_vi.csv` | 954 | Program affiliations per case (CAA, CWA, SDWA, RCRA, etc.). |
| `fec_case_law_sections_vi.csv` | 968 | Statutory citations per case. |
| `fec_case_milestones_vi.csv` | 2,948 | Compliance schedule milestones. |
| `fec_case_defendants_vi.csv` | 1,100 | Named defendants per case. |
| `fec_case_enforcement_type_vi.csv` | 873 | Enforcement action type codes. |
| `fec_case_relief_sought_vi.csv` | 26 | Relief sought records. |
| `fec_epa_informal_actions_vi.csv` | 0 | EPA informal actions via ICIS-FE&C (no matching records found by REGISTRY_ID). See npdes_informal_enforcement_vi.csv for CWA informal actions. |
| `fec_inspections_vi.csv` | 465 | ICIS-FE&C inspection records; 178 unique registry IDs. |

**Key relational notes:**
- Join key: `ACTIVITY_ID` links fec_case_enforcements to fec_case_facilities, fec_case_conclusions, fec_case_violations, etc.
- `ENF_CONCLUSION_ID` links fec_case_conclusions to fec_case_conclusion_dollars and fec_case_conclusion_facilities.
- `REGISTRY_ID` in fec_case_facilities links to FRS facility identifiers used in other program files.
- One case (ACTIVITY_ID) may have multiple facilities (one-to-many in fec_case_facilities).
- One case may have multiple enforcement conclusions (one-to-many in fec_case_conclusions).
- **Do not sum FED_PENALTY_ASSESSED_AMT across conclusions for the same case without deduplication.**

### ICIS-Air CAA Program (`ICIS-AIR_downloads.zip`)

| File | Rows | Description |
|------|------|-------------|
| `air_facilities_vi.csv` | 126 | All USVI CAA-regulated facilities. Matches ECHO CAA count exactly. |
| `air_fces_pces_vi.csv` | 865 | FCE and PCE evaluation records for 84 of 126 facilities. ECHO AIREvalCnt reflects only Formal Compliance Evaluations (FCEs, ~18 facilities); PCEs are not counted in AIREvalCnt. |
| `air_formal_actions_vi.csv` | 59 | Formal CAA enforcement actions; 24 unique facilities with actions. Includes penalty amounts. |
| `air_informal_actions_vi.csv` | 83 | Informal CAA enforcement actions; 14 unique facilities. |
| `air_violation_history_vi.csv` | 39 | Historical violation records; 23 unique facilities. |
| `air_programs_vi.csv` | 193 | CAA program regulatory linkage records. |

**Key finding:** ECHO's AIREvalCnt counts only FCEs. ICIS-AIR shows 84/126 (67%) of USVI
CAA facilities have been evaluated in some capacity (FCE or PCE). The correct framing
is not "108 of 126 have no evaluation" but rather "42 of 126 have no evaluation record
in ICIS-AIR; 84 have been evaluated; ECHO AIREvalCnt counts only FCEs."

### SDWIS Drinking Water (`SDWA_latest_downloads.zip`)

| File | Rows | Description |
|------|------|-------------|
| `sdwa_pub_water_systems_vi.csv` | 830 | All USVI water systems as of 2026Q3. 52 active (PWS_ACTIVITY_CODE = "A"), 778 inactive. Note: ECHO API shows 255 "active" systems — discrepancy reflects different active/inactive classification methodology between ECHO and primacy agency reporting. Main VIWAPA systems (VI0000097, VI0000443) are "A" in bulk. |
| `sdwa_violations_enforcement_vi.csv` | 3,061 | Historical and current violation records. 38 currently open/unaddressed violations. |
| `sdwa_lcr_samples_vi.csv` | 136 | Lead and Copper Rule 90th-percentile sampling data. 118 PB90 (lead) records for 52 systems; 18 CU90 (copper). Most records through 2008; limited recent data. |
| `sdwa_ref_code_values.csv` | 2,376 | Complete reference code lookup table (retained in full). Key codes: violation code 2E = LSL Inventory; 4G = LSL Reporting; 51 = Initial Tap Sampling. Rule 350 = LCR original; 351 = LCRR 2021; 352 = LCRI. |
| `sdwa_facilities_vi.csv` | 5,946 | SDWA facility-level data (multiple records per PWSID across facility types). |
| `sdwa_site_visits_vi.csv` | 37 | Sanitary survey and site visit records. |

**LCR violation subtypes (from bulk data):**
VIWAPA STT (VI0000443) and STX (VI0000097) carry violation code **2E (LSL Inventory)**
under rule 351 (Lead and Copper Rule Revisions, 2021). This is a failure to complete
or submit the required lead service line inventory — not an action-level exceedance.
Status is "Addressed" (enforcement response exists) but not "Resolved."

### ICIS-NPDES Clean Water Act (`npdes_downloads.zip`)

| File | Rows | Description |
|------|------|-------------|
| `npdes_facilities_vi.csv` | 390 | All USVI NPDES facilities (STATE_CODE = "VI"). |
| `npdes_permits_vi.csv` | 604 | Permit records; uses EXTERNAL_PERMIT_NMBR (not NPDES_ID) as the permit identifier. |
| `npdes_formal_enforcement_vi.csv` | 251 | Formal enforcement actions; includes FED_PENALTY_ASSESSED_AMT. |
| `npdes_informal_enforcement_vi.csv` | 2,809 | Informal enforcement actions: 1,924 EPA + 885 State. Dominant types: Letters of Violation/Warning (2,178). **KEY FINDING: The ECHO API field CWPInformalEnfActCount = 0 for all facility search records is a data quality limitation, not a genuine zero.** |
| `npdes_cs_violations_vi.csv` | 182 | Compliance schedule violations. |
| `npdes_ps_violations_vi.csv` | 9 | Permit schedule violations. |
| `npdes_se_violations_vi.csv` | 980 | Schedule event violations. |
| `npdes_inspections_vi.csv` | 2,682 | Inspection records. |
| `npdes_qncr_history_vi.csv` | 9,469 | Quarterly noncompliance review history. |

---

## Critical Analytical Notes

### Double-counting caution (FE&C penalties)
One enforcement case may have multiple settlements (ENF_CONCLUSION_IDs). To calculate
total penalties per case, sum `FED_PENALTY_ASSESSED_AMT` across conclusions within
each ACTIVITY_ID, then sum across cases. Do not sum the TOTAL_PENALTY_ASSESSED_AMT
in fec_case_enforcements.csv directly if conclusions are also being used.

### ECHO vs. bulk discrepancies
ECHO point-in-time snapshots reflect current compliance status. The bulk data
provides historical depth that ECHO summary fields do not expose:
- ECHO AIREvalCnt undercounts evaluations (excludes PCEs)
- ECHO CWPInformalEnfActCount = 0 is a field-level artifact
- ECHO shows 255 active SDWA systems; bulk (2026Q3) shows 52 — different active definitions

### VIWAPA enforcement history
VIWAPA appears as a defendant in enforcement actions across all four programs
dating back to 1982. Active SDWA enforcement proceedings were ongoing as of
December 2026 (cases 02-2025-8013, 02-2025-8056, 02-2026-8051, 02-2026-8088).

### Ritz-Carlton multi-program enforcement
The Ritz-Carlton has enforcement actions under three different federal programs:
- SDWA: Cases 02-2005-8116, 02-2006-8418, 02-2012-8052 (small penalties)
- CWA: Cases 02-2023-3004 (UAO), 02-2023-3301 ($29,986.50 + $27,000 SEP)
- CAA: Case 02-2026-1007 ($349,600 + $90,600 compliance action)
Registry IDs differ across cases; primary AIR registry: 110038107250.
