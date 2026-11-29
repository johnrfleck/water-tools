# Tests for the general well graph helpers. No network: USGS calls are stubbed.

u <- load_utils()

avail <- function(...) tibble::as_tibble(data.frame(..., stringsAsFactors = FALSE))

test_that("pick_gw_pcode prefers depth, then elevation codes", {
  a <- avail(data_type_cd = c("gw", "dv"), parm_cd = c("62611", "72019"))
  expect_equal(u$pick_gw_pcode(a), "72019")
  a2 <- avail(data_type_cd = "gw", parm_cd = c("62611", "62610"))
  expect_equal(u$pick_gw_pcode(a2), "62610")
})

test_that("pick_gw_pcode respects source, forced pcode and empty data", {
  a <- avail(data_type_cd = c("gw", "dv"), parm_cd = c("72019", "62611"))
  expect_equal(u$pick_gw_pcode(a, "daily"), "62611")
  expect_equal(u$pick_gw_pcode(a, "field"), "72019")
  expect_equal(u$pick_gw_pcode(a, pcode = "62611"), "62611")
  expect_true(is.na(u$pick_gw_pcode(a, pcode = "99999")))
  expect_true(is.na(u$pick_gw_pcode(tibble::tibble())))
})

test_that("combine_gw_sources keeps field dots only where daily has no value", {
  d <- tibble::tibble(date = as.Date(c("2024-01-02", "2024-01-03")), depth_bls_ft = c(50, 51))
  f <- tibble::tibble(date = as.Date(c("2020-05-01", "2024-01-03")), depth_bls_ft = c(60, 99))
  out <- u$combine_gw_sources(d, f)
  expect_equal(nrow(out), 3)
  expect_equal(out$source, c("field", "daily", "daily"))
  expect_equal(out$value, c(60, 50, 51))
  expect_equal(nrow(u$combine_gw_sources(tibble::tibble(), tibble::tibble())), 0)
})

mk_time <- function(dates) as.POSIXct(dates, tz = "UTC")

stub_well <- function(avail_pcodes) {
  list(
    read_waterdata_ts_meta = function(...) tibble::tibble(
      computation_period_identifier = "Daily", parameter_code = avail_pcodes$dv,
      statistic_id = "00003", begin = "2020-01-01", end = "2024-01-03"),
    read_waterdata_field_measurements = function(...) tibble::tibble(
      monitoring_location_id = "USGS-350534106354703",
      parameter_code = avail_pcodes$gw,
      time = mk_time(c("2010-05-01", "2024-01-02")), value = c(70, 55)),
    read_waterdata_daily = function(...) tibble::tibble(
      monitoring_location_id = "USGS-350534106354703",
      time = as.Date(c("2024-01-02", "2024-01-03")), value = c(54, 53)),
    read_waterdata_monitoring_location = function(...) tibble::tibble(
      monitoring_location_name = "Test well")
  )
}

test_that("fetch_well_series overlays daily and field data for a depth well", {
  us <- load_utils(stub_well(list(dv = "72019", gw = "72019")))
  w <- us$fetch_well_series("USGS-350534106354703")
  expect_equal(w$site_no, "350534106354703")
  expect_equal(w$pcode, "72019")
  expect_true(w$is_depth)
  expect_equal(w$site_name, "Test well")
  # 2010 field point kept; 2024-01-02 field point dropped (daily covers it)
  expect_equal(w$data$source, c("field", "daily", "daily"))
})

test_that("an elevation-only well is not treated as depth", {
  us <- load_utils(stub_well(list(dv = "62611", gw = "62611")))
  w <- us$fetch_well_series("350534106354703")
  expect_equal(w$pcode, "62611")
  expect_false(w$is_depth)
  expect_match(w$y_label, "NAVD 1988")
  p <- us$plot_well_series(w)
  expect_s3_class(p, "ggplot")
  expect_null(p$scales$get_scales("y"))   # no reversed y scale for elevation
})

test_that("a depth well gets a reversed y axis", {
  us <- load_utils(stub_well(list(dv = "72019", gw = "72019")))
  p <- us$plot_well_series(us$fetch_well_series("350534106354703"))
  expect_false(is.null(p$scales$get_scales("y")))
})

test_that("a field-only well works with source = 'field'", {
  us <- load_utils(stub_well(list(dv = "72019", gw = "72019")))
  w <- us$fetch_well_series("350534106354703", source = "field")
  expect_true(all(w$data$source == "field"))
})

test_that("a well with no groundwater data gives a clear error", {
  us <- load_utils(list(
    read_waterdata_ts_meta = function(...) tibble::tibble(),
    read_waterdata_field_measurements = function(...) tibble::tibble()
  ))
  expect_error(us$fetch_well_series("1"), "No groundwater data found")
})
