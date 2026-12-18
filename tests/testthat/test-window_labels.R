# Rotulos por janela a partir de anotacoes (#185)

sp <- "Boana raniceps_boa-ran"

raven_table <- function(dir, name, begin, end, species = "boa-ran") {
  tb <- data.frame(
    Selection = rep(seq_along(begin), each = 2),
    View = rep(c("Waveform 1", "Spectrogram 1"), length(begin)),
    Channel = 1,
    `Begin Time (s)` = rep(begin, each = 2),
    `End Time (s)` = rep(end, each = 2),
    Species = rep(species, length.out = 2 * length(begin)),
    check.names = FALSE)
  utils::write.table(tb, file.path(dir, name), sep = "\t",
                     row.names = FALSE, quote = FALSE)
}

test_that("read_annotation_tables() reads Raven tables, one view per call", {
  dir <- withr::local_tempdir()
  raven_table(dir, "S1_20240101_200000.Table.1.selections.txt",
              c(4.2, 10.1), c(4.9, 11.5))
  # header only: a recording annotated with no call
  writeLines(paste("Selection", "View", "Channel", "Begin Time (s)",
                   "End Time (s)", "Species", sep = "\t"),
             file.path(dir, "S1_20240102_200000.Table.1.selections.txt"))
  ann <- suppressMessages(read_annotation_tables(dir))
  expect_equal(nrow(ann), 3)
  expect_equal(sum(ann$has_call), 2)
  expect_equal(ann$begin_time[ann$has_call], c(4.2, 10.1))
  expect_setequal(ann$recording,
                  c("S1_20240101_200000", "S1_20240102_200000"))
  expect_true(all(ann$complete))
  # completeness by recording
  ann2 <- suppressMessages(read_annotation_tables(
    dir, complete = "S1_20240101_200000"))
  expect_equal(ann2$complete[ann2$recording == "S1_20240102_200000"], FALSE)
})

test_that("read_annotation_tables() reads csv tables and checks the times", {
  dir <- withr::local_tempdir()
  f <- file.path(dir, "ann.csv")
  readr::write_csv(data.frame(
    recording = c("r1.wav", "r1.wav", "r2.wav"),
    begin_time = c(1, 5, NA), end_time = c(2, 6, NA),
    species = c("boa-ran", "boa-ran", NA), complete = c(TRUE, TRUE, FALSE)),
    f, na = "")
  ann <- suppressMessages(read_annotation_tables(f, format = "csv"))
  expect_equal(ann$recording, c("r1", "r1", "r2"))
  expect_equal(ann$complete, c(TRUE, TRUE, FALSE))
  expect_equal(ann$has_call, c(TRUE, TRUE, FALSE))
  readr::write_csv(data.frame(recording = "r1", begin_time = 3,
                              end_time = 2, species = "x"), f)
  expect_error(suppressMessages(read_annotation_tables(f, format = "csv")),
               "not increasing")
  expect_error(read_annotation_tables(f, format = "csv",
                                      species_column = "nope"),
               "no species column")
})

ann_one <- function(begin, end, label = "boa-ran", rec = "S1_20240101_200000") {
  data.frame(recording = rec, source_table = "a.txt", species_label = label,
             begin_time = begin, end_time = end, low_freq = NA,
             high_freq = NA, annotator = NA, has_call = TRUE, complete = TRUE)
}
det_one <- data.frame(site = "S1", species_code = sp,
                      begin_path = "/r/S1_20240101_200000.wav",
                      file_offset = c(3, 9, 15),
                      confidence = c(0.8, 0.4, 0.2))

test_that("annotations_to_windows() labels windows by the overlap rule", {
  ann <- ann_one(c(4.2, 10.1, 5.8), c(4.9, 11.5, 6.8))
  win <- suppressMessages(annotations_to_windows(ann, det_one,
                                                 recording_duration = 18))
  expect_equal(win$window_start, seq(0, 15, 3))
  # 3-6: one call inside and one with 0.2 of 1 s (the first wins);
  # 6-9: 0.8 of the 1-s call; 9-12: the second call
  expect_equal(win$label, c("negative", "positive", "positive", "positive",
                            "negative", "negative"))
  expect_equal(win$confidence, c(NA, 0.8, NA, 0.4, NA, 0.2))
  expect_equal(win$site, rep("S1", 6))
  expect_equal(win$inclusion_prob, rep(1, 6))
  # a call that only touches a window is uncertain
  ann2 <- ann_one(5.8, 6.8)
  win2 <- suppressMessages(annotations_to_windows(ann2, det_one,
                                                  recording_duration = 18))
  expect_equal(win2$label[1:3], c("negative", "uncertain", "positive"))
  # "seconds": 0.2 s is enough with min_overlap = 0.2
  win3 <- suppressMessages(annotations_to_windows(
    ann2, det_one, recording_duration = 18, overlap_rule = "seconds",
    min_overlap = 0.2))
  expect_equal(win3$label[2], "positive")
})

test_that("annotations_to_windows() handles overlap, species names and weights", {
  # overlapping windows (step 1.5): the call 4.2-4.9 is whole in 3-6 and
  # 0.4 of its 0.7 s in 4.5-7.5 (positive); 1.5-4.5 holds 0.3 (uncertain)
  ann <- ann_one(4.2, 4.9, label = "Boana raniceps")
  win <- suppressMessages(annotations_to_windows(
    ann, det_one, step = 1.5, recording_duration = 18))
  expect_equal(win$species_code[1], sp)
  expect_equal(win$label[win$window_start %in% c(1.5, 3, 4.5)],
               c("uncertain", "positive", "positive"))
  expect_equal(sum(win$label == "positive"), 2)
  # minute occasions of a random_recordings manifest
  man <- data.frame(source_audio = "/r/S1_20240101_200000.wav",
                    clip_start = c(0, 60), clip_end = c(60, 120),
                    inclusion_prob = c(0.1, 0.5))
  win2 <- suppressMessages(annotations_to_windows(
    ann, det_one, recording_duration = 120, inclusion_prob = man))
  expect_equal(nrow(win2), 40)
  expect_equal(unique(win2$inclusion_prob[win2$window_start < 60]), 0.1)
  expect_equal(unique(win2$inclusion_prob[win2$window_start >= 60]), 0.5)
  # incomplete recordings are left out
  ann$complete <- FALSE
  expect_error(suppressMessages(annotations_to_windows(
    ann, det_one, recording_duration = 18)), "No completely annotated")
  # predictions off the window grid are warned
  det_off <- det_one
  det_off$file_offset[1] <- 4
  expect_warning(suppressMessages(annotations_to_windows(
    ann_one(4.2, 4.9), det_off, recording_duration = 18)), "start at no window")
})

test_that("window_performance() gives hand-computed counts and ratios", {
  win <- data.frame(species_code = sp, recording = c("a", "a", "b", "b"),
                    label = c("positive", "positive", "negative", "negative"),
                    confidence = c(0.9, NA, 0.6, NA), inclusion_prob = 1)
  perf <- suppressMessages(window_performance(win, thresholds = c(0.5, 0.7),
                                              n_boot = 0))
  expect_equal(perf$tp, c(1, 1))
  expect_equal(perf$fp, c(1, 0))
  expect_equal(perf$fn, c(1, 1))
  expect_equal(perf$tn, c(1, 2))
  expect_equal(perf$precision, c(0.5, 1))
  expect_equal(perf$recall, c(0.5, 0.5))
  expect_equal(perf$f_beta, c(0.5, 2 / 3))
  expect_equal(perf$prevalence, c(0.5, 0.5))
  # weights: the positive window not detected stands for 4 windows
  win$inclusion_prob <- c(1, 0.25, 1, 1)
  perf2 <- window_performance(win, thresholds = 0.5, n_boot = 0)
  expect_equal(perf2$recall, 1 / 5)
  # uncertain windows are dropped by default, or counted
  win$label[4] <- "uncertain"
  expect_equal(suppressMessages(
    window_performance(win, thresholds = 0.5, n_boot = 0))$n_windows, 3)
  expect_equal(window_performance(win, thresholds = 0.5, n_boot = 0,
                                  uncertain = "negative")$tn, 1)
  # intervals bracket the estimate and are reproducible
  set.seed(3)
  big <- data.frame(species_code = sp,
                    recording = rep(paste0("r", 1:20), each = 10),
                    label = sample(c("positive", "negative"), 200, TRUE),
                    inclusion_prob = 1)
  big$confidence <- ifelse(big$label == "positive", 0.8, 0.3)
  big$confidence[seq(1, 200, 7)] <- NA
  p1 <- window_performance(big, thresholds = 0.5, n_boot = 200, seed = 1)
  p2 <- window_performance(big, thresholds = 0.5, n_boot = 200, seed = 1)
  expect_identical(p1, p2)
  expect_lte(p1$recall_lower, p1$recall)
  expect_gte(p1$recall_upper, p1$recall)
  expect_error(window_performance(win, thresholds = 2), "between 0 and 1")
})

test_that("window_calibration() compares predicted and observed shares", {
  ex <- system.file("extdata", "example", package = "sheepdog")
  val <- suppressMessages(read_validations(
    list.files(file.path(ex, "validation"), full.names = TRUE)))
  fit <- suppressMessages(suppressWarnings(
    fit_calibration(val, tp ~ logit_conf + species)))
  det <- suppressMessages(read_selection_tables(file.path(ex, "birdnet")))
  win <- det |>
    dplyr::filter(begin_path %in% unique(begin_path)[1:5]) |>
    dplyr::transmute(site, species_code, begin_path, file_offset,
                     confidence, recording = basename(begin_path),
                     inclusion_prob = 1,
                     label = ifelse(confidence > 0.5, "positive",
                                    "negative"))
  cal <- suppressMessages(window_calibration(win, fit, breaks = c(0.1, 0.5, 1),
                                             n_boot = 20))
  expect_true(all(cal$predicted >= 0 & cal$predicted <= 1))
  expect_equal(cal$observed[cal$score_bin == "[0.1,0.5)"],
               rep(0, sum(cal$score_bin == "[0.1,0.5)")))
  expect_equal(sum(cal$n_windows),
               sum(win$species_code %in% cal$species_code))
})
