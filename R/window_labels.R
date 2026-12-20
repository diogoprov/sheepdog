# Window-level ground truth (issue #185): annotation tables with the start
# and end of each call are turned into labels of the classifier windows of
# fully annotated recordings, which give precision and recall per window
# and threshold, and an out-of-sample check of the calibration.

#' Read annotation tables
#'
#' Reads tables of calls annotated by hand, one row per call with its start
#' and end time within a recording, such as the selection tables saved by
#' Raven or the export of an annotation platform. They are the input of
#' [annotations_to_windows()], which labels the windows of the classifier.
#'
#' Two formats are read:
#'
#' - `"raven"`: tab-separated Raven selection tables, one per recording.
#'   The recording is taken from the `Begin Path` column when the table has
#'   one (with `File Offset (s)` as the time within the recording, as in
#'   tables that span several recordings); otherwise from the name of the
#'   table, without the suffix Raven adds (`.Table.1.selections.txt`) and
#'   without the audio extension. Raven writes one row per view
#'   (`Waveform 1`, `Spectrogram 1`) for each call; only the rows of one
#'   view are kept. A table with a header and no row is a recording
#'   annotated with no call.
#' - `"csv"`: comma-separated tables with the columns `recording` (or
#'   `begin_path`), `begin_time`, `end_time` and the species column. A row
#'   with an empty species and empty times is a recording annotated with no
#'   call. A logical column `complete` gives the completeness per recording.
#'
#' **Complete recordings.** A recording is complete when every call of the
#' species listed for it was marked: windows of a complete recording
#' without a call are true negatives. Recordings that were only partly
#' annotated must not be used for recall. `complete = TRUE` declares every
#' table complete; a character vector names the complete recordings (by
#' file name without extension), and the others are kept with
#' `complete = FALSE`, so that [annotations_to_windows()] leaves them out.
#'
#' @param path Character vector of paths to annotation tables or to folders,
#'   searched recursively for files matching `pattern`.
#' @param format Character scalar, one of `"raven"` or `"csv"`.
#' @param species_column `NULL` or character scalar, the column (after
#'   standardisation of the names: lower case, `_` for spaces, no units)
#'   with the species of each call. `NULL` takes the first of
#'   `species_code`, `species`, `annotation`, `label` and `class`.
#' @param pattern `NULL` or character scalar, regular expression for the
#'   file names searched in folders. `NULL` uses `"\\.txt$"` for `"raven"`
#'   and `"\\.csv$"` for `"csv"`.
#' @param complete `TRUE` or a character vector of recording names (file
#'   names without extension): the recordings that were fully annotated. A
#'   `complete` column of a `"csv"` table takes precedence.
#' @param keep `NULL` or a character vector of other columns to retain, as
#'   text, e.g. `c("call_type", "quality", "confidence")` for the type of
#'   call, a quality grade or the score of a BirdNET detection. Names are
#'   standardised like the columns (`"Call Type"` becomes `call_type`). A
#'   column missing from some tables is `NA` in their rows; a column found
#'   in no table is an error.
#'
#' @return A tibble (class `tbl_df`) with one row per call, and one row
#'   per recording annotated with no call: `recording` (file name without
#'   extension), `source_table`, `species_label` (the species as written,
#'   `NA` for a recording with no call), `begin_time` and `end_time`
#'   (seconds within the recording, `NA` for a recording with no call),
#'   `low_freq`, `high_freq` and `annotator` (`NA` when the table has no
#'   such column), `has_call` (logical) and `complete` (logical); also
#'   `begin_path` when the tables give it, and the columns of `keep`.
#' @seealso [annotations_to_windows()], [window_performance()].
#' @export
#' @examples
#' # a Raven selection table of one recording, with two calls (two views)
#' tmp <- file.path(tempdir(), "annotations")
#' dir.create(tmp, showWarnings = FALSE)
#' raven <- data.frame(
#'   Selection = c(1, 1, 2, 2),
#'   View = rep(c("Waveform 1", "Spectrogram 1"), 2),
#'   Channel = 1,
#'   `Begin Time (s)` = c(4.2, 4.2, 10.1, 10.1),
#'   `End Time (s)` = c(4.9, 4.9, 11.5, 11.5),
#'   Species = "boa-ran", check.names = FALSE)
#' utils::write.table(raven,
#'   file.path(tmp, "S1_20240101_200000.Table.1.selections.txt"),
#'   sep = "\t", row.names = FALSE, quote = FALSE)
#' read_annotation_tables(tmp)
read_annotation_tables <- function(path, format = c("raven", "csv"),
                                   species_column = NULL, pattern = NULL,
                                   complete = TRUE, keep = NULL) {
  format <- match.arg(format)
  if (!is.null(keep) && (!is.character(keep) || length(keep) == 0 ||
                           anyNA(keep) || any(!nzchar(keep)))) {
    stop("`keep` must be NULL or a character vector of column names.",
         call. = FALSE)
  }
  keep <- unique(standardise_names(keep))
  reserved <- intersect(keep, c("recording", "source_table", "species_label",
                                "begin_time", "end_time", "low_freq",
                                "high_freq", "annotator", "has_call",
                                "complete", "begin_path"))
  if (length(reserved) > 0) {
    stop("Column(s) of `keep` already in the output: ",
         paste(reserved, collapse = ", "), call. = FALSE)
  }
  if (!is.character(path) || length(path) == 0 || anyNA(path)) {
    stop("`path` must be a character vector of files or folders.",
         call. = FALSE)
  }
  check_string(species_column, "species_column", null_ok = TRUE)
  check_string(pattern, "pattern", null_ok = TRUE)
  if (!isTRUE(complete) &&
      !(is.character(complete) && length(complete) > 0 && !anyNA(complete))) {
    stop("`complete` must be TRUE or a character vector of recording names.",
         call. = FALSE)
  }
  if (is.null(pattern)) {
    pattern <- if (format == "raven") "\\.txt$" else "\\.csv$"
  }

  # 1. the files: given directly, or found in the folders
  absent <- path[!file.exists(path)]
  if (length(absent) > 0) {
    stop("Not found: ", paste(absent, collapse = ", "), call. = FALSE)
  }
  is_dir <- dir.exists(path)
  files <- c(path[!is_dir],
             unlist(lapply(path[is_dir], list.files, pattern = pattern,
                           recursive = TRUE, full.names = TRUE)))
  files <- sort(unique(files))
  if (length(files) == 0) {
    stop("No annotation table found matching ", pattern, ".", call. = FALSE)
  }

  # 2. each table, read as text so that an empty table keeps its columns
  tables <- lapply(files, function(f) {
    tb <- if (format == "raven") {
      read_tsv(f, col_types = cols(.default = col_character()),
               na = c("", "NA"), progress = FALSE, show_col_types = FALSE)
    } else {
      read_csv(f, col_types = cols(.default = col_character()),
               na = c("", "NA"), progress = FALSE, show_col_types = FALSE)
    }
    names(tb) <- standardise_names(names(tb))
    found <- intersect(keep, names(tb))
    extra <- tb[found]
    rows <- annotation_rows(tb, f, format, species_column)
    # the kept columns follow the rows of the calls (one view of Raven)
    if ("view" %in% names(tb) && nrow(tb) > 0 && nrow(rows) < nrow(tb)) {
      views <- unique(tb$view)
      one <- views[str_detect(views, "^Spectrogram")][1]
      if (is.na(one)) one <- views[1]
      extra <- extra[tb$view == one, , drop = FALSE]
    }
    for (col in keep) {
      rows[[col]] <- if (col %in% found && nrow(extra) == nrow(rows)) {
        extra[[col]]
      } else NA_character_
    }
    attr(rows, "found") <- found
    rows
  })
  absent <- setdiff(keep, unlist(lapply(tables, attr, "found")))
  if (length(absent) > 0) {
    stop("Column(s) of `keep` in no annotation table: ",
         paste(absent, collapse = ", "), call. = FALSE)
  }
  out <- list_rbind(tables)

  # 3. completeness: a csv column wins, otherwise the argument
  if (!"complete" %in% names(out)) {
    out$complete <- if (isTRUE(complete)) TRUE else
      out$recording %in% complete
    if (!isTRUE(complete)) {
      unknown <- setdiff(complete, out$recording)
      if (length(unknown) > 0) {
        warning("Recording(s) in `complete` without an annotation table: ",
                paste(utils::head(unknown, 5), collapse = ", "),
                if (length(unknown) > 5) ", ...", call. = FALSE)
      }
    }
  }
  # one value per recording
  mixed <- out |>
    distinct(recording, complete) |>
    count(recording) |>
    filter(n > 1)
  if (nrow(mixed) > 0) {
    stop("`complete` differs between rows of the same recording: ",
         paste(utils::head(mixed$recording, 5), collapse = ", "),
         call. = FALSE)
  }

  n_rec <- n_distinct(out$recording)
  message(sum(out$has_call), " call(s) read from ", n_rec,
          " recording(s), ", n_distinct(out$recording[out$complete]),
          " of them complete.")
  out
}

#' Rows of one annotation table
#'
#' @param tb A tibble read as text, with standardised names.
#' @param file Character scalar, path of the table.
#' @param format Character scalar, `"raven"` or `"csv"`.
#' @param species_column `NULL` or character scalar.
#' @return A tibble in the format of read_annotation_tables().
#' @noRd
annotation_rows <- function(tb, file, format, species_column) {
  sp_col <- species_column
  if (is.null(sp_col)) {
    sp_col <- intersect(c("species_code", "species", "annotation", "label",
                          "class"), names(tb))[1]
  }
  if (is.na(sp_col) || !sp_col %in% names(tb)) {
    stop("Table ", file, " has no species column",
         if (!is.null(species_column)) paste0(" `", species_column, "`"),
         ". Columns found: ", paste(names(tb), collapse = ", "),
         ". Set `species_column`.", call. = FALSE)
  }
  needed <- c("begin_time", "end_time")
  if (format == "csv" && !any(c("recording", "begin_path") %in% names(tb))) {
    needed <- c(needed, "recording")
  }
  check_columns(tb, needed, paste0("table ", file))

  # Raven repeats each call once per view: keep one view
  if ("view" %in% names(tb) && nrow(tb) > 0) {
    views <- unique(tb$view)
    keep <- views[str_detect(views, "^Spectrogram")][1]
    if (is.na(keep)) keep <- views[1]
    tb <- filter(tb, view == keep)
  }

  num <- function(x) suppressWarnings(as.numeric(x))
  has_path <- "begin_path" %in% names(tb)
  out <- tibble(
    begin_time = num(tb$begin_time),
    end_time = num(tb$end_time),
    species_label = tb[[sp_col]],
    low_freq = if ("low_freq" %in% names(tb)) num(tb$low_freq) else
      NA_real_,
    high_freq = if ("high_freq" %in% names(tb)) num(tb$high_freq) else
      NA_real_,
    annotator = if ("annotator" %in% names(tb)) tb$annotator else
      NA_character_)
  # with Begin Path, the time within the recording is the file offset
  if (has_path && "file_offset" %in% names(tb)) {
    dur <- out$end_time - out$begin_time
    out$begin_time <- num(tb$file_offset)
    out$end_time <- out$begin_time + dur
  }
  if (has_path) out$begin_path <- remap_path(tb$begin_path)
  out$recording <- if (has_path) {
    recording_stem(tb$begin_path)
  } else if ("recording" %in% names(tb)) {
    recording_stem(tb$recording)
  } else {
    recording_stem(str_remove(basename(file),
                              "\\.Table\\.[0-9]+\\.selections?\\.txt$"))
  }
  if ("complete" %in% names(tb)) {
    cmp <- toupper(tb$complete)
    if (!all(cmp %in% c("TRUE", "FALSE", NA))) {
      stop("The column `complete` of ", file, " must be TRUE or FALSE.",
           call. = FALSE)
    }
    out$complete <- cmp == "TRUE"
  }

  # a recording annotated with no call: no time and no species
  no_call <- is.na(out$begin_time) & is.na(out$end_time) &
    (is.na(out$species_label) | out$species_label == "")
  out$species_label[no_call] <- NA_character_
  out$has_call <- !no_call
  bad <- out$has_call & (is.na(out$begin_time) | is.na(out$end_time) |
                           out$begin_time < 0 |
                           out$end_time <= out$begin_time |
                           is.na(out$species_label))
  if (any(bad)) {
    stop("Table ", file, " has ", sum(bad), " call(s) without a species ",
         "or with times that are missing, negative or not increasing ",
         "(e.g. row ", which(bad)[1], ").", call. = FALSE)
  }
  if (nrow(out) == 0) {
    # header only: a recording annotated with no call
    rec <- recording_stem(str_remove(basename(file),
                                     "\\.Table\\.[0-9]+\\.selections?\\.txt$"))
    out <- tibble(begin_time = NA_real_, end_time = NA_real_,
                  species_label = NA_character_, low_freq = NA_real_,
                  high_freq = NA_real_, annotator = NA_character_,
                  recording = rec, has_call = FALSE)
  }
  out$source_table <- file
  relocate(out, recording, source_table, species_label)
}

#' File name of a recording without folder and extension
#'
#' @param x Character vector of paths or file names.
#' @return Character vector.
#' @noRd
recording_stem <- function(x) {
  tools::file_path_sans_ext(basename(remap_path(x)))
}

#' Label the classifier windows from annotated calls
#'
#' Turns the calls of fully annotated recordings (from
#' [read_annotation_tables()]) into one label per classifier window and
#' species, and adds the score the classifier gave the species in that
#' window. Every window of the recording is labelled, with or without a
#' prediction, so the result shows what the classifier misses, also below
#' `min_confidence`.
#'
#' **Windows.** The windows start at 0, `step`, `2 * step`, ... while the
#' start is before the end of the recording, and last `window` seconds (the
#' last one is cut at the end of the recording). Use the window length and
#' overlap the classifier was run with: for BirdNET, `window = 3` and
#' `step = 3 - overlap`. With overlapping windows, one call falls in
#' several windows, which are not independent: [window_performance()]
#' resamples whole recordings.
#'
#' **Overlap rule.** A window is `"positive"` for a species when one of its
#' calls overlaps the window enough: with `overlap_rule = "fraction"`, by
#' at least `min_overlap` times the length of the call or of the window,
#' whichever is shorter (so a short call counts when most of it is in the
#' window, and a long chorus counts when it fills most of the window); with
#' `"seconds"`, by at least `min_overlap` seconds. A window that a call
#' touches without reaching the rule is `"uncertain"`; one that no call
#' touches is `"negative"`. The rule changes the labels: report it.
#'
#' **Scores.** The score of a window is the highest `confidence` of the
#' species among the predictions of the recording whose `file_offset` is
#' the start of the window; `NA` when there is none at or above
#' `min_confidence`. Predictions whose offset falls on no window start are
#' counted in a warning: check `window` and `step`.
#'
#' **Species.** An annotation label matches a species of `detections` when
#' it equals its `species_code`, its short code (the part after the last
#' `_`, e.g. `boa-ran`) or its scientific name (the part before), ignoring
#' case. Every complete recording is labelled for every species in
#' `species`, so a recording annotated with no call of a species gives
#' negative windows for it: list only the species the annotators looked
#' for.
#'
#' @param annotations A data frame from [read_annotation_tables()].
#'   Recordings with `complete = FALSE` are left out.
#' @param detections A data frame of predictions, as returned by
#'   [read_selection_tables()], with `site`, `species_code`, `confidence`,
#'   `begin_path` and `file_offset`, including those of the annotated
#'   recordings.
#' @param species `NULL` or character vector of species (codes, short codes
#'   or scientific names) to label. `NULL` labels the species found in the
#'   annotations.
#' @param window Numeric scalar > 0, length of a classifier window (s).
#' @param step Numeric scalar > 0, time between the starts of consecutive
#'   windows (s): `window` without overlap.
#' @param recording_duration `NULL`, a numeric scalar (s), or a data frame
#'   with the columns `recording` and `duration`. `NULL` reads the length
#'   of each recording from its audio file (`begin_path` of the
#'   predictions or of the annotations) with the 'av' package.
#' @param overlap_rule Character scalar, `"fraction"` or `"seconds"`.
#' @param min_overlap Numeric scalar > 0: a fraction in (0, 1] with
#'   `overlap_rule = "fraction"`, seconds with `"seconds"`.
#' @param min_confidence Numeric scalar in \[0, 1\], the lowest score kept
#'   in the selection tables.
#' @param inclusion_prob `NULL`, a numeric scalar in (0, 1], or a data
#'   frame with `source_audio` (or `recording`) and `inclusion_prob`, such
#'   as the clip manifest of a `"random_recordings"` draw. With
#'   `clip_start` and `clip_end` (minute occasions), each window takes the
#'   probability of the occasion that holds its start. `NULL` gives every
#'   window the weight of 1.
#' @param remap_from,remap_to `NULL` or character scalars. Remapping of the
#'   audio paths of `detections`, as in [select_clips()].
#'
#' @return A tibble (class `tbl_df`) with one row per recording, window
#'   and species: `site`, `recording`, `begin_path`, `species_code`,
#'   `window_start`, `window_end`, `file_offset` (the window start, for
#'   [score_detections()]), `label` (`"positive"`, `"negative"` or
#'   `"uncertain"`), `overlap` (seconds of the window covered by calls),
#'   `confidence` (`NA` without a prediction at or above `min_confidence`)
#'   and `inclusion_prob`.
#' @seealso [read_annotation_tables()], [window_performance()],
#'   [window_calibration()], [recall_ceiling()].
#' @export
#' @examples
#' sp <- "Boana raniceps_boa-ran"
#' ann <- data.frame(
#'   recording = "S1_20240101_200000", source_table = "a.txt",
#'   species_label = "boa-ran", begin_time = c(4.2, 10.1),
#'   end_time = c(4.9, 11.5), low_freq = NA, high_freq = NA,
#'   annotator = NA, has_call = TRUE, complete = TRUE)
#' det <- data.frame(
#'   site = "S1", species_code = sp,
#'   begin_path = "/r/S1_20240101_200000.wav",
#'   file_offset = c(3, 9, 15), confidence = c(0.8, 0.4, 0.2))
#' annotations_to_windows(ann, det, recording_duration = 18)
annotations_to_windows <- function(annotations, detections, species = NULL,
                                   window = 3, step = window,
                                   recording_duration = NULL,
                                   overlap_rule = c("fraction", "seconds"),
                                   min_overlap = 0.5, min_confidence = 0.1,
                                   inclusion_prob = NULL,
                                   remap_from = NULL, remap_to = NULL) {
  overlap_rule <- match.arg(overlap_rule)
  ann <- as_input_table(annotations,
                        c("recording", "species_label", "begin_time",
                          "end_time", "has_call", "complete"),
                        "annotations", numeric = c("begin_time", "end_time"))
  det <- check_detections(detections,
                          c("site", "species_code", "confidence",
                            "begin_path", "file_offset"))
  check_number(window, "window", lower = 0, open = TRUE)
  check_number(step, "step", lower = 0, upper = window)
  if (step <= 0) stop("`step` must be greater than 0.", call. = FALSE)
  check_prob(min_confidence, "min_confidence")
  if (overlap_rule == "fraction") {
    check_number(min_overlap, "min_overlap", lower = 0, upper = 1)
  } else {
    check_number(min_overlap, "min_overlap", lower = 0, upper = window)
  }
  if (min_overlap <= 0) {
    stop("`min_overlap` must be greater than 0.", call. = FALSE)
  }

  if (!is.logical(ann$complete) || !is.logical(ann$has_call) ||
      anyNA(ann$complete) || anyNA(ann$has_call)) {
    stop("`complete` and `has_call` of `annotations` must be TRUE or FALSE.",
         call. = FALSE)
  }

  # 1. complete recordings only
  n_incomplete <- n_distinct(ann$recording[!ann$complete])
  if (n_incomplete > 0) {
    message(n_incomplete, " recording(s) not completely annotated are ",
            "left out.")
  }
  ann <- filter(ann, complete)
  if (nrow(ann) == 0) {
    stop("No completely annotated recording in `annotations`.",
         call. = FALSE)
  }

  # 2. predictions of the annotated recordings, by species
  det <- det |>
    mutate(begin_path = remap_path(begin_path, remap_from, remap_to),
           recording = recording_stem(begin_path),
           site = as.character(site)) |>
    filter(recording %in% ann$recording)
  if (nrow(det) == 0) {
    warning("No prediction of any species in the annotated recordings: ",
            "every window gets `confidence = NA`. Check that the ",
            "recordings are those of `detections`.", call. = FALSE)
  }
  codes <- unique(as.character(detections$species_code))
  ann$species_code <- match_species(ann$species_label, codes)
  if (is.null(species)) {
    sp_codes <- unique(stats::na.omit(ann$species_code))
  } else {
    if (!is.character(species) || anyNA(species)) {
      stop("`species` must be a character vector.", call. = FALSE)
    }
    sp_codes <- unique(match_species(species, codes))
  }
  if (length(sp_codes) == 0) {
    stop("No species to label.", call. = FALSE)
  }
  off_list <- ann$has_call & !ann$species_code %in% sp_codes
  if (any(off_list)) {
    message(sum(off_list), " call(s) of species not in `species` are ",
            "ignored.")
  }

  # 3. length of each recording
  recs <- distinct(ann, recording)
  paths <- bind_rows(
    distinct(det, recording, begin_path),
    if ("begin_path" %in% names(ann))
      distinct(filter(ann, !is.na(begin_path)), recording, begin_path)) |>
    distinct(recording, .keep_all = TRUE)
  recs <- left_join(recs, paths, by = "recording")
  recs$duration <- recording_lengths(recs, recording_duration)
  no_dur <- is.na(recs$duration)
  if (any(no_dur)) {
    warning(sum(no_dur), " recording(s) without a known length are left ",
            "out: ", paste(utils::head(recs$recording[no_dur], 3),
                           collapse = ", "),
            ". Set `recording_duration`.", call. = FALSE)
    recs <- recs[!no_dur, ]
  }
  if (nrow(recs) == 0) stop("No recording left.", call. = FALSE)
  site_of <- distinct(det, recording, site) |>
    distinct(recording, .keep_all = TRUE)
  recs <- left_join(recs, site_of, by = "recording")
  if ("site" %in% names(ann)) {
    ann_site <- distinct(ann, recording, site_ann = as.character(site)) |>
      distinct(recording, .keep_all = TRUE)
    recs <- recs |>
      left_join(ann_site, by = "recording") |>
      mutate(site = coalesce(site, site_ann)) |>
      select(-site_ann)
  }

  # 4. the windows of every recording x species
  wins <- recs |>
    mutate(window_start = map(duration, \(d) {
      s <- seq(0, d, by = step)
      s[s < d - 1e-9]
    })) |>
    unnest(window_start) |>
    mutate(window_end = pmin(window_start + window, duration)) |>
    cross_join(tibble(species_code = sp_codes))

  # 5. labels from the calls
  calls <- ann |>
    filter(has_call, species_code %in% sp_codes) |>
    select(recording, species_code, begin_time, end_time)
  lab <- wins |>
    select(recording, species_code, window_start, window_end) |>
    inner_join(calls, by = c("recording", "species_code"),
               relationship = "many-to-many") |>
    mutate(ov = pmax(0, pmin(end_time, window_end) -
                       pmax(begin_time, window_start))) |>
    filter(ov > 0) |>
    mutate(need = if (overlap_rule == "fraction")
      min_overlap * pmin(end_time - begin_time, window_end - window_start)
      else min_overlap,
      enough = ov >= need - 1e-9) |>
    group_by(recording, species_code, window_start) |>
    summarise(overlap = min(sum(ov), first(window_end) - first(window_start)),
              any_enough = any(enough), .groups = "drop")
  wins <- wins |>
    left_join(lab, by = c("recording", "species_code", "window_start")) |>
    mutate(label = case_when(is.na(overlap) ~ "negative",
                             any_enough ~ "positive",
                             .default = "uncertain"),
           overlap = coalesce(overlap, 0))

  # 6. scores of the classifier
  wins <- window_scores(wins, det, sp_codes, min_confidence)

  # 7. inclusion probabilities
  wins$inclusion_prob <- window_inclusion(wins, inclusion_prob)

  n_lab <- count(wins, label)
  message(nrow(wins), " windows labelled in ", nrow(recs),
          " recording(s) and ", length(sp_codes), " species (",
          paste(n_lab$n, n_lab$label, collapse = ", "), "; rule ",
          overlap_rule, " >= ", min_overlap, ").")
  wins |>
    transmute(site, recording, begin_path, species_code, window_start,
              window_end, file_offset = window_start, label, overlap,
              confidence, inclusion_prob) |>
    arrange(site, recording, species_code, window_start)
}

#' Score of each window
#'
#' The highest confidence of the species among the predictions of the
#' recording whose offset is the start of the window.
#'
#' @param wins A data frame of windows with `recording`, `species_code` and
#'   `window_start`.
#' @param det A data frame of predictions with `recording`, `species_code`,
#'   `confidence` and `file_offset`.
#' @param sp_codes Character vector, the species labelled.
#' @param min_confidence Numeric scalar, lowest score kept.
#' @return `wins` with `confidence` (`NA` without a prediction).
#' @noRd
window_scores <- function(wins, det, sp_codes, min_confidence) {
  det_w <- det |>
    filter(confidence >= min_confidence, species_code %in% sp_codes) |>
    mutate(.key = round(file_offset, 3))
  wins <- mutate(wins, .key = round(window_start, 3))
  # predictions inside the span of the windows that start at none of them
  span <- wins |>
    group_by(recording) |>
    summarise(.from = min(window_start), .to = max(window_end),
              .groups = "drop")
  off_grid <- det_w |>
    inner_join(span, by = "recording") |>
    filter(file_offset >= .from - 1e-9, file_offset < .to - 1e-9) |>
    anti_join(wins, by = c("recording", ".key"))
  if (nrow(off_grid) > 0) {
    warning(nrow(off_grid), " prediction(s) start at no window of ",
            "`window`/`step` and are not used: check that they are the ",
            "settings of the classifier.", call. = FALSE)
  }
  # highest score per window (works on zero rows, unlike max())
  scores <- det_w |>
    arrange(desc(confidence)) |>
    distinct(recording, species_code, .key, .keep_all = TRUE) |>
    select(recording, species_code, .key, confidence)
  wins |>
    left_join(scores, by = c("recording", "species_code", ".key")) |>
    select(-.key)
}

#' Match annotation labels to the species codes of the predictions
#'
#' @param labels Character vector of labels.
#' @param codes Character vector of `species_code` values
#'   (`"<scientific name>_<short code>"`).
#' @return Character vector: the matching code, or the label itself when
#'   none matches (with a warning).
#' @noRd
match_species <- function(labels, codes) {
  key <- function(x) str_to_lower(str_trim(x))
  lookup <- c(setNames(codes, key(codes)),
              setNames(codes, key(str_extract(codes, "[^_]+$"))),
              setNames(codes, key(str_remove(codes, "_[^_]+$"))))
  lookup <- lookup[!duplicated(names(lookup))]
  out <- unname(lookup[key(labels)])
  miss <- !is.na(labels) & is.na(out)
  if (any(miss)) {
    warning("Species label(s) not found among the predictions, kept as ",
            "written: ", paste(utils::head(unique(labels[miss]), 5),
                               collapse = ", "), call. = FALSE)
    out[miss] <- labels[miss]
  }
  out
}

#' Length of each recording
#'
#' @param recs A data frame with `recording` and `begin_path` (may be NA).
#' @param recording_duration `NULL`, a numeric scalar or a data frame
#'   with `recording` and `duration`.
#' @return Numeric vector of lengths (s), `NA` when unknown.
#' @noRd
recording_lengths <- function(recs, recording_duration) {
  if (is.null(recording_duration)) {
    has <- !is.na(recs$begin_path)
    out <- rep(NA_real_, nrow(recs))
    if (any(has)) out[has] <- audio_duration(recs$begin_path[has])
    return(out)
  }
  if (is.data.frame(recording_duration)) {
    check_columns(recording_duration, c("recording", "duration"),
                  "recording_duration")
    d <- recording_duration |>
      mutate(recording = recording_stem(recording),
             duration = as.numeric(duration))
    return(d$duration[match(recs$recording, d$recording)])
  }
  check_number(recording_duration, "recording_duration", lower = 0,
               open = TRUE)
  rep(recording_duration, nrow(recs))
}

#' Inclusion probability of each window
#'
#' @param wins A data frame of windows with `recording` and `window_start`.
#' @param inclusion_prob `NULL`, a numeric scalar or a data frame.
#' @return Numeric vector.
#' @noRd
window_inclusion <- function(wins, inclusion_prob) {
  if (is.null(inclusion_prob)) {
    message("No `inclusion_prob`: every window gets the weight of 1.")
    return(rep(1, nrow(wins)))
  }
  if (!is.data.frame(inclusion_prob)) {
    check_number(inclusion_prob, "inclusion_prob", lower = 0, upper = 1)
    if (inclusion_prob <= 0) {
      stop("`inclusion_prob` must be greater than 0.", call. = FALSE)
    }
    return(rep(inclusion_prob, nrow(wins)))
  }
  ip <- inclusion_prob
  if (!"recording" %in% names(ip)) {
    check_columns(ip, c("source_audio", "inclusion_prob"), "inclusion_prob")
    ip$recording <- recording_stem(ip$source_audio)
  }
  check_columns(ip, c("recording", "inclusion_prob"), "inclusion_prob")
  ip$inclusion_prob <- as.numeric(ip$inclusion_prob)
  out <- if (all(c("clip_start", "clip_end") %in% names(ip))) {
    # occasions shorter than the recording (minutes): by the window start
    occ <- ip |>
      distinct(recording, clip_start = as.numeric(clip_start),
               clip_end = as.numeric(clip_end), inclusion_prob)
    w <- mutate(select(wins, recording, window_start), .row = row_number())
    hit <- inner_join(w, occ, by = "recording",
                      relationship = "many-to-many") |>
      filter(window_start >= clip_start - 1e-9,
             window_start < clip_end - 1e-9 |
               (is.na(clip_end) & clip_start == 0)) |>
      distinct(.row, .keep_all = TRUE)
    res <- rep(NA_real_, nrow(wins))
    res[hit$.row] <- hit$inclusion_prob
    res
  } else {
    occ <- distinct(ip, recording, inclusion_prob) |>
      distinct(recording, .keep_all = TRUE)
    occ$inclusion_prob[match(wins$recording, occ$recording)]
  }
  if (anyNA(out)) {
    warning(sum(is.na(out)), " window(s) without an `inclusion_prob`: ",
            "window_performance() and window_calibration() leave them out.",
            call. = FALSE)
  }
  out
}

#' Precision and recall per classifier window
#'
#' From windows labelled by [annotations_to_windows()], counts, for each
#' threshold, the windows the classifier gets right and wrong: a window is
#' detected at threshold `t` when its `confidence` is at least `t`. The
#' counts are weighted by `1 / inclusion_prob`, so windows of recordings
#' drawn with different probabilities count for what they stand for. The
#' intervals come from a bootstrap of whole recordings within each group,
#' since the windows of one recording (and overlapping windows) are not
#' independent.
#'
#' **Reading it.** Unlike [recall_ceiling()], which says whether the
#' species was detected somewhere in an occasion, `recall` here is the
#' share of the windows with the species that the classifier detects, so
#' it shows the calls missed inside detected occasions. `recall` at the
#' lowest threshold is the window ceiling: below `min_confidence` the
#' classifier gave no score. Random recordings hold few windows with the
#' species and fewer at high scores, so the precision at high thresholds
#' rests on few windows (`tp` + `fp`): the samples of `"score_bands"` and
#' `"random_detections"` describe the score scale near the threshold
#' better.
#'
#' **Choosing a threshold.** Besides the lowest threshold that reaches a
#' target precision ([suggest_thresholds()]), the table gives the highest
#' threshold that keeps a target recall, the threshold of the largest
#' `f_beta` (`beta > 1` weighs recall more, `beta < 1` precision), and how
#' much recall each step of precision costs; see the examples.
#'
#' @param windows A data frame from [annotations_to_windows()], with
#'   `label`, `confidence`, `inclusion_prob`, the `by` columns and the
#'   `cluster` column.
#' @param thresholds Numeric vector in \[0, 1\], the thresholds.
#' @param by Character vector of columns that define the groups, e.g.
#'   `"species_code"` or `c("site", "species_code")`.
#' @param uncertain Character scalar, what to do with `"uncertain"`
#'   windows: `"drop"` (the default), or count them as `"negative"` or
#'   `"positive"`.
#' @param beta Numeric scalar > 0, the weight of recall in `f_beta`.
#' @param n_boot Integer scalar >= 0, number of bootstrap replicates; 0
#'   skips the intervals.
#' @param cluster Character scalar, the column resampled whole in the
#'   bootstrap: `"recording"` (the default) or e.g. `"site"`.
#' @param conf Numeric scalar in (0, 1), probability of the intervals.
#' @param seed Integer scalar, seed of the bootstrap. The global random
#'   number generator is left as it was.
#'
#' @return A tibble (class `tbl_df`) with one row per group and threshold:
#'   the `by` columns, `threshold`, `n_windows`, `n_positive` (windows with
#'   the species, unweighted), the weighted counts `tp`, `fp`, `fn`, `tn`,
#'   `prevalence`, `precision`, `recall` and `f_beta`, and the bounds
#'   `precision_lower`, `precision_upper`, `recall_lower`, `recall_upper`,
#'   `f_beta_lower`, `f_beta_upper`. Ratios with a zero denominator are
#'   `NA`.
#' @seealso [annotations_to_windows()], [window_calibration()],
#'   [recall_ceiling()], [suggest_thresholds()].
#' @export
#' @examples
#' set.seed(1)
#' win <- data.frame(
#'   species_code = "Boana raniceps_boa-ran",
#'   recording = rep(paste0("r", 1:10), each = 20),
#'   label = sample(c("positive", "negative"), 200, TRUE, c(0.2, 0.8)),
#'   inclusion_prob = 0.1)
#' win$confidence <- ifelse(win$label == "positive",
#'                          stats::runif(200, 0, 1), stats::runif(200, 0, 0.6))
#' win$confidence[win$confidence < 0.1] <- NA
#' perf <- window_performance(win, thresholds = seq(0.1, 0.9, 0.1),
#'                            n_boot = 100)
#' perf[, c("threshold", "precision", "recall", "f_beta")]
#' # highest threshold that keeps a recall of at least 0.5
#' perf |>
#'   dplyr::filter(recall >= 0.5) |>
#'   dplyr::slice_max(threshold)
#' # threshold of the largest F1
#' dplyr::slice_max(perf, f_beta, with_ties = FALSE)
window_performance <- function(windows, thresholds = seq(0.1, 0.95, 0.05),
                               by = "species_code",
                               uncertain = c("drop", "negative", "positive"),
                               beta = 1, n_boot = 1000, cluster = "recording",
                               conf = 0.95, seed = 2026) {
  uncertain <- match.arg(uncertain)
  if (!is.numeric(thresholds) || length(thresholds) == 0 ||
      anyNA(thresholds) || any(thresholds < 0 | thresholds > 1)) {
    stop("`thresholds` must be scores between 0 and 1.", call. = FALSE)
  }
  thresholds <- sort(unique(thresholds))
  check_number(beta, "beta", lower = 0, open = TRUE)
  check_number(n_boot, "n_boot", lower = 0, integer = TRUE)
  check_string(cluster, "cluster")
  check_prob(conf, "conf", open = TRUE)
  check_number(seed, "seed", integer = TRUE)
  win <- window_input(windows, by, cluster, n_boot, uncertain)

  alpha <- (1 - conf) / 2
  groups <- split(win, win[by], drop = TRUE)
  rows <- withr::with_seed(seed, lapply(groups, function(d) {
    key <- as_tibble(d[1, by, drop = FALSE])
    est <- window_counts(d, thresholds, beta)
    est <- bind_cols(key[rep(1, nrow(est)), , drop = FALSE],
                     tibble(n_windows = nrow(d), n_positive = sum(d$present)),
                     est)
    est$precision_lower <- est$precision_upper <- NA_real_
    est$recall_lower <- est$recall_upper <- NA_real_
    est$f_beta_lower <- est$f_beta_upper <- NA_real_
    if (n_boot > 0) {
      blocks <- split(seq_len(nrow(d)), d[[cluster]])
      reps <- lapply(seq_len(n_boot), function(b) {
        i <- unlist(blocks[sample(length(blocks), replace = TRUE)],
                    use.names = FALSE)
        window_counts(d[i, ], thresholds, beta)
      })
      for (m in c("precision", "recall", "f_beta")) {
        r <- matrix(vapply(reps, `[[`, numeric(length(thresholds)), m),
                    nrow = length(thresholds))
        est[[paste0(m, "_lower")]] <- apply(r, 1, quantile_or_na, alpha)
        est[[paste0(m, "_upper")]] <- apply(r, 1, quantile_or_na, 1 - alpha)
      }
    }
    est
  }))
  out <- bind_rows(rows)
  select(out, all_of(by), threshold, n_windows, n_positive, tp, fp, fn, tn,
         prevalence, precision, precision_lower, precision_upper, recall,
         recall_lower, recall_upper, f_beta, f_beta_lower, f_beta_upper)
}

#' Check and prepare labelled windows
#'
#' @param windows A data frame of labelled windows.
#' @param by Character vector, grouping columns.
#' @param cluster Character scalar, bootstrap cluster column.
#' @param n_boot Integer scalar, number of replicates.
#' @param uncertain Character scalar, treatment of uncertain windows.
#' @return A tibble with `present` (logical) and `w` (weight).
#' @noRd
window_input <- function(windows, by, cluster, n_boot, uncertain) {
  win <- as_input_table(windows, c("label", "confidence", by),
                        "windows", numeric = c("confidence",
                                               "inclusion_prob"))
  if (n_boot > 0) check_columns(win, cluster, "windows", hint = "See `cluster`.")
  if (!all(win$label %in% c("positive", "negative", "uncertain"))) {
    stop("`label` must be \"positive\", \"negative\" or \"uncertain\".",
         call. = FALSE)
  }
  if (!"inclusion_prob" %in% names(win)) {
    message("No `inclusion_prob` column: every window gets the weight of 1.")
    win$inclusion_prob <- 1
  }
  no_p <- is.na(win$inclusion_prob)
  if (any(no_p)) {
    warning(sum(no_p), " window(s) without `inclusion_prob` left out.",
            call. = FALSE)
    win <- win[!no_p, ]
  }
  n_unc <- sum(win$label == "uncertain")
  if (uncertain == "drop") {
    if (n_unc > 0) message(n_unc, " uncertain window(s) left out.")
    win <- filter(win, label != "uncertain")
  } else {
    win$label[win$label == "uncertain"] <- uncertain
  }
  if (nrow(win) == 0) stop("No labelled window left.", call. = FALSE)
  if (anyNA(win[by])) {
    stop("The `by` columns of `windows` have missing values.", call. = FALSE)
  }
  win$present <- win$label == "positive"
  win$w <- 1 / win$inclusion_prob
  win
}

#' Weighted confusion counts per threshold
#'
#' @param d A data frame with `present`, `confidence` (NA = no score) and
#'   `w`.
#' @param thr Numeric vector of thresholds.
#' @param beta Numeric scalar, weight of recall in F-beta.
#' @return A tibble with one row per threshold.
#' @noRd
window_counts <- function(d, thr, beta) {
  ratio <- function(a, b) ifelse(b > 0, a / b, NA_real_)
  total <- sum(d$w)
  res <- lapply(thr, function(t) {
    det <- !is.na(d$confidence) & d$confidence >= t
    tp <- sum(d$w[d$present & det])
    fp <- sum(d$w[!d$present & det])
    fn <- sum(d$w[d$present & !det])
    tn <- sum(d$w[!d$present & !det])
    prec <- ratio(tp, tp + fp)
    rec <- ratio(tp, tp + fn)
    fb <- ratio((1 + beta^2) * prec * rec, beta^2 * prec + rec)
    tibble(threshold = t, tp = tp, fp = fp, fn = fn, tn = tn,
           prevalence = ratio(tp + fn, total), precision = prec,
           recall = rec, f_beta = fb)
  })
  bind_rows(res)
}

#' Check the calibration on labelled windows
#'
#' Compares the probability that a detection is true, predicted by a
#' calibration model ([fit_calibration()]), with the share of positive
#' windows among the windows with a prediction, in bins of score. The
#' windows come from recordings drawn regardless of the score, so this is a
#' check out of the sample the model was fitted on, which was selected by
#' score. The windows are not used to fit the model.
#'
#' Each window with a score of at least `min_confidence` is scored with
#' [score_detections()]; the observed share is weighted by
#' `1 / inclusion_prob` and its interval comes from a bootstrap of whole
#' recordings. A predicted probability outside the interval of the
#' observed share points to a calibration that does not carry over to the
#' random recordings (another site, season or prevalence). Bins with few
#' windows (`n_windows`) say little.
#'
#' @param windows A data frame from [annotations_to_windows()].
#' @param fit A `glm`, `glmerMod` or `brmsfit` returned by
#'   [fit_calibration()].
#' @param breaks Numeric vector, increasing, in \[0, 1\]: the limits of the
#'   score bins.
#' @param by Character vector of columns of `windows` that define the
#'   groups, e.g. `"species_code"`.
#' @param min_confidence Numeric scalar in \[0, 1\], passed to
#'   [score_detections()].
#' @inheritParams window_performance
#'
#' @return A tibble (class `tbl_df`) with one row per group and score bin:
#'   the `by` columns, `score_bin`, `n_windows`, `n_positive`,
#'   `predicted` (mean `p_tp`, weighted), `observed` (weighted share of
#'   positive windows), `observed_lower` and `observed_upper`.
#' @seealso [annotations_to_windows()], [window_performance()],
#'   [calibration_quality()].
#' @export
#' @examples
#' ex <- system.file("extdata", "example", package = "sheepdog")
#' val <- read_validations(list.files(file.path(ex, "validation"),
#'                                    full.names = TRUE))
#' fit <- fit_calibration(val, tp ~ logit_conf + species)
#' det <- read_selection_tables(file.path(ex, "birdnet"))
#' # windows of three recordings, labelled here at random for the example
#' set.seed(1)
#' win <- det |>
#'   dplyr::filter(begin_path %in% unique(begin_path)[1:3]) |>
#'   dplyr::transmute(site, species_code, begin_path, file_offset,
#'                    confidence, recording = basename(begin_path),
#'                    inclusion_prob = 0.2,
#'                    label = ifelse(stats::runif(dplyr::n()) < confidence,
#'                                   "positive", "negative"))
#' window_calibration(win, fit, breaks = c(0.1, 0.5, 1), n_boot = 50)
window_calibration <- function(windows, fit, breaks = seq(0.1, 1, 0.1),
                               by = "species_code", min_confidence = 0.1,
                               uncertain = c("drop", "negative", "positive"),
                               n_boot = 1000, cluster = "recording",
                               conf = 0.95, seed = 2026) {
  uncertain <- match.arg(uncertain)
  if (!is.numeric(breaks) || length(breaks) < 2 || anyNA(breaks) ||
      is.unsorted(breaks, strictly = TRUE) || any(breaks < 0 | breaks > 1)) {
    stop("`breaks` must be increasing scores between 0 and 1.",
         call. = FALSE)
  }
  check_prob(min_confidence, "min_confidence")
  check_number(n_boot, "n_boot", lower = 0, integer = TRUE)
  check_string(cluster, "cluster")
  check_prob(conf, "conf", open = TRUE)
  check_number(seed, "seed", integer = TRUE)
  check_columns(windows, c("site", "species_code", "begin_path",
                           "file_offset"), "windows")
  win <- window_input(windows, by, cluster, n_boot, uncertain) |>
    filter(!is.na(confidence), confidence >= min_confidence) |>
    mutate(site = as.character(site), .row = row_number())
  if (nrow(win) == 0) {
    stop("No window with a score of at least `min_confidence`.",
         call. = FALSE)
  }

  # P(TP) of each window from the model
  scored <- suppressMessages(score_detections(
    select(win, site, species_code, confidence, begin_path, file_offset,
           .row),
    fit, min_confidence = min_confidence))
  scored <- scored |>
    mutate(species_folder = as.character(species), site = as.character(site))
  win <- win |>
    mutate(species_folder = folder_name(species_code)) |>
    inner_join(distinct(scored, site, species_folder, begin_path,
                        file_offset, confidence, p_tp),
               by = c("site", "species_folder", "begin_path", "file_offset",
                      "confidence"),
               relationship = "many-to-one")
  if (nrow(win) == 0) {
    stop("No window of a species in the calibration model.", call. = FALSE)
  }
  win$score_bin <- cut(win$confidence, breaks, include.lowest = TRUE,
                       right = FALSE)

  alpha <- (1 - conf) / 2
  share <- function(d) {
    if (sum(d$w) > 0) sum(d$w[d$present]) / sum(d$w) else NA_real_
  }
  cells <- split(win, win[c(by, "score_bin")], drop = TRUE)
  rows <- withr::with_seed(seed, lapply(cells, function(d) {
    out <- as_tibble(d[1, c(by, "score_bin"), drop = FALSE]) |>
      mutate(n_windows = nrow(d), n_positive = sum(d$present),
             predicted = stats::weighted.mean(d$p_tp, d$w),
             observed = share(d), observed_lower = NA_real_,
             observed_upper = NA_real_)
    if (n_boot > 0) {
      blocks <- split(seq_len(nrow(d)), d[[cluster]])
      reps <- vapply(seq_len(n_boot), function(b) {
        i <- unlist(blocks[sample(length(blocks), replace = TRUE)],
                    use.names = FALSE)
        share(d[i, ])
      }, numeric(1))
      out$observed_lower <- quantile_or_na(reps, alpha)
      out$observed_upper <- quantile_or_na(reps, 1 - alpha)
    }
    out
  }))
  bind_rows(rows) |>
    arrange(across(all_of(c(by, "score_bin"))))
}

#' Labelled windows from reviewed window clips
#'
#' Turns the window clips of a `"random_recordings"` draw with
#' `window_review = TRUE` ([select_clips()]), once reviewed, into the table
#' of labelled windows of [annotations_to_windows()], so that
#' [window_performance()] and [window_calibration()] apply to them. The
#' verdict of each window clip is its label, and its score is the highest
#' `confidence` of the species among the predictions of the recording that
#' start at the window.
#'
#' Only occasions whose windows were all reviewed give labels: an occasion
#' with a window not yet reviewed (a verdict other than positive, negative
#' or uncertain) is left out whole, with a message, since its missing
#' windows would not be missing at random.
#'
#' @param validation A data frame of reviewed clips (e.g. from
#'   [read_validation_tables()]) with the window clips: `site`,
#'   `species_code`, `source_audio`, `clip_start`, `clip_end`,
#'   `occasion_id`, `verdict`, `review_unit` and `inclusion_prob`. Other
#'   clips are ignored.
#' @inheritParams annotations_to_windows
#'
#' @return A tibble (class `tbl_df`) with the columns of
#'   [annotations_to_windows()]; `overlap` is `NA`, since the reviewer gave
#'   no time stamps.
#' @seealso [select_clips()] (`window_review`), [window_performance()],
#'   [window_calibration()].
#' @export
#' @examples
#' sp <- "Boana raniceps_boa-ran"
#' val <- data.frame(
#'   site = "S1", species_code = sp,
#'   source_audio = "/r/S1_20240101_200000.wav",
#'   occasion_id = "S1_20240101_200000",
#'   clip_start = c(0, 3, 6), clip_end = c(3, 6, 9),
#'   verdict = c("negative", "positive", "negative"),
#'   review_unit = "window", inclusion_prob = 0.1)
#' det <- data.frame(
#'   site = "S1", species_code = sp,
#'   begin_path = "/r/S1_20240101_200000.wav",
#'   file_offset = 3, confidence = 0.8)
#' review_to_windows(val, det)
review_to_windows <- function(validation, detections, min_confidence = 0.1,
                              remap_from = NULL, remap_to = NULL) {
  val <- as_input_table(validation,
                        c("site", "species_code", "source_audio",
                          "clip_start", "clip_end", "occasion_id",
                          "verdict", "review_unit"),
                        "validation",
                        numeric = c("clip_start", "clip_end",
                                    "inclusion_prob"))
  det <- check_detections(detections,
                          c("site", "species_code", "confidence",
                            "begin_path", "file_offset"))
  check_prob(min_confidence, "min_confidence")
  val <- filter(val, review_unit %in% "window")
  if (nrow(val) == 0) {
    stop("No window clip in `validation`: draw them with ",
         "select_clips(sampling_mode = \"random_recordings\", ",
         "window_review = TRUE).", call. = FALSE)
  }
  labels <- c("positive", "negative", "uncertain")
  open_occ <- val |>
    filter(!verdict %in% labels) |>
    distinct(site, species_code, occasion_id)
  if (nrow(open_occ) > 0) {
    message(nrow(open_occ), " occasion x species with windows not yet ",
            "reviewed are left out.")
    val <- anti_join(val, open_occ,
                     by = c("site", "species_code", "occasion_id"))
  }
  if (nrow(val) == 0) stop("No fully reviewed occasion.", call. = FALSE)
  if (!"inclusion_prob" %in% names(val)) {
    message("No `inclusion_prob`: every window gets the weight of 1.")
    val$inclusion_prob <- 1
  }
  wins <- val |>
    transmute(site = as.character(site),
              recording = recording_stem(source_audio),
              begin_path = remap_path(source_audio),
              species_code, window_start = clip_start,
              window_end = clip_end, label = verdict, overlap = NA_real_,
              inclusion_prob)
  det <- det |>
    mutate(begin_path = remap_path(begin_path, remap_from, remap_to),
           recording = recording_stem(begin_path)) |>
    filter(recording %in% wins$recording)
  wins <- window_scores(wins, det, unique(wins$species_code), min_confidence)
  wins |>
    transmute(site, recording, begin_path, species_code, window_start,
              window_end, file_offset = window_start, label, overlap,
              confidence, inclusion_prob) |>
    arrange(site, recording, species_code, window_start)
}

#' One verdict per occasion from reviewed windows
#'
#' Window clips of `"random_recordings"` (`review_unit = "window"`) are
#' collapsed to one row per site x species x occasion: positive when any
#' window is positive, negative when every window is negative, uncertain
#' otherwise (a window uncertain or not yet reviewed, and none positive).
#' Other clips are returned unchanged.
#'
#' @param val A data frame of reviewed clips.
#' @return `val` with one row per reviewed occasion of the window clips.
#' @noRd
collapse_windows <- function(val) {
  if (!"review_unit" %in% names(val)) return(val)
  is_win <- val$review_unit %in% "window"
  if (!any(is_win)) return(val)
  win <- val[is_win, ]
  occ <- win |>
    mutate(.pos = verdict %in% "positive",
           .neg = verdict %in% "negative") |>
    group_by(site, species_code, occasion_id) |>
    mutate(verdict = case_when(any(.pos) ~ "positive",
                               all(.neg) ~ "negative",
                               .default = "uncertain")) |>
    slice_head(n = 1) |>
    ungroup() |>
    mutate(review_unit = "occasion") |>
    select(-.pos, -.neg)
  bind_rows(val[!is_win, ], occ)
}
