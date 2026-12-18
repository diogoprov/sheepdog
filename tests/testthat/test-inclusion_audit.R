# Hand-built tables (structure tests, not data): one site, one species,
# predictions of 3 s in two recordings, with known counts per score band.
audit_det <- function() {
  tibble::tibble(
    site = "S1", species_code = "boa-ran",
    begin_path = rep(c("/a/S1_20240101_200000.wav",
                       "/a/S1_20240101_210000.wav"), each = 10),
    file_offset = rep(seq(0, 27, by = 3), 2),
    begin_time = 0, end_time = 3,
    confidence = rep(c(rep(0.2, 5), rep(0.8, 5)), 2))
}

test_that("inclusion_audit() counts predictions by score band", {
  det <- audit_det()
  # checked: the high-score half of the first recording (offsets 15-30 s),
  # all positive, plus one low-score clip that is negative
  chk <- tibble::tibble(site = "S1", species_code = "boa-ran",
                        source_audio = "C:\\x\\S1_20240101_200000.wav",
                        clip_start = c(15, 0), clip_end = c(30, 3),
                        verdict = c("positive", "negative"))
  a <- suppressMessages(inclusion_audit(chk, det,
                                        score_breaks = c(0.1, 0.5, 1)))
  expect_equal(as.character(a$score_band), c("[0.1,0.5)", "[0.5,1]"))
  expect_equal(a$n_available, c(10, 10))
  expect_equal(a$n_checked, c(1, 5))
  expect_equal(a$inclusion_rate, c(0.1, 0.5))
  expect_equal(a$share_positive, c(0, 1))
  expect_equal(a$expected_rate, c(6, 6) / 20)
  expect_equal(a$rate_ratio, a$inclusion_rate / 0.3)
  # Wilson interval, by hand
  z <- stats::qnorm(0.975)
  ctr <- (0.5 + z^2 / 20) / (1 + z^2 / 10)
  half <- z / (1 + z^2 / 10) * sqrt(0.25 / 10 + z^2 / 400)
  expect_equal(a$rate_lower[2], ctr - half)
  expect_equal(a$rate_upper[2], ctr + half)
  expect_equal(attr(a, "unit"), "prediction")
  expect_named(attr(a, "units"), c(names(chk), "inclusion_flag"))
})

test_that("over-included groups are flagged and their units marked", {
  det <- audit_det()
  det <- dplyr::bind_rows(det, dplyr::mutate(
    det, begin_path = sub("20240101", "20240102", begin_path)))
  # every high-score prediction checked, no low-score one
  hi <- det[det$confidence > 0.5, ]
  chk <- tibble::tibble(site = "S1", species_code = "boa-ran",
                        source_audio = hi$begin_path,
                        clip_start = hi$file_offset,
                        clip_end = hi$file_offset + 3, verdict = "positive")
  a <- suppressMessages(inclusion_audit(chk, det,
                                        score_breaks = c(0.1, 0.5, 1)))
  expect_equal(a$flag, c("below", "above"))
  expect_true(all(attr(a, "units")$inclusion_flag))
  # the threshold functions leave the flagged rows out
  units <- attr(a, "units")
  units$confidence <- 0.8
  units$species_folder <- "boa_ran"
  units$inclusion_flag[1] <- FALSE
  expect_message(thr <- suggest_thresholds(units, min_n = 1),
                 "19 clip\\(s\\) flagged")
  expect_equal(thr$n_support, 1)
  # a declared rate, and one per group
  b <- suppressMessages(inclusion_audit(chk, det, expected = 0.5,
                                        score_breaks = c(0.1, 0.5, 1)))
  expect_equal(b$expected_rate, c(0.5, 0.5))
  e <- data.frame(score_band = c("[0.1,0.5)", "[0.5,1]"),
                  expected_rate = c(0.01, 0.99))
  d <- suppressMessages(inclusion_audit(chk, det, expected = e,
                                        score_breaks = c(0.1, 0.5, 1)))
  expect_equal(d$expected_rate, c(0.01, 0.99))
  expect_equal(d$flag, c("ok", "ok"))
})

test_that("recordings and minutes are audited by hour", {
  recs <- data.frame(site = "S1",
                     source_audio = c("/a/S1_20240101_200000.wav",
                                      "/a/S1_20240101_210000.wav",
                                      "/a/S1_20240102_200000.wav",
                                      "/a/S1_20240102_210000.wav"))
  # a plain table, without species, times or verdicts
  chk <- data.frame(source_audio = "/b/S1_20240101_200000.wav")
  a <- suppressMessages(inclusion_audit(chk, recordings = recs,
                                        unit = "recording"))
  expect_equal(a$recording_hour, c("20", "21"))
  expect_equal(a$n_available, c(2, 2))
  expect_equal(a$n_checked, c(1, 0))
  expect_true(all(is.na(a$share_positive)))
  expect_false("species_code" %in% names(a))
  # minutes: 3-min recordings, the first two minutes of one checked
  chk <- data.frame(source_audio = "S1_20240102_210000.wav", clip_start = 0,
                    clip_end = 120, species_code = "boa-ran",
                    verdict = "positive")
  m <- suppressMessages(inclusion_audit(chk, recordings = recs, unit = "minute",
                                        recording_duration = 180, by = "site"))
  expect_equal(m$n_available, 12)
  expect_equal(m$n_checked, 2)
  expect_equal(m$share_positive, 1)
  expect_equal(m$species_code, "boa-ran")
  # without recordings, the recordings with a prediction stand in
  chk$source_audio <- "S1_20240101_200000.wav"
  expect_message(inclusion_audit(chk, audit_det(), unit = "recording"),
                 "over-states")
})

test_that("inclusion_audit() checks its input", {
  det <- audit_det()
  chk <- data.frame(source_audio = "/a/S1_20240101_200000.wav")
  expect_error(inclusion_audit(chk), "needs `detections`")
  expect_error(inclusion_audit(chk, unit = "recording"), "needs `recordings`")
  expect_error(inclusion_audit(data.frame(x = 1), det), "source_audio")
  expect_error(inclusion_audit(chk[0, , drop = FALSE], det), "at least one")
  expect_error(inclusion_audit(chk, det, score_breaks = c(0.5, 0.1)),
               "strictly increasing")
  expect_error(inclusion_audit(chk, det, by = 1), "character vector")
  expect_error(inclusion_audit(chk, det, by = "nope"), "nope")
  expect_error(inclusion_audit(chk, det, expected = "flat"), "constant")
  expect_error(inclusion_audit(chk, det, expected = 0), "greater than 0")
  expect_error(inclusion_audit(chk, det, expected = data.frame(a = 1)),
               "expected_rate")
  expect_error(inclusion_audit(chk, det, score_breaks = c(0.9, 0.95)),
               "No prediction")
  other <- data.frame(source_audio = "/a/S9_20240101_200000.wav")
  expect_warning(suppressMessages(inclusion_audit(other, det)),
                 "cover no unit")
  e <- data.frame(score_band = "[0.1,0.4)", expected_rate = 0.5)
  expect_warning(suppressMessages(inclusion_audit(chk, det, expected = e)),
                 "no `expected_rate`")
  local_mocked_bindings(audio_duration = function(paths, fixed_dur = NULL)
    c(60, rep(NA, length(paths) - 1)))
  recs <- data.frame(site = "S1", source_audio = c("/a/S1_20240101_200000.wav",
                                                    "/a/S1_20240101_210000.wav"))
  expect_warning(m <- suppressMessages(inclusion_audit(
    chk, recordings = recs, unit = "minute")), "readable length")
  expect_equal(m$n_available, 1)
})

test_that("plot_inclusion_audit() and threshold_record() take the audit", {
  skip_if_not_installed("ggplot2")
  det <- audit_det()
  chk <- tibble::tibble(site = "S1", species_code = "boa-ran",
                        source_audio = det$begin_path[6:10],
                        clip_start = det$file_offset[6:10],
                        clip_end = det$file_offset[6:10] + 3,
                        verdict = "positive")
  a <- suppressMessages(inclusion_audit(chk, det, by = "site",
                                        score_breaks = c(0.1, 0.5, 1)))
  expect_s3_class(plot_inclusion_audit(a), "ggplot")
  expect_error(plot_inclusion_audit(data.frame(x = 1)), "inclusion_audit")
  r <- suppressMessages(inclusion_audit(
    data.frame(source_audio = det$begin_path[1]), det, unit = "recording"))
  expect_s3_class(plot_inclusion_audit(r), "ggplot")
  thr <- tibble::tibble(site = "S1", species_folder = "boa_ran",
                        threshold = 0.5)
  rec <- threshold_record(thr, inclusion = a)
  expect_equal(rec$n_inclusion_groups, 2)
  expect_equal(rec$n_inclusion_flagged, sum(a$flag != "ok"))
  md <- withr::local_tempfile(fileext = ".md")
  suppressMessages(threshold_record(thr, inclusion = a, file = md))
  txt <- readLines(md)
  expect_true(any(grepl("## Inclusion of the validation set", txt)))
  expect_true(any(grepl("Audited by unit: prediction", txt)))
})

test_that("checked is read from csv, and flagged groups reach the record", {
  det <- audit_det()
  hi <- det[det$confidence > 0.5, ]
  csv <- withr::local_tempfile(fileext = ".csv")
  readr::write_csv(data.frame(species_code = "boa-ran",
                              source_audio = hi$begin_path,
                              clip_start = hi$file_offset,
                              clip_end = hi$file_offset + 3,
                              verdict = "positive"), csv)
  a <- suppressMessages(inclusion_audit(csv, det,
                                        score_breaks = c(0.1, 0.5, 1)))
  expect_equal(a$n_checked, c(0, 10))
  expect_equal(a$flag, c("below", "above"))
  # no site column in the audit: the record joins by species only
  thr <- tibble::tibble(site = c("S1", "S2"), species_folder = "boa_ran",
                        threshold = 0.5)
  rec <- threshold_record(thr, inclusion = a)
  expect_equal(rec$n_inclusion_flagged, c(2, 2))
  md <- withr::local_tempfile(fileext = ".md")
  suppressMessages(threshold_record(thr, inclusion = a, file = md))
  txt <- readLines(md)
  expect_true(any(grepl("2 of 2 group\\(s\\) flagged", txt)))
  expect_true(any(grepl("\\| above \\|", txt)))
  expect_error(threshold_record(thr, inclusion = data.frame(x = 1)),
               "inclusion_audit")
})

test_that("recordings are read from csv, and one group still plots", {
  skip_if_not_installed("ggplot2")
  csv <- withr::local_tempfile(fileext = ".csv")
  readr::write_csv(data.frame(site = "S1",
                              source_audio = c("/a/S1_20240101_200000.wav",
                                               "/a/S1_20240101_210000.wav")),
                   csv)
  chk <- data.frame(source_audio = "S1_20240101_200000.wav")
  a <- suppressMessages(inclusion_audit(chk, recordings = csv,
                                        unit = "recording",
                                        by = character(0)))
  expect_equal(a$n_available, 2)
  expect_equal(a$n_checked, 1)
  expect_s3_class(plot_inclusion_audit(a), "ggplot")
})
