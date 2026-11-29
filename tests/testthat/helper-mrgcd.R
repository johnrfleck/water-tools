# Loads the function definitions from MRGCD_gage.R without running the script.
#
# Plain language: MRGCD_gage.R asks questions and draws a plot as soon as it is
# run, so we cannot simply load it for testing. Instead we read the file, keep
# only the lines that define functions, and run just those in a private
# workspace. The script itself is not changed by the tests.
load_mrgcd <- function(stubs = list()) {
  env <- new.env(parent = globalenv())
  suppressPackageStartupMessages({
    library(dplyr)
    library(ggplot2)
    library(lubridate)
  })
  exprs <- parse(file.path(repo_root(), "MRGCD_gage.R"))
  for (e in exprs) {
    is_fn_def <- is.call(e) && identical(e[[1]], as.name("<-")) &&
      is.call(e[[3]]) && identical(e[[3]][[1]], as.name("function"))
    if (is_fn_def) eval(e, envir = env)
  }
  for (nm in names(stubs)) assign(nm, stubs[[nm]], envir = env)
  env
}

# A stand-in for download.file() that writes a small USBR-style text file
# (one title line, then a tab-separated table) instead of using the network.
fake_usbr_download <- function(lines) {
  function(url, destfile, ...) {
    writeLines(lines, destfile)
    invisible(0L)
  }
}
