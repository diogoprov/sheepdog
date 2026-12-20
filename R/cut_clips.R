#' Cut the selected clips
#'
#' Cuts each clip of the manifest from its source recording into
#' `<output_dir>/clips/<species_folder>/<clip_file>`, one folder per species,
#' ready for the review tab of the BirdNET GUI. Clips that already exist are
#' not cut again, so an interrupted run resumes where it stopped. Missing or
#' unreadable recordings do not stop the run; they are flagged in `status`.
#'
#' Cutting uses the 'ffmpeg' library bundled with the 'av' package.
#'
#' @param manifest A data frame, the clip manifest (one row per clip), as
#'   returned by [select_clips()].
#' @param output_dir Character scalar, path to the output folder; created if
#'   needed.
#' @param simulate Logical scalar. If `TRUE`, no audio is cut (the empty
#'   species folders
#'   are still created), but `status` tells what would be done. Useful to
#'   check a selection before cutting.
#'
#' @return A data frame of the class of `manifest` (`data.frame`, or
#'   `tbl_df` for a tibble): the manifest with the column `status` after
#'   `begin_path`: one of `"ok"`, `"already_exists"`, `"audio_not_found"`,
#'   `"simulated"` or `"error: <message>"`.
#' @examples
#' # A 5-s silent recording (16-bit PCM WAV), written with base R
#' wav <- file.path(tempdir(), "S01_20220110_190000.wav")
#' n <- 5 * 8000
#' con <- file(wav, "wb")
#' writeChar("RIFF", con, eos = NULL)
#' writeBin(as.integer(36 + 2 * n), con, size = 4, endian = "little")
#' writeChar("WAVEfmt ", con, eos = NULL)
#' writeBin(16L, con, size = 4, endian = "little")
#' writeBin(c(1L, 1L), con, size = 2, endian = "little")
#' writeBin(c(8000L, 16000L), con, size = 4, endian = "little")
#' writeBin(c(2L, 16L), con, size = 2, endian = "little")
#' writeChar("data", con, eos = NULL)
#' writeBin(as.integer(2 * n), con, size = 4, endian = "little")
#' writeBin(integer(n), con, size = 2, endian = "little")
#' close(con)
#' man <- data.frame(species_folder = "boa_ran",
#'                   clip_file = c("clip1.wav", "clip2.wav"),
#'                   clip_start = c(0, 2), duration = 3,
#'                   source_audio = wav, begin_path = wav)
#' out <- file.path(tempdir(), "validation")
#' # Check the manifest without cutting
#' cut_clips(man, out, simulate = TRUE)$status
#' # Cut the clips (needs the 'av' package)
#' if (requireNamespace("av", quietly = TRUE)) {
#'   man <- cut_clips(man, out)
#'   print(man$status)
#'   list.files(file.path(out, "clips"), recursive = TRUE)
#' }
#' @export
cut_clips <- function(manifest, output_dir, simulate = FALSE) {
  check_data_frame(manifest, "manifest")
  check_columns(manifest, c("species_folder", "clip_file", "source_audio",
                            "begin_path", "clip_start", "duration"),
                "manifest", hint = "Use the manifest of select_clips().")
  check_string(output_dir, "output_dir")
  check_flag(simulate, "simulate")
  if (!simulate) require_suggested("av", "to cut the clips")
  clips_dir <- file.path(output_dir, "clips")
  dir.create(clips_dir, recursive = TRUE, showWarnings = FALSE)

  dest <- file.path(clips_dir, manifest$species_folder, manifest$clip_file)
  walk(unique(dirname(dest)),
       dir.create, recursive = TRUE, showWarnings = FALSE)

  process_row <- function(src, dest, start, duration, inherited) {
    if (inherited)                  return("inherited")
    if (file.exists(dest))          return("already_exists")
    if (!file.exists(src))          return("audio_not_found")
    if (simulate)                   return("simulated")
    tryCatch({
      cut_clip(src, dest, start, duration)
      "ok"
    }, error = function(e) paste0("error: ", conditionMessage(e)))
  }

  message(if (simulate) "Simulating the cut of " else "Cutting ",
          nrow(manifest), " clips...")

  manifest$status <- pmap_chr(
    list(manifest$source_audio, dest,
         manifest$clip_start, manifest$duration, is_inherited(manifest)),
    process_row,
    .progress = "clips"
  )

  counts <- count(manifest, status)
  message(paste0("  ", counts$status, ": ", counts$n, collapse = "\n"))
  if (any(str_starts(manifest$status, "error|audio_not"))) {
    warning("Some clips were not created - check the `status` column of ",
            "the manifest and the path remapping (remap_from/remap_to).")
  }
  relocate(manifest, status, .after = begin_path)
}

#' Cut one clip with the ffmpeg bundled in the 'av' package
#'
#' @param src Character scalar, path to the source recording.
#' @param dest Character scalar, path to the clip to write.
#' @param start Numeric scalar, clip start in seconds.
#' @param duration Numeric scalar, clip duration in seconds; `NA` cuts to
#'   the end of the file.
#' @return Called for its side effect (writes `dest`); returns the value of
#'   [av::av_audio_convert()].
#' @noRd
cut_clip <- function(src, dest, start, duration) {
  av::av_audio_convert(src, dest,
                       start_time = start,
                       total_time = if (is.na(duration)) NULL else duration,
                       verbose = FALSE)
}

#' Pack the clips into one zip per species
#'
#' Zips each species folder of `<output_dir>/clips` into
#' `<output_dir>/packages/<species_folder>.zip`: light validation packages
#' to send to the reviewers.
#'
#' @param manifest A data frame, the clip manifest (one row per clip), as
#'   returned by [cut_clips()].
#' @param output_dir Character scalar, the `output_dir` given to
#'   [cut_clips()].
#'
#' @return The paths of the zip files, invisibly.
#' @examples
#' man <- read.csv(system.file("extdata", "clip_manifest.csv",
#'                             package = "sheepdog"))
#' out <- file.path(tempdir(), "packs")
#' # Empty files stand in for the clips cut by cut_clips()
#' dir.create(file.path(out, "clips", unique(man$species_folder)),
#'            recursive = TRUE, showWarnings = FALSE)
#' invisible(file.create(file.path(out, "clips", man$species_folder,
#'                                 man$clip_file)))
#' zips <- pack_clips(man, out)
#' basename(zips)
#' @export
pack_clips <- function(manifest, output_dir) {
  clips_dir    <- file.path(output_dir, "clips")
  packages_dir <- file.path(output_dir, "packages")
  dir.create(packages_dir, recursive = TRUE, showWarnings = FALSE)

  species <- sort(unique(manifest$species_folder))
  zips <- map_chr(species, function(sp) {
    zip_sp <- file.path(packages_dir, paste0(sp, ".zip"))
    zip::zip(zipfile = zip_sp, files = sp, root = clips_dir,
             mode = "mirror")
    message("Package ", basename(zip_sp), ": ",
            round(file.size(zip_sp) / 1024^2, 1), " MB")
    zip_sp
  })
  message(length(species), " validation package(s) in ", packages_dir)
  invisible(zips)
}

#' Build the validation clip set
#'
#' Runs the whole first stage: reads the selection tables, selects the
#' clips, cuts them, writes `clip_manifest.csv` and zips one package per
#' species. This is the function form of the v1.2.0 script
#' `extrair_clipes_validacao.R`.
#'
#' Output structure:
#' ```
#' <output_dir>/clips/<species_folder>/*.wav
#' <output_dir>/packages/<species_folder>.zip
#' <output_dir>/clip_manifest.csv
#' <output_dir>/extraction_info.csv
#' <output_dir>/candidates.csv
#' ```
#'
#' `extraction_info.csv` records the provenance of the run (one `key`,
#' `value` row per item): the date, the versions of sheepdog and R, the
#' folder of the selection tables, the `classifier` label and every
#' argument passed to [select_clips()]. Keep it with the manifest: it tells
#' later rounds which classifier produced the clips (for instance, to leave
#' out of a validation round the clips used to retrain that classifier).
#'
#' `candidates.csv` (`"random_detections"`) lists the candidate occasions
#' with their stratum: later rounds draw from it and [combine_rounds()]
#' reads it, so keep it with the manifest.
#'
#' @inheritParams read_selection_tables
#' @inheritParams cut_clips
#' @param ... Further arguments passed to [select_clips()]: the sampling
#'   design (e.g.
#'   `sampling_mode`, `n_top`, `threshold`, `target_total`, `remap_from`,
#'   `remap_to`, and `previous` for a further round, in a new `output_dir`).
#' @param make_zip Logical scalar. If `TRUE`, zip one package per species
#'   (skipped when `simulate` is
#'   `TRUE`).
#' @param classifier `NULL` or character scalar, label of the classifier
#'   that produced the selection
#'   tables (e.g. `"DiverSons v2, BirdNET-Analyzer 2.4.0"`), recorded in
#'   `extraction_info.csv`. `NULL` records `NA`.
#'
#' @return A tibble (class `tbl_df`), the manifest written to
#'   `clip_manifest.csv`, invisibly.
#' @export
#' @examples
#' ex <- system.file("extdata", "example", package = "sheepdog")
#' # Check the selection first (no audio is read), then cut
#' man <- extract_validation_clips(file.path(ex, "birdnet"),
#'                                 file.path(tempdir(), "validation"),
#'                                 simulate = TRUE)
#' table(man$status)
extract_validation_clips <- function(data_dir, output_dir, ...,
                                     table_pattern = "^BirdNET_SelectionTable\\.txt$",
                                     per_audio_pattern = "\\.BirdNET\\.selection\\.table\\.txt$",
                                     site_pattern = NULL, site_from = NULL,
                                     make_zip = TRUE, simulate = FALSE,
                                     classifier = NULL) {
  check_string(output_dir, "output_dir")
  check_flag(make_zip, "make_zip")
  check_flag(simulate, "simulate")
  check_string(classifier, "classifier", null_ok = TRUE)
  manifest_path <- file.path(output_dir, "clip_manifest.csv")
  previous <- list(...)$previous
  if (is.character(previous) && file.exists(manifest_path) &&
      normalizePath(manifest_path) %in%
        normalizePath(previous, mustWork = FALSE)) {
    stop("`output_dir` holds the manifest of an earlier round: use another ",
         "folder for this round.", call. = FALSE)
  }
  selection <- read_selection_tables(data_dir, table_pattern,
                                     per_audio_pattern, site_pattern,
                                     site_from) |>
    select_clips(...)
  candidates <- attr(selection, "candidates")
  manifest <- cut_clips(selection, output_dir, simulate = simulate)

  write_csv(manifest, manifest_path)
  message("Manifest written to ", manifest_path)
  if (!is.null(candidates)) {
    write_csv(candidates, file.path(output_dir, "candidates.csv"))
  }
  write_csv(extraction_info(data_dir, classifier, simulate, list(...)),
            file.path(output_dir, "extraction_info.csv"))

  if (make_zip && !simulate) pack_clips(manifest, output_dir)

  message("Done! The clips in ", file.path(output_dir, "clips"),
          " are ready for validation in the BirdNET GUI (review).")
  invisible(manifest)
}

#' Provenance of an extraction run
#'
#' @param data_dir Character scalar, folder of the selection tables.
#' @param classifier Character scalar or `NULL`, label of the classifier.
#' @param simulate Logical scalar, whether the cut was simulated.
#' @param args Named list of the arguments passed to [select_clips()].
#' @return A tibble with character columns `key` and `value`, one row per
#'   item.
#' @noRd
extraction_info <- function(data_dir, classifier, simulate, args) {
  as_value <- function(x) {
    if (is.null(x)) return("NULL")
    if (is.data.frame(x)) return(paste0("<data frame, ", nrow(x), " rows>"))
    paste(format(x), collapse = ", ")
  }
  base <- tibble(
    key = c("date", "sheepdog_version", "r_version", "data_dir",
            "classifier", "simulate"),
    value = c(format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
              as.character(utils::packageVersion("sheepdog")),
              paste(R.version$major, R.version$minor, sep = "."),
              data_dir, if (is.null(classifier)) NA_character_ else classifier,
              as.character(simulate)))
  if (length(args) == 0) return(base)
  bind_rows(base, tibble(key = paste0("select_clips.", names(args)),
                         value = map_chr(args, as_value)))
}

#' Cut clips of annotated calls, keeping their source
#'
#' Cuts one clip per call annotated by hand (from [read_annotation_tables()],
#' e.g. Raven selection tables) into
#' `<output_dir>/clips/<species_folder>/<clip_file>`, one folder per species,
#' the layout of the BirdNET training folders. Each clip keeps the record of
#' where it came from in two places:
#'
#' * its file name, `<recording>_<begin>s_<species_folder>.wav`, where
#'   `<begin>` is the start of the call in the source recording, in seconds
#'   with three decimals, followed by the values of `name_fields`, if any
#'   (e.g. `..._boa_ran_type-1_good.wav`); a suffix `_2`, `_3`, ...
#'   separates calls with the same name, e.g. from two annotators;
#' * the table `<output_dir>/annotation_clips.csv`, one row per clip, with
#'   the source recording and its path, the times of the call in the
#'   recording and in the clip, the frequency band, the annotator, the
#'   annotation table it came from and every other column of
#'   `annotations` (such as those kept by `read_annotation_tables(keep = )`).
#'
#' The name is for reading at a glance: the values of `name_fields` lose
#' every character other than letters, digits, `.` and `-` (a run of them
#' becomes `-`; `NA` is written `NA`). The table keeps them as they were.
#'
#' Exporting the selections as clips from the annotation software usually
#' renames the files, so the link to the source recording has to be rebuilt
#' by hand; here it is never lost.
#'
#' **Length.** With `clip_length = NULL`, each clip spans the call plus
#' `padding` seconds on each side. With a number, every clip lasts
#' `clip_length` seconds, centred on the middle of the call (e.g. 3 s for
#' BirdNET training); calls longer than that are cut, with a warning. Clips
#' never start before 0; a clip that runs past the end of the recording is
#' shorter than asked (the length of the recordings is not read).
#'
#' **Source recordings.** The path comes from the `begin_path` column when
#' the annotation tables give one (Raven tables with `Begin Path`), or else
#' from the audio files in `audio_dir`, found by the name of the recording
#' without its extension. A recording that is not found gets the status
#' `"audio_not_found"`; a name shared by two files is an error.
#'
#' @param annotations A data frame (or tibble) returned by
#'   [read_annotation_tables()], one row per call. Rows of recordings with
#'   no call are left out.
#' @param output_dir Character scalar, path to the output folder; created if
#'   needed.
#' @param audio_dir `NULL` or character vector of folders searched
#'   recursively for the source recordings. Needed when `annotations` has no
#'   `begin_path`.
#' @param clip_length `NULL` or positive numeric scalar, the length of every
#'   clip in seconds (see Length).
#' @param padding Non-negative numeric scalar, seconds added before and
#'   after each call when `clip_length` is `NULL`.
#' @param species_map `NULL` or a named character vector, the species folder
#'   of each label, as `c("Boana raniceps" = "boa_ran")`. Every label must be
#'   named. `NULL` uses the label with every run of characters other than
#'   letters and digits replaced by `_`.
#' @param audio_ext Character vector, extensions of the audio files searched
#'   in `audio_dir` (case is ignored).
#' @param name_fields `NULL` or a character vector of columns of
#'   `annotations` whose values are added to the clip name, in order, after
#'   the species: e.g. `c("call_type", "quality")`, or `"confidence"` for
#'   clips of BirdNET detections (read with
#'   `read_annotation_tables(keep = )`).
#' @inheritParams select_clips
#' @inheritParams cut_clips
#'
#' @return A tibble (class `tbl_df`), the table written to
#'   `annotation_clips.csv`: `species_folder`, `clip_file`, `status` (as in
#'   [cut_clips()]), `recording`, `species_label`, `begin_time` and
#'   `end_time` (the call in the recording, s), `call_start_in_clip` and
#'   `call_end_in_clip` (the call in the clip, s), `clip_start` and
#'   `duration` (the clip in the recording, s), `low_freq`, `high_freq`,
#'   `annotator`, `recording_date`, `recording_hour` (from names of the form
#'   `<...>_YYYYMMDD_HHMMSS`), `source_audio`, `begin_path`,
#'   `source_table` and the other columns of `annotations` (but
#'   `has_call` and `complete`). With `simulate = TRUE` nothing is
#'   written.
#' @seealso [read_annotation_tables()], [cut_clips()].
#' @examples
#' # A Raven selection table with two calls, and a 15-s silent recording
#' # (16-bit PCM WAV) written with base R
#' tmp <- file.path(tempdir(), "annotated")
#' dir.create(tmp, showWarnings = FALSE)
#' raven <- data.frame(
#'   Selection = c(1, 2), View = "Spectrogram 1", Channel = 1,
#'   `Begin Time (s)` = c(4.2, 10.1), `End Time (s)` = c(4.9, 11.5),
#'   Species = "boa-ran", check.names = FALSE)
#' utils::write.table(raven,
#'   file.path(tmp, "S1_20240101_200000.Table.1.selections.txt"),
#'   sep = "\t", row.names = FALSE, quote = FALSE)
#' wav <- file.path(tmp, "S1_20240101_200000.wav")
#' n <- 15 * 8000
#' con <- file(wav, "wb")
#' writeChar("RIFF", con, eos = NULL)
#' writeBin(as.integer(36 + 2 * n), con, size = 4, endian = "little")
#' writeChar("WAVEfmt ", con, eos = NULL)
#' writeBin(16L, con, size = 4, endian = "little")
#' writeBin(c(1L, 1L), con, size = 2, endian = "little")
#' writeBin(c(8000L, 16000L), con, size = 4, endian = "little")
#' writeBin(c(2L, 16L), con, size = 2, endian = "little")
#' writeChar("data", con, eos = NULL)
#' writeBin(as.integer(2 * n), con, size = 4, endian = "little")
#' writeBin(integer(n), con, size = 2, endian = "little")
#' close(con)
#' ann <- read_annotation_tables(tmp)
#' out <- file.path(tempdir(), "annotation_clips")
#' # Other columns of the tables (a call type, a quality grade, the
#' # confidence of a BirdNET detection) can be kept and put in the name:
#' # read_annotation_tables(tmp, keep = "call_type") and then
#' # annotations_to_clips(ann, out, name_fields = "call_type")
#' # 3-s clips centred on each call; check before cutting
#' clips <- annotations_to_clips(ann, out, audio_dir = tmp, clip_length = 3,
#'                               simulate = TRUE)
#' clips[, c("clip_file", "clip_start", "call_start_in_clip", "status")]
#' if (requireNamespace("av", quietly = TRUE)) {
#'   clips <- annotations_to_clips(ann, out, audio_dir = tmp,
#'                                 clip_length = 3)
#'   list.files(out, recursive = TRUE)
#' }
#' @export
annotations_to_clips <- function(annotations, output_dir, audio_dir = NULL,
                                 clip_length = NULL, padding = 0,
                                 species_map = NULL,
                                 audio_ext = c("wav", "flac", "mp3", "ogg",
                                               "m4a", "aac"),
                                 name_fields = NULL,
                                 remap_from = NULL, remap_to = NULL,
                                 simulate = FALSE) {
  check_data_frame(annotations, "annotations")
  if (!is.null(name_fields)) {
    if (!is.character(name_fields) || length(name_fields) == 0 ||
        anyNA(name_fields)) {
      stop("`name_fields` must be NULL or a character vector of column ",
           "names.", call. = FALSE)
    }
    check_columns(annotations, name_fields, "annotations",
                  hint = "Keep them with read_annotation_tables(keep = ).")
  }
  check_columns(annotations, c("recording", "species_label", "begin_time",
                               "end_time", "has_call"), "annotations",
                hint = "Read it with read_annotation_tables().")
  check_string(output_dir, "output_dir")
  check_number(clip_length, "clip_length", lower = 0, open = TRUE,
               null_ok = TRUE)
  check_number(padding, "padding", lower = 0)
  check_flag(simulate, "simulate")
  if (!is.null(audio_dir) &&
      (!is.character(audio_dir) || length(audio_dir) == 0 ||
       anyNA(audio_dir) || !all(dir.exists(audio_dir)))) {
    stop("`audio_dir` must be NULL or existing folder(s).", call. = FALSE)
  }
  if (!is.character(audio_ext) || length(audio_ext) == 0 ||
      anyNA(audio_ext)) {
    stop("`audio_ext` must be a character vector of extensions.",
         call. = FALSE)
  }

  # 1. the calls; recordings annotated with no call give no clip
  calls <- tibble::as_tibble(annotations) |>
    filter(has_call)
  n_empty <- sum(!annotations$has_call)
  if (n_empty > 0) {
    message(n_empty, " row(s) of recordings with no call give no clip.")
  }
  if (nrow(calls) == 0) stop("`annotations` has no call.", call. = FALSE)
  for (col in c("low_freq", "high_freq", "annotator", "source_table",
                "begin_path")) {
    if (!col %in% names(calls)) calls[[col]] <- NA_character_
  }

  # 2. the species folder of each call
  if (is.null(species_map)) {
    calls$species_folder <- str_replace_all(str_trim(calls$species_label),
                                            "[^A-Za-z0-9]+", "_")
  } else {
    if (!is.character(species_map) || is.null(names(species_map))) {
      stop("`species_map` must be a named character vector.", call. = FALSE)
    }
    unmapped <- setdiff(unique(calls$species_label), names(species_map))
    if (length(unmapped) > 0) {
      stop("Label(s) not in `species_map`: ",
           paste(utils::head(unmapped, 5), collapse = ", "), call. = FALSE)
    }
    calls$species_folder <- unname(species_map[calls$species_label])
  }

  # 3. the source recording: the path of the tables, else audio_dir
  from_tables <- remap_path(calls$begin_path, remap_from, remap_to)
  need_dir <- is.na(from_tables)
  calls$source_audio <- from_tables
  if (any(need_dir)) {
    if (is.null(audio_dir)) {
      stop("The annotations give no recording path (`begin_path`): set ",
           "`audio_dir`.", call. = FALSE)
    }
    ext_re <- paste0("\\.(", paste(audio_ext, collapse = "|"), ")$")
    files <- unlist(lapply(audio_dir, list.files, pattern = ext_re,
                           recursive = TRUE, full.names = TRUE,
                           ignore.case = TRUE))
    stems <- recording_stem(files)
    wanted <- unique(calls$recording[need_dir])
    shared <- wanted[wanted %in% stems[duplicated(stems)]]
    if (length(shared) > 0) {
      stop("Recording(s) matching more than one audio file in `audio_dir`: ",
           paste(utils::head(shared, 5), collapse = ", "), call. = FALSE)
    }
    calls$source_audio[need_dir] <-
      files[match(calls$recording[need_dir], stems)]
    n_missing <- sum(is.na(calls$source_audio))
    if (n_missing > 0) {
      message(n_missing, " call(s) of recordings not found in `audio_dir`.")
    }
  }
  calls$begin_path <- calls$source_audio

  # 4. the clip around each call, never before the start of the recording
  if (is.null(clip_length)) {
    calls$clip_start <- pmax(calls$begin_time - padding, 0)
    calls$duration <- calls$end_time + padding - calls$clip_start
  } else {
    mid <- (calls$begin_time + calls$end_time) / 2
    calls$clip_start <- pmax(mid - clip_length / 2, 0)
    calls$duration <- clip_length
    n_long <- sum(calls$end_time - calls$begin_time > clip_length)
    if (n_long > 0) {
      warning(n_long, " call(s) longer than `clip_length` are cut in their ",
              "clip; see `call_start_in_clip` and `call_end_in_clip`.",
              call. = FALSE)
    }
  }
  calls$call_start_in_clip <- pmax(calls$begin_time - calls$clip_start, 0)
  calls$call_end_in_clip <- pmin(calls$end_time - calls$clip_start,
                                 calls$duration)

  # 5. a name that carries the source recording and the time of the call;
  # repeated names (same call by two annotators) get a suffix
  base <- paste0(calls$recording, "_",
                 formatC(calls$begin_time, format = "f", digits = 3), "s_",
                 calls$species_folder)
  for (col in name_fields) {
    value <- as.character(calls[[col]])
    value[is.na(value)] <- "NA"
    value <- str_replace_all(str_trim(value), "[^A-Za-z0-9.-]+", "-")
    base <- paste0(base, "_", value)
  }
  nth <- stats::ave(seq_along(base), base, FUN = seq_along)
  calls$clip_file <- paste0(base, ifelse(nth > 1, paste0("_", nth), ""),
                            ".wav")
  calls <- bind_cols(calls, parse_date_hour(calls$recording))

  # the other columns of the annotations (e.g. kept with
  # read_annotation_tables(keep = )) follow, so no metadata is lost
  others <- setdiff(names(annotations), c("has_call", "complete"))
  manifest <- calls |>
    select(species_folder, clip_file, recording, species_label, begin_time,
           end_time, call_start_in_clip, call_end_in_clip, clip_start,
           duration, low_freq, high_freq, annotator, recording_date,
           recording_hour, source_audio, begin_path, source_table,
           any_of(others))
  manifest <- cut_clips(manifest, output_dir, simulate = simulate) |>
    relocate(status, .after = clip_file)

  # 6. the table that links each clip to its source, written whole or not
  # at all
  if (!simulate) {
    path <- file.path(output_dir, "annotation_clips.csv")
    tmp <- tempfile("annotation_clips", tmpdir = output_dir, fileext = ".csv")
    write_csv(manifest, tmp, na = "")
    file.rename(tmp, path)
    message("Clip table written to ", path)
  }
  manifest
}
