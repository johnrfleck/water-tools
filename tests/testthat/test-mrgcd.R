# Offline tests for MRGCD_gage.R: reading the USBR text file and averaging to
# daily flows. No network: download.file() is replaced with a stand-in.

usbr_lines <- c(
  "MRGCD gage TEST",
  "Year\tMonth\tDay\tTime\tDischarge (cfs)",
  "2024\t1\t1\t0\t100",
  "2024\t1\t1\t30\t200",
  "2024\t1\t1\t100\tM",
  "2024\t1\t1\t1230\t300",
  "2024\t12\t31\t2330\t50"
)

test_that("fetch_mrgcd_gage() parses timestamps and discharge, treating M as missing", {
  m <- load_mrgcd(list(download.file = fake_usbr_download(usbr_lines)))
  out <- suppressMessages(m$fetch_mrgcd_gage("TEST"))
  expect_named(out, c("timestamp", "discharge_cfs"))
  expect_equal(nrow(out), 5)
  expect_equal(out$discharge_cfs, c(100, 200, NA, 300, 50))
  # Time is HHMM with leading zeros dropped: 0 -> 00:00, 30 -> 00:30, 1230 -> 12:30
  expect_equal(format(out$timestamp, "%Y-%m-%d %H:%M"),
               c("2024-01-01 00:00", "2024-01-01 00:30", "2024-01-01 01:00",
                 "2024-01-01 12:30", "2024-12-31 23:30"))
})

test_that("fetch_mrgcd_gage() builds the expected USBR URL", {
  seen <- NULL
  m <- load_mrgcd(list(download.file = function(url, destfile, ...) {
    seen <<- url
    writeLines(usbr_lines, destfile)
  }))
  suppressMessages(m$fetch_mrgcd_gage("ANGDV"))
  expect_match(seen, "ETtoolboxV2/gages/current/mrgcd_ANGDV\\.txt$")
})

make_readings <- function(date, flows) {
  tibble::tibble(
    Date = as.Date(date),
    discharge_cfs = flows
  )
}

test_that("aggregate_mrgcd_daily() returns daily means with the columns the plot expects", {
  m <- load_mrgcd()
  r <- make_readings("2024-02-01", rep(10, 48))
  out <- m$aggregate_mrgcd_daily(r)
  expect_equal(nrow(out), 1)
  expect_true(all(c("Date", "Year", "DayOfYear", "flow") %in% names(out)))
  expect_equal(out$flow, 10)
  expect_equal(out$Year, 2024)
  expect_equal(out$DayOfYear, 32)
})

test_that("days with fewer than 24 valid readings are dropped", {
  m <- load_mrgcd()
  r <- bind_rows(
    make_readings("2024-02-01", c(rep(10, 23), rep(NA, 25))),  # 23 valid: dropped
    make_readings("2024-02-02", c(rep(20, 24), rep(NA, 24)))   # 24 valid: kept
  )
  out <- m$aggregate_mrgcd_daily(r)
  expect_equal(out$Date, as.Date("2024-02-02"))
  expect_equal(out$flow, 20)
})

test_that("missing readings are left out of the mean, not counted as zero", {
  m <- load_mrgcd()
  r <- make_readings("2024-03-01", c(rep(10, 24), rep(30, 24), NA, NA))
  out <- m$aggregate_mrgcd_daily(r)
  expect_equal(out$flow, 20)
})

test_that("the minimum-readings threshold can be changed", {
  m <- load_mrgcd()
  r <- make_readings("2024-03-01", c(10, 20, 30))
  expect_equal(nrow(m$aggregate_mrgcd_daily(r)), 0)
  expect_equal(m$aggregate_mrgcd_daily(r, min_valid_readings = 3)$flow, 20)
})

test_that("the script's own percentile helper works on the aggregated output", {
  m <- load_mrgcd()
  r <- make_readings("2024-02-01", rep(10, 48))
  p <- m$calculate_daily_percentiles(m$aggregate_mrgcd_daily(r))
  expect_equal(p$Median, 10)
})
