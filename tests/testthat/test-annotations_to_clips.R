# Silent 16-bit PCM WAV of `secs` seconds at 8 kHz, written with base R
write_silent_wav <- function(path, secs) {
  n <- as.integer(secs * 8000)
  con <- file(path, "wb")
  on.exit(close(con))
  writeChar("RIFF", con, eos = NULL)
  writeBin(as.integer(36 + 2 * n), con, size = 4, endian = "little")
  writeChar("WAVEfmt ", con, eos = NULL)
  writeBin(16L, con, size = 4, endian = "little")
  writeBin(c(1L, 1L), con, size = 2, endian = "little")
  writeBin(c(8000L, 16000L), con, size = 4, endian = "little")
  writeBin(c(2L, 16L), con, size = 2, endian = "little")
  writeChar("data", con, eos = NULL)
  writeBin(as.integer(2 * n), con, size = 4, endian = "little")
  writeBin(integer(n), con, size = 2, endian = "little")
}

# Two recordings: S1 with three calls (one duplicated by a second
# annotator), S2 annotated with no call
annotated_dir <- function(env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  raven <- data.frame(
    Selection = c(1, 2, 3, 4), View = "Spectrogram 1", Channel = 1,
    `Begin Time (s)` = c(0.4, 10.1, 10.1, 6),
    `End Time (s)` = c(0.9, 11.5, 11.5, 10),
    `Low Freq (Hz)` = c(1000, 2000, 2000, 500),
    `High Freq (Hz)` = c(3000, 4000, 4000, 900),
    Species = c("boa-ran", "boa-ran", "boa-ran", "Scinax nasicus"),
    Annotator = c("A", "A", "B", "A"), check.names = FALSE)
  utils::write.table(raven,
    file.path(dir, "S1_20240101_200000.Table.1.selections.txt"),
    sep = "\t", row.names = FALSE, quote = FALSE)
  utils::write.table(raven[0, ],
    file.path(dir, "S2_20240102_200000.Table.1.selections.txt"),
    sep = "\t", row.names = FALSE, quote = FALSE)
  audio <- file.path(dir, "audio", "deep")
  dir.create(audio, recursive = TRUE)
  write_silent_wav(file.path(audio, "S1_20240101_200000.WAV"), 15)
  dir
}

test_that("annotations_to_clips() keeps the source of each clip", {
  dir <- annotated_dir()
  ann <- suppressMessages(read_annotation_tables(dir))
  out <- withr::local_tempdir()
  expect_message(
    clips <- annotations_to_clips(ann, out, audio_dir = file.path(dir, "audio"),
                                  padding = 0.5, simulate = TRUE),
    "1 row\\(s\\) of recordings with no call")
  expect_identical(nrow(clips), 4L)
  expect_identical(clips$status, rep("simulated", 4))
  # the name carries recording, start of the call and species; the call
  # of the second annotator gets a suffix
  expect_identical(clips$clip_file, c(
    "S1_20240101_200000_0.400s_boa_ran.wav",
    "S1_20240101_200000_10.100s_boa_ran.wav",
    "S1_20240101_200000_10.100s_boa_ran_2.wav",
    "S1_20240101_200000_6.000s_Scinax_nasicus.wav"))
  expect_identical(clips$species_folder,
                   c("boa_ran", "boa_ran", "boa_ran", "Scinax_nasicus"))
  # padding, never before 0
  expect_equal(clips$clip_start, c(0, 9.6, 9.6, 5.5))
  expect_equal(clips$duration, c(1.4, 2.4, 2.4, 5))
  expect_equal(clips$call_start_in_clip, c(0.4, 0.5, 0.5, 0.5))
  expect_equal(clips$call_end_in_clip, c(0.9, 1.9, 1.9, 4.5))
  expect_identical(clips$annotator, c("A", "A", "B", "A"))
  expect_equal(clips$low_freq, c(1000, 2000, 2000, 500))
  expect_identical(unique(clips$recording_date), "20240101")
  expect_identical(unique(clips$recording_hour), "20")
  expect_true(all(basename(clips$source_audio) == "S1_20240101_200000.WAV"))
  expect_true(all(basename(clips$source_table) ==
                    "S1_20240101_200000.Table.1.selections.txt"))
  # nothing written in a simulation
  expect_false(file.exists(file.path(out, "annotation_clips.csv")))
})

test_that("annotations_to_clips() centres fixed-length clips", {
  dir <- annotated_dir()
  ann <- suppressMessages(read_annotation_tables(dir))
  expect_warning(
    clips <- suppressMessages(annotations_to_clips(
      ann, withr::local_tempdir(), audio_dir = dir, clip_length = 3,
      simulate = TRUE)),
    "1 call\\(s\\) longer than `clip_length`")
  expect_equal(clips$duration, rep(3, 4))
  # 0.65 - 1.5 < 0: starts at 0; 10.8 - 1.5 = 9.3; 8 - 1.5 = 6.5
  expect_equal(clips$clip_start, c(0, 9.3, 9.3, 6.5))
  expect_equal(clips$call_start_in_clip, c(0.4, 0.8, 0.8, 0))
  expect_equal(clips$call_end_in_clip, c(0.9, 2.2, 2.2, 3))
})

test_that("annotations_to_clips() maps species and finds the audio", {
  dir <- annotated_dir()
  ann <- suppressMessages(read_annotation_tables(dir))
  map <- c("boa-ran" = "boa_ran", "Scinax nasicus" = "sci_nas")
  clips <- suppressMessages(annotations_to_clips(
    ann, withr::local_tempdir(), audio_dir = dir, species_map = map,
    simulate = TRUE))
  expect_identical(unique(clips$species_folder), c("boa_ran", "sci_nas"))
  expect_error(annotations_to_clips(ann, tempdir(), audio_dir = dir,
                                    species_map = map[1], simulate = TRUE),
               "Scinax nasicus")

  # a recording not found gives audio_not_found
  ann2 <- ann
  ann2$recording[ann2$has_call][1] <- "S9_20240101_200000"
  expect_warning(
    clips <- suppressMessages(annotations_to_clips(
      ann2, withr::local_tempdir(), audio_dir = dir, simulate = TRUE)),
    "Some clips were not created")
  expect_identical(clips$status[1], "audio_not_found")
  expect_true(is.na(clips$source_audio[1]))

  # two audio files with the same name are an error
  write_silent_wav(file.path(dir, "S1_20240101_200000.flac"), 1)
  expect_error(annotations_to_clips(ann, tempdir(), audio_dir = dir,
                                    simulate = TRUE),
               "more than one audio file")

  # without begin_path, audio_dir is needed
  expect_error(annotations_to_clips(ann, tempdir(), simulate = TRUE),
               "set `audio_dir`")
})

test_that("annotations_to_clips() uses the paths of the tables", {
  ann <- tibble::tibble(
    recording = "S1_20240101_200000", species_label = "boa-ran",
    begin_time = 1, end_time = 2, has_call = TRUE,
    begin_path = "N:/rec/S1_20240101_200000.wav")
  clips <- suppressWarnings(suppressMessages(annotations_to_clips(
    ann, withr::local_tempdir(), remap_from = "N:/rec",
    remap_to = "/data/rec", simulate = TRUE)))
  expect_identical(clips$source_audio, "/data/rec/S1_20240101_200000.wav")
  expect_identical(clips$begin_path, clips$source_audio)
  expect_true(is.na(clips$annotator))
})

test_that("annotations_to_clips() checks its arguments", {
  ann <- tibble::tibble(recording = "r", species_label = "a",
                        begin_time = 1, end_time = 2, has_call = TRUE)
  expect_error(annotations_to_clips(ann[, -1], tempdir()), "recording")
  expect_error(annotations_to_clips(ann, tempdir(), clip_length = 0),
               "clip_length")
  expect_error(annotations_to_clips(ann, tempdir(), padding = -1), "padding")
  expect_error(annotations_to_clips(ann, tempdir(), audio_dir = "no/such"),
               "audio_dir")
  expect_error(annotations_to_clips(ann, tempdir(), audio_dir = tempdir(),
                                    audio_ext = NA_character_), "audio_ext")
  expect_error(annotations_to_clips(ann, tempdir(), species_map = "x"),
               "species_map")
  ann$has_call <- FALSE
  expect_error(suppressMessages(annotations_to_clips(ann, tempdir())),
               "no call")
})

test_that("annotations_to_clips() cuts the clips and writes the table", {
  skip_if_not_installed("av")
  dir <- annotated_dir()
  ann <- suppressMessages(read_annotation_tables(dir))
  out <- withr::local_tempdir()
  expect_warning(
    clips <- suppressMessages(annotations_to_clips(
      ann, out, audio_dir = dir, clip_length = 3)),
    "longer than")
  expect_identical(clips$status, rep("ok", 4))
  files <- file.path(out, "clips", clips$species_folder, clips$clip_file)
  expect_true(all(file.exists(files)))
  len <- vapply(files, function(f) av::av_media_info(f)$duration, numeric(1))
  expect_equal(unname(len), rep(3, 4), tolerance = 0.05)
  tab <- readr::read_csv(file.path(out, "annotation_clips.csv"),
                         show_col_types = FALSE)
  expect_identical(tab$clip_file, clips$clip_file)
  expect_identical(tab$recording, clips$recording)
  expect_false(any(grepl("^annotation_clips.*\\.csv$",
                         setdiff(list.files(out), "annotation_clips.csv"))))
  # a second run does not cut again
  clips2 <- suppressWarnings(suppressMessages(annotations_to_clips(
    ann, out, audio_dir = dir, clip_length = 3)))
  expect_identical(clips2$status, rep("already_exists", 4))
})

test_that("other annotation fields are kept and can go in the clip name", {
  dir <- withr::local_tempdir()
  raven <- data.frame(
    Selection = c(1, 1, 2, 2),
    View = rep(c("Waveform 1", "Spectrogram 1"), 2), Channel = 1,
    `Begin Time (s)` = c(1, 1, 5, 5), `End Time (s)` = c(2, 2, 6, 6),
    Species = "boa-ran", `Call Type` = c("type 1", "type 1", "type 2", "type 2"),
    Quality = c("good", "good", NA, NA), Confidence = c(0.87, 0.87, 0.5, 0.5),
    check.names = FALSE)
  utils::write.table(raven,
    file.path(dir, "S1_20240101_200000.Table.1.selections.txt"),
    sep = "\t", row.names = FALSE, quote = FALSE, na = "")
  # a second table without the quality column
  utils::write.table(raven[1:2, setdiff(names(raven), "Quality")],
    file.path(dir, "S2_20240101_200000.Table.1.selections.txt"),
    sep = "\t", row.names = FALSE, quote = FALSE)
  ann <- suppressMessages(read_annotation_tables(
    dir, keep = c("Call Type", "quality", "confidence")))
  expect_identical(nrow(ann), 3L)
  expect_identical(ann$call_type, c("type 1", "type 2", "type 1"))
  expect_identical(ann$quality, c("good", NA, NA))
  expect_identical(ann$confidence, c("0.87", "0.5", "0.87"))
  expect_error(read_annotation_tables(dir, keep = "nothing"),
               "in no annotation table")
  expect_error(read_annotation_tables(dir, keep = "begin_time"),
               "already in the output")
  expect_error(read_annotation_tables(dir, keep = NA_character_), "keep")

  clips <- suppressWarnings(suppressMessages(annotations_to_clips(
    ann, withr::local_tempdir(), audio_dir = dir,
    name_fields = c("call_type", "quality", "confidence"), simulate = TRUE)))
  expect_identical(clips$clip_file, c(
    "S1_20240101_200000_1.000s_boa_ran_type-1_good_0.87.wav",
    "S1_20240101_200000_5.000s_boa_ran_type-2_NA_0.5.wav",
    "S2_20240101_200000_1.000s_boa_ran_type-1_NA_0.87.wav"))
  # the table keeps the values as they were
  expect_identical(clips$call_type, ann$call_type)
  expect_identical(clips$quality, ann$quality)
  expect_error(annotations_to_clips(ann, tempdir(), audio_dir = dir,
                                    name_fields = "grade", simulate = TRUE),
               "grade")
})

test_that("annotations_to_clips() writes the table without 'av'", {
  # cut_clips() is mocked, so the table is tested where 'av' is missing
  local_mocked_bindings(cut_clips = function(manifest, output_dir,
                                             simulate = FALSE) {
    manifest$status <- "ok"
    manifest
  })
  dir <- annotated_dir()
  ann <- suppressMessages(read_annotation_tables(dir))
  out <- withr::local_tempdir()
  expect_message(clips <- annotations_to_clips(ann, out, audio_dir = dir),
                 "Clip table written")
  tab <- readr::read_csv(file.path(out, "annotation_clips.csv"),
                         show_col_types = FALSE)
  expect_identical(names(tab), names(clips))
  expect_identical(tab$clip_file, clips$clip_file)
  expect_identical(list.files(out), "annotation_clips.csv")
  expect_error(annotations_to_clips(ann, out, name_fields = NA_character_),
               "name_fields")
})
