# USGS Groundwater Level Graph Tool
# Give it any USGS well (site) number and it makes a graph.
# John Fleck, Utton Center, University of New Mexico School of Law
#
# Usage in RStudio:
#   source("general_groundwater.R")        # asks you for a site number
#   plot_well("350534106354703")           # or skip the questions
#   plot_well("350534106354703", start_date = "2010-01-01")
#   plot_well("350534106354703", source = "field")   # hand measurements only
#
# What it does (plain language): it asks the USGS Water Data API what the well
# has, picks one kind of measurement, and draws daily values as a line and
# hand-measured values as dots. The real work lives in usgs_gage_utils.r
# (plot_well, fetch_well_series, plot_well_series).

library(dataRetrieval)
library(tidyverse)
library(lubridate)

source("usgs_gage_utils.r")

# Interactive wrapper: asks for the site number and optional dates.
run_groundwater_analysis <- function() {
  site_no <- str_trim(readline("Enter a USGS well (site) number: "))
  if (site_no == "") stop("No site number provided.")

  info <- suggest_gw_options(site_no)
  if (!nrow(info$availability)) {
    cat("No groundwater data found for site", site_no, "\n")
    return(invisible(NULL))
  }
  cat("\nWhat this well has:\n")
  print(info$summaries)

  start_date <- readline("Start date (YYYY-MM-DD) or blank for earliest: ")
  end_date   <- readline("End date   (YYYY-MM-DD) or blank for latest:   ")

  plot_well(site_no,
            start_date = start_date,
            end_date = if (end_date == "") Sys.Date() else end_date)
}

# Auto-run when sourced in an interactive session
if (interactive()) {
  try(run_groundwater_analysis(), silent = FALSE)
}
