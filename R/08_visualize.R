# R/08_visualize.R
# Generate publication figures for Between the Reefs.
#
# Purpose:  Create all chart and map exports for the Quarto website.
#           Produces light and dark PNG versions of every figure.
#
# Inputs:   data/processed/validation_*.csv
#           data/processed/tract_analysis.rds  (sf, requires sf package)
#           data/processed/tract_analysis_table.csv
#           data/processed/facility_master.csv
#           data/processed/fec_cases_vi.csv     (from 09_analyze_enforcement.R)
#           data/raw/bulk_extracts/fec_case_facilities_vi.csv
#
# Outputs:  figures/light/*.png
#           figures/dark/*.png
#
# Run after: 02_clean_echo.R, 03_retrieve_census.R, 04_spatial_join.R,
#            07b_save_validation_tables.R, 09_analyze_enforcement.R
#
# Theme notes: Palettes match the Archipelago light/dark SCSS theme in
#   reports/themes/.  See plot-styling-guide.md for the canonical palette
#   definitions and theme function recipe.

library(dplyr)
library(readr)
library(tidyr)
library(stringr)
library(ggplot2)
library(scales)
library(sf)

# ---- Output directories ----
dir.create("figures/light", recursive = TRUE, showWarnings = FALSE)
dir.create("figures/dark",  recursive = TRUE, showWarnings = FALSE)

# ---- Load data ----
sdwa_by_type <- read_csv("data/processed/validation_sdwa_by_type.csv",    show_col_types = FALSE)
cwa_by_type  <- read_csv("data/processed/validation_cwa_by_type.csv",      show_col_types = FALSE)
sdwa_contam  <- read_csv("data/processed/validation_sdwa_contaminants.csv", show_col_types = FALSE)
tract_tbl    <- read_csv("data/processed/tract_analysis_table.csv",         show_col_types = FALSE)
tracts_sf    <- readRDS("data/processed/tract_analysis.rds")
fec_cases    <- read_csv("data/processed/fec_cases_vi.csv",                 show_col_types = FALSE)
fac_links    <- read_csv("data/raw/bulk_extracts/fec_case_facilities_vi.csv", show_col_types = FALSE)

# ---- Archipelago palette definitions ----
# Source: reports/themes/plot-styling-guide.md

pal_light <- list(
  series1   = "#1a3a52",   # deep navy
  series2   = "#2d7d8e",   # sea-glass teal
  series3   = "#c0634a",   # muted coral
  accent    = "#c0634a",
  muted     = "#a0968a",   # warm grey
  reference = "#7a7368",
  bg        = "#f4f1eb",   # limestone page background
  panel     = "#f4f1eb",
  grid      = "#ddd8d0",
  text      = "#252320"
)

pal_dark <- list(
  series1   = "#5bbcc9",   # sea-glass teal
  series2   = "#7ab8c8",   # lighter teal
  series3   = "#d4845e",   # warm coral
  accent    = "#d4845e",
  muted     = "#7a7068",
  reference = "#5a5248",
  bg        = "#0d1e2b",   # deep ocean night
  panel     = "#132535",
  grid      = "#1f3348",
  text      = "#ddd8d0"
)

# Shared theme builder (from plot-styling-guide.md)
make_theme <- function(pal, base_size = 11) {
  theme_minimal(base_size = base_size) +
    theme(
      text              = element_text(color = pal$text),
      plot.background   = element_rect(fill = pal$panel, color = NA),
      panel.background  = element_rect(fill = pal$panel, color = NA),
      panel.grid.major  = element_line(color = pal$grid, linewidth = 0.5),
      panel.grid.minor  = element_blank(),
      axis.text         = element_text(color = pal$text, size = rel(0.85)),
      axis.title        = element_text(color = pal$text, size = rel(0.9)),
      plot.title        = element_text(color = pal$text, face = "bold",
                                       size = rel(1.2), margin = margin(b = 4)),
      plot.subtitle     = element_text(color = pal$muted, size = rel(1.0),
                                       margin = margin(b = 8)),
      plot.caption      = element_text(color = pal$muted, size = rel(0.72),
                                       hjust = 0, margin = margin(t = 8)),
      legend.background = element_rect(fill = pal$panel, color = NA),
      legend.key        = element_rect(fill = pal$panel, color = NA),
      legend.text       = element_text(color = pal$text, size = rel(0.85)),
      legend.title      = element_text(color = pal$text, size = rel(0.85),
                                       face = "bold"),
      strip.text        = element_text(color = pal$text, face = "bold",
                                       size = rel(0.9)),
      strip.background  = element_rect(fill = pal$grid, color = NA),
      plot.margin       = margin(14, 16, 10, 14)
    )
}

# ======================================================================
# Chart 1: SDWA health-based violation rates by water system type
# ======================================================================
# Shows the share of active systems with health-based violations, broken
# down by PWS type (community, non-transient non-community, transient).
# Community systems are the most policy-relevant (they serve permanent
# residents); NTNC includes schools, offices; TNC includes hotels.
# Using health_viol (HealthFlag) rather than any/current violation because
# health-based is the most defensible public-health indicator.

plot_sdwa_violations <- function(pal) {
  plot_data <- sdwa_by_type |>
    mutate(
      type_label = case_when(
        pws_type == "Community water system"             ~ "Community\n(serves residents year-round)",
        pws_type == "Non-Transient non-community system" ~ "Non-Transient Non-Community\n(schools, offices)",
        pws_type == "Transient non-community system"     ~ "Transient Non-Community\n(hotels, marinas)",
        TRUE ~ pws_type
      ),
      type_label = factor(type_label, levels = c(
        "Transient Non-Community\n(hotels, marinas)",
        "Community\n(serves residents year-round)",
        "Non-Transient Non-Community\n(schools, offices)"
      )),
      pct_health  = health_viol / n * 100,
      pct_no_viol = (n - health_viol) / n * 100
    )

  ggplot(plot_data, aes(y = type_label)) +
    geom_col(aes(x = 100), fill = pal$grid, width = 0.6) +
    geom_col(aes(x = pct_health), fill = pal$series1, width = 0.6) +
    geom_text(
      aes(x = pct_health,
          label = paste0(round(pct_health, 0), "%\n(", health_viol, " of ", n, ")")),
      hjust  = -0.1,
      size   = 3.2,
      color  = pal$text,
      lineheight = 0.9
    ) +
    scale_x_continuous(
      labels = label_number(suffix = "%"),
      limits = c(0, 110),
      expand = expansion(mult = c(0, 0))
    ) +
    labs(
      title    = "Half of USVI water systems have health-based violations",
      subtitle = "Active systems with health-based compliance failures | n\u2009=\u2009255 total active systems",
      x        = "Share of active systems with health-based violation (%)",
      y        = NULL,
      caption  = paste0(
        "Source: EPA ECHO SDWA, retrieved November 2026. Health-based violations (HealthFlag) include\n",
        "MCL, treatment technique, and Lead and Copper Rule failures. Dominant driver across all\n",
        "system types: Lead and Copper Rule Revisions (rule code 5200). See Analysis for detail."
      )
    ) +
    make_theme(pal, base_size = 11) +
    theme(
      panel.grid.major.y = element_blank(),
      panel.grid.major.x = element_line(color = pal$grid)
    )
}

# ======================================================================
# Chart 2: LCR contaminant breakdown
# ======================================================================
# Shows which regulatory rules are driving current violations in SDWA.
# Source: SDWAContaminantsInCurViol field, parsed in 07b_save_validation_tables.R.
# Lead and Copper Rule Revisions (5200) dominates at 124 systems.
# Systems may have violations under multiple rules; counts exceed unique systems.

plot_lcr_summary <- function(pal) {
  plot_data <- sdwa_contam |>
    mutate(
      rule_label = str_to_title(rule_desc),
      rule_label = factor(rule_label, levels = rev(rule_label))
    )

  fill_colors <- c(
    "Lead And Copper Rule Revisions" = pal$series1,
    "Revised Total Coliform Rule"    = pal$series2,
    "Public Notice"                  = pal$muted,
    "Lead And Copper Rule"           = pal$series1,
    "Consumer Confidence Rule"       = pal$muted
  )

  plot_data$bar_fill <- fill_colors[plot_data$rule_label]
  plot_data$bar_fill[is.na(plot_data$bar_fill)] <- pal$muted

  ggplot(plot_data, aes(x = n_systems, y = rule_label)) +
    geom_col(aes(fill = rule_label), width = 0.65, show.legend = FALSE) +
    geom_text(
      aes(label = n_systems),
      hjust = -0.3,
      size  = 3.5,
      color = pal$text
    ) +
    scale_fill_manual(values = setNames(plot_data$bar_fill, plot_data$rule_label)) +
    scale_x_continuous(
      limits = c(0, 150),
      expand = expansion(mult = c(0, 0))
    ) +
    labs(
      title    = "Lead and Copper Rule dominates current water system violations",
      subtitle = "Rules cited in current violations | 255 active water systems",
      x        = "Number of water systems",
      y        = NULL,
      caption  = paste0(
        "Source: EPA ECHO SDWA SDWAContaminantsInCurViol field, November 2026.\n",
        "One system may have violations under multiple rules; counts exceed unique systems\n",
        "with current violations (130). LCR violations include monitoring, treatment technique,\n",
        "and action-level failures \u2014 ECHO data does not distinguish sub-types."
      )
    ) +
    make_theme(pal, base_size = 11) +
    theme(panel.grid.major.y = element_blank())
}

# ======================================================================
# Chart 3: CWA violation rates by permit type (lollipop)
# ======================================================================
# Shows the share of active permitted facilities with violation flags, by
# permit type. Excludes "Unpermitted Facility" (unreliable compliance data)
# and "Associated Permit Record" (compliance driven by primary permit).
# The critically important caveat: for NPDES individual permits, most of
# the 88.5% violation rate reflects DMR non-receipt (failure to file
# monitoring reports), NOT documented discharge limit exceedances.
# Only 6 of 21 SNC records involve actual effluent violations.

plot_cwa_by_type <- function(pal) {
  plot_data <- cwa_by_type |>
    filter(!str_detect(permit_type, "Unpermitted|Associated")) |>
    mutate(
      type_label = case_when(
        str_detect(permit_type, "NPDES Individual") ~
          paste0("NPDES Individual permit\n(n\u2009=\u2009", n_active, " active)"),
        str_detect(permit_type, "Individual State") ~
          paste0("Individual State permit\n(n\u2009=\u2009", n_active, " active)"),
        str_detect(permit_type, "General") ~
          paste0("General permit\n(n\u2009=\u2009", n_active, " active)"),
        TRUE ~ permit_type
      ),
      type_label = factor(type_label, levels = rev(type_label[order(pct_viol_active)]))
    )

  ggplot(plot_data, aes(x = pct_viol_active, y = type_label)) +
    geom_segment(
      aes(x = 0, xend = pct_viol_active, yend = type_label),
      linewidth = 1.5,
      color = pal$grid
    ) +
    geom_point(size = 6, color = pal$series1) +
    geom_text(
      aes(label = paste0(pct_viol_active, "%")),
      hjust  = -0.6,
      size   = 3.5,
      color  = pal$text,
      fontface = "bold"
    ) +
    scale_x_continuous(
      labels = label_number(suffix = "%"),
      limits = c(0, 115),
      expand = expansion(mult = c(0, 0))
    ) +
    labs(
      title    = "NPDES permit holders show high nominal violation rates",
      subtitle = "Active CWA-permitted facilities with violation flag | excludes unpermitted facilities",
      x        = "Share of active facilities with violation flag (%)",
      y        = NULL,
      caption  = paste0(
        "Source: EPA ECHO CWA, retrieved November 2026. ViolFlag reflects any recorded noncompliance\n",
        "in ECHO. For NPDES individual permits, 13 of 21 significant-noncompliance records are DMR\n",
        "non-receipt violations (failure to file monitoring reports); only 6 involve documented\n",
        "effluent limit exceedances. Unpermitted facilities (n\u2009=\u200994) excluded: compliance\n",
        "data unreliable for facilities not holding NPDES permits."
      )
    ) +
    make_theme(pal, base_size = 11) +
    theme(panel.grid.major.y = element_blank())
}

# ======================================================================
# Chart 4: Active facility density by census tract (choropleth map)
# ======================================================================
# Shows active non-SDWA facilities (CAA + CWA + RCRA) per 1,000 residents
# by 2020 census tract. SDWA systems are excluded because they represent a
# substantively different category (public water utilities) and cannot be
# spatially placed (no ECHO coordinates for SDWA records).
# 29 of 32 USVI tracts have cartographic boundary geometry; 3 special
# (990000-series) tracts covering water/uninhabited areas are excluded.
# 26 facilities with valid USVI coordinates were not matched to any tract
# (coastal/shoreline locations outside polygon boundaries).

plot_facility_map <- function(pal) {
  map_data <- tracts_sf |>
    filter(!is.na(total_pop), total_pop > 0) |>
    mutate(
      display_rate = if_else(total_pop > 0, n_fac_non_sdwa * 1000 / total_pop, NA_real_),
      island = coalesce(island, "Unknown")
    )

  # Island label positions (approximate centroids per island)
  island_labels <- data.frame(
    lon   = c(-64.925, -64.73, -64.75),
    lat   = c(18.343,  18.337, 17.73),
    label = c("St. Thomas", "St. John", "St. Croix")
  )

  ggplot(map_data) +
    geom_sf(aes(fill = display_rate), color = pal$bg, linewidth = 0.4) +
    annotate(
      "text",
      x = island_labels$lon, y = island_labels$lat,
      label = island_labels$label,
      color = pal$text,
      size  = 3.2,
      fontface = "italic",
      alpha = 0.75
    ) +
    scale_fill_gradient(
      low      = paste0(pal$series1, "20"),   # very transparent
      high     = pal$series1,
      na.value = pal$muted,
      name     = "Facilities\nper 1,000\nresidents",
      labels   = label_number(accuracy = 0.1),
      guide    = guide_colorbar(barheight = 8, barwidth = 1)
    ) +
    coord_sf(expand = FALSE) +
    labs(
      title    = "Active regulated facilities by census tract",
      subtitle = "Active CAA + CWA + RCRA facilities per 1,000 residents | 29 census tracts",
      caption  = paste0(
        "Source: EPA ECHO; 2020 Decennial Census of Island Areas. Active non-SDWA facilities\n",
        "per 1,000 tract residents. 26 coastal facilities (3.4%) unmatched to tracts excluded.\n",
        "866 SDWA-only water systems cannot be spatially placed (no ECHO coordinates)."
      )
    ) +
    make_theme(pal, base_size = 10) +
    theme(
      axis.text   = element_blank(),
      axis.title  = element_blank(),
      panel.grid  = element_blank(),
      legend.position = "right"
    )
}

# ======================================================================
# Chart 5: Median household income vs. facility density scatter
# ======================================================================
# Environmental justice context: do lower-income tracts host more regulated
# facilities? Color by island to control for island-level confounding.
# Income reference year: 2019 (from 2020 USVI Decennial Census DHC instrument).
# Caution: 29 data points; no inferential statistics are warranted.

plot_income_density <- function(pal) {
  scatter_data <- tract_tbl |>
    filter(!is.na(median_hhinc), !is.na(active_per_1000), total_pop > 0) |>
    mutate(island = coalesce(island, "Unknown"))

  island_colors <- c(
    "St. Thomas" = pal$series1,
    "St. Croix"  = pal$series2,
    "St. John"   = pal$series3,
    "Unknown"    = pal$muted
  )

  ggplot(scatter_data, aes(x = median_hhinc, y = active_per_1000, color = island)) +
    geom_point(size = 3.5, alpha = 0.9) +
    scale_color_manual(values = island_colors, name = "Island") +
    scale_x_continuous(
      labels = label_dollar(scale = 1/1000, suffix = "k"),
      name   = "Median household income, 2019"
    ) +
    scale_y_continuous(
      labels = label_number(accuracy = 0.1),
      name   = "Active non-SDWA facilities per 1,000 residents"
    ) +
    labs(
      title    = "Facility concentration by tract income and island",
      subtitle = "Active CAA + CWA + RCRA facilities relative to 2019 median income | n\u2009=\u200929 tracts",
      caption  = paste0(
        "Sources: EPA ECHO; 2020 Decennial Census of Island Areas (DECENNIALDHCVI2020).\n",
        "Income data reference year: 2019. Each point = one census tract (29 of 32 have geometry).\n",
        "No inferential statistics warranted at n\u2009=\u200929."
      )
    ) +
    make_theme(pal, base_size = 11) +
    theme(legend.position = "top")
}

# ======================================================================
# Chart 5: Penalty vs. compliance cost by program
# ======================================================================
# Civil penalties are the administrative cost of noncompliance.
# Compliance action costs are the estimated investment required to fix
# the underlying environmental problem. For the USVI, compliance costs
# are roughly 100× the civil penalties — concentrated in two facilities
# (HOVENSA $700M CAA; VIWAPA STX $602.9M SDWA).
# CERCLA cases are excluded (no civil penalties; compliance costs only).
# Note: compliance costs are estimated amounts from administrative orders,
# not necessarily amounts spent or verified independently.

plot_penalty_vs_compliance <- function(pal) {
  plot_data <- fec_cases |>
    filter(!is.na(primary_law), primary_law %in% c("CAA", "CWA", "RCRA", "SDWA")) |>
    group_by(primary_law) |>
    summarise(
      civil_penalties   = sum(best_fed_penalty,     na.rm = TRUE),
      compliance_costs  = sum(total_compliance_cost, na.rm = TRUE),
      .groups = "drop"
    ) |>
    pivot_longer(
      cols      = c(civil_penalties, compliance_costs),
      names_to  = "type",
      values_to = "amount"
    ) |>
    mutate(
      type_label = if_else(type == "civil_penalties",
                           "Civil penalties", "Compliance costs"),
      type_label = factor(type_label, levels = c("Civil penalties", "Compliance costs")),
      program    = factor(primary_law, levels = c("CAA", "RCRA", "CWA", "SDWA"))
    )

  ggplot(plot_data, aes(x = amount, y = program, fill = type_label)) +
    geom_col(position = "dodge", width = 0.65) +
    geom_text(
      aes(
        label = if_else(
          amount >= 1e6,
          paste0("$", round(amount / 1e6, 0), "M"),
          if_else(amount >= 1e3, paste0("$", round(amount / 1e3, 0), "K"), "$0")
        )
      ),
      position = position_dodge(width = 0.65),
      hjust    = -0.1,
      size     = 3,
      color    = pal$text
    ) +
    scale_x_continuous(
      labels = label_dollar(scale = 1 / 1e6, suffix = "M"),
      limits = c(0, 1.15e9),
      expand = expansion(mult = c(0, 0))
    ) +
    scale_fill_manual(
      values = c("Civil penalties"  = pal$series3,
                 "Compliance costs" = pal$series1),
      name = NULL
    ) +
    labs(
      title    = "Compliance costs dwarf civil penalties across all programs",
      subtitle = "Cumulative historical amounts (all years) | four major EPA programs",
      x        = "Amount (USD millions)",
      y        = NULL,
      caption  = paste0(
        "Source: EPA ICIS-FE\u0026C bulk data, December 2026. Civil penalties = FED_PENALTY_ASSESSED_AMT\n",
        "(assessed; collection status unknown). Compliance costs = COMPLIANCE_ACTION_COST from\n",
        "settlement records (estimated cost of compliance schedules ordered under consent\n",
        "decrees and UAOs; not independently verified). CAA compliance costs dominated by HOVENSA\n",
        "$700M (2004); SDWA by VIWAPA STX $602.9M (2026). CERCLA, TSCA, and other programs excluded."
      )
    ) +
    make_theme(pal, base_size = 11) +
    theme(
      panel.grid.major.y = element_blank(),
      legend.position    = "top"
    )
}

# ======================================================================
# Chart 6: VIWAPA 44-year enforcement timeline
# ======================================================================
# VIWAPA has been a named defendant in 31 federal enforcement cases across
# CAA, CWA, RCRA, SDWA, and TSCA from 1982 to 2026. This chart shows each
# case as a point, colored by program and sized by compliance cost.
# Cases with no compliance cost are shown at minimum size.
# The 2026 SDWA case ($602.9M) is explicitly annotated.

plot_viwapa_timeline <- function(pal) {
  viwapa_act_ids <- fac_links |>
    filter(str_detect(FACILITY_NAME, "WATER.*POWER|WAPA")) |>
    pull(ACTIVITY_ID) |>
    unique()

  timeline_data <- fec_cases |>
    filter(ACTIVITY_ID %in% viwapa_act_ids) |>
    mutate(
      fy_num  = as.integer(FISCAL_YEAR),
      program = coalesce(primary_law, "Unknown"),
      comp_cost_m = coalesce(total_compliance_cost, 0) / 1e6,
      point_size  = pmax(comp_cost_m, 1),
      is_large    = comp_cost_m > 50
    ) |>
    filter(!is.na(fy_num))

  program_colors <- c(
    "CAA"   = pal$series1,
    "CWA"   = pal$series2,
    "SDWA"  = pal$series3,
    "RCRA"  = pal$muted,
    "TSCA"  = pal$reference,
    "Unknown" = pal$muted
  )

  ggplot(timeline_data, aes(x = fy_num, y = program, color = program, size = point_size)) +
    geom_jitter(width = 0, height = 0.15, alpha = 0.85) +
    geom_text(
      data  = timeline_data |> filter(is_large),
      aes(
        label = paste0("$", round(comp_cost_m, 0), "M\ncompliance\ncost"),
        y     = program
      ),
      nudge_y    = 0.4,
      size       = 2.6,
      lineheight = 0.85,
      color      = pal$text,
      fontface   = "bold"
    ) +
    scale_color_manual(values = program_colors, guide = "none") +
    scale_size_continuous(
      range  = c(2, 14),
      name   = "Compliance\ncost ($M)",
      breaks = c(1, 10, 100, 603),
      labels = c("< $1M", "$10M", "$100M", "$603M")
    ) +
    scale_x_continuous(
      name   = "Enforcement case fiscal year",
      breaks = seq(1980, 2030, by = 10),
      minor_breaks = NULL
    ) +
    labs(
      title    = "VIWAPA under federal enforcement: 1982\u20132026",
      subtitle = "31 enforcement cases across five EPA programs | point size = compliance cost",
      y        = NULL,
      caption  = paste0(
        "Source: EPA ICIS-FE\u0026C bulk data, December 2026. Each point = one enforcement case.\n",
        "Programs: CAA (Clean Air Act), CWA (Clean Water Act), SDWA (Safe Drinking Water Act),\n",
        "RCRA (hazardous waste), TSCA (toxic substances). Compliance costs are estimated amounts\n",
        "ordered in administrative orders and consent decrees. 2026 SDWA case (02-2026-8051): $602.9M."
      )
    ) +
    make_theme(pal, base_size = 11) +
    theme(
      panel.grid.major.x = element_line(color = pal$grid, linewidth = 0.5),
      panel.grid.major.y = element_line(color = pal$grid, linewidth = 0.3),
      legend.position    = "right"
    )
}

# ======================================================================
# Save all figures (light + dark)
# ======================================================================

save_both <- function(stem, plot_fn, width = 8.5, height = 5.5) {
  p_light <- plot_fn(pal_light)
  p_dark  <- plot_fn(pal_dark)
  ggsave(paste0("figures/light/", stem, ".png"),
         p_light, width = width, height = height, dpi = 150, bg = pal_light$bg)
  ggsave(paste0("figures/dark/",  stem, ".png"),
         p_dark,  width = width, height = height, dpi = 150, bg = pal_dark$bg)
  cat("  ", stem, "\n")
}

cat("Generating figures...\n")
save_both("sdwa_violations",         plot_sdwa_violations,          width = 8.5, height = 4.5)
save_both("lcr_summary",             plot_lcr_summary,              width = 7.5, height = 4)
save_both("cwa_permit_types",        plot_cwa_by_type,              width = 8,   height = 4)
save_both("penalty_vs_compliance",   plot_penalty_vs_compliance,    width = 9,   height = 5)
save_both("viwapa_timeline",         plot_viwapa_timeline,          width = 10,  height = 5)

# Map: wider/taller for the three-island geography
cat("  facility_map (slow - loading sf)\n")
p_map_light <- plot_facility_map(pal_light)
p_map_dark  <- plot_facility_map(pal_dark)
ggsave("figures/light/facility_map.png", p_map_light, width = 9, height = 6, dpi = 150, bg = pal_light$bg)
ggsave("figures/dark/facility_map.png",  p_map_dark,  width = 9, height = 6, dpi = 150, bg = pal_dark$bg)

cat("\nAll figures saved to figures/light/ and figures/dark/\n")
cat("Files:\n")
cat("  sdwa_violations.png        — SDWA health-based violation rates by system type\n")
cat("  lcr_summary.png            — Lead and Copper Rule violation breakdown\n")
cat("  cwa_permit_types.png       — CWA violation rates by permit type\n")
cat("  penalty_vs_compliance.png  — Civil penalties vs. compliance costs by program\n")
cat("  viwapa_timeline.png        — VIWAPA 44-year enforcement timeline\n")
cat("  facility_map.png           — Choropleth of active facility density by tract\n")
