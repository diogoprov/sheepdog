# Audit of the inclusion of a validation set (#191): was each unit's chance
# of being checked the one the design declares?

#' Audit how a validation set was included
#'
#' Validation sets are often inherited: clips, minutes or recordings that
#' someone checked by ear for another purpose. They give unbiased precision
#' and recall only if each unit's chance of being checked is known and does
#' not depend on whether the species was present. A set can be drawn
#' independently of the scores and still fail this, for instance when units
#' were added afterwards to reach a minimum number of presences per site.
#' Weighting by `1 / inclusion_prob` does not fix units missing not at
#' random. `inclusion_audit()` compares, group by group, the units that were
#' checked with the units that could have been, so that such a selection
#' shows up before the set is used.
#'
#' @section Two checks:
#' * `unit = "prediction"`: the share of the predictions of each species
#'   and score band (`score_breaks`) that fall in a checked unit. For a
#'   design declared blind to the classifier, it should be about constant
#'   across bands. A rise in the high bands, with few negatives there
#'   (`share_positive` near 1), points to presence-directed selection.
#' * `unit = "recording"` or `"minute"`: the share of the recordings (or
#'   minutes) of each group of `by` (by default the hour) that were
#'   checked. It should follow the declared strata; peaks at the hours,
#'   sites or dates of highest vocal activity that the strata do not explain
#'   point to the same problem.
#'
#' A unit counts as checked when a row of `checked` covers it: same
#' recording (the file name without folder and extension) and, when
#' `checked` has them, the same site and species, with overlapping times.
#' A row without `clip_start` and `clip_end` covers the whole recording.
#'
#' @section Expected rate and flags:
#' Each group gets a Wilson interval of its inclusion rate (level `conf`)
#' and is compared with `expected_rate`:
#' * `expected = "constant"` (the default): the pooled rate of the species
#'   (of all units, when `checked` has no species), the rate a design
#'   blind to the scores, or with equal effort per stratum, implies;
#' * a number in (0, 1\]: a declared rate, the same for every group;
#' * a data frame with `expected_rate` and some of the grouping columns:
#'   one declared rate per group (for instance proportional to the effort
#'   of each site).
#'
#' `flag` is `"above"` when the interval lies above `expected_rate`,
#' `"below"` when it lies below, and `"ok"` otherwise. A flag is a reason
#' to look at how those units were chosen, not a test of the design: with
#' many groups, a few flags arise by chance. The rate ratio
#' (`rate_ratio`) gives its size.
#'
#' @section Separate, exclude or model:
#' The attribute `"units"` of the result is `checked` with a logical column
#' `inclusion_flag`: `TRUE` for the rows that cover a unit of a group
#' flagged `"above"`. [suggest_thresholds()], [threshold_bootstrap()] and
#' [threshold_by_group()] leave out the rows with `inclusion_flag` `TRUE`,
#' with a message, so
#' `suggest_thresholds(attr(audit, "units"))` drops the units of the
#' over-included groups. Set `inclusion_flag` to `FALSE` to keep them, for
#' instance after checking that their inclusion was planned.
#' [threshold_record()] reports the flagged groups (`inclusion`).
#'
#' @param checked A data frame (or tibble), or a character vector of paths
#'   to csv files, one row per checked unit: a `validation_by_clip.csv` of
#'   sheepdog or a plain table. It needs `source_audio`; `site`,
#'   `species_code`, `clip_start`, `clip_end` (seconds from the start of the
#'   recording) and `verdict` (`"positive"`, `"negative"`, other values
#'   count as no verdict) are used when present.
#' @param detections A data frame (or tibble) of predictions, as returned by
#'   [read_selection_tables()]. Needed for `unit = "prediction"`; with
#'   `"recording"` and `"minute"`, used to list the recordings when
#'   `recordings` is `NULL`.
#' @param recordings `NULL`, a data frame (or tibble), or a character scalar
#'   path to a csv file, with `site` and `source_audio`: every recording
#'   that could have been checked, as in [select_clips()]. Needed for
#'   `unit = "recording"` or `"minute"` unless `detections` is given (then
#'   only recordings with a prediction count, which is not the full list).
#' @param unit Character scalar: `"prediction"`, `"recording"` or
#'   `"minute"`, the unit of the denominator. See Two checks.
#' @param by `NULL` or a character vector of grouping columns: any of
#'   `site`, `recording_date`, `recording_hour` (read from the file names,
#'   `<...>_YYYYMMDD_HHMMSS`) or a column of `detections` (`"prediction"`)
#'   or `recordings`. `NULL` means no extra grouping for `"prediction"` and
#'   `"recording_hour"` for `"recording"` and `"minute"`.
#' @param score_breaks Numeric vector of length >= 2, strictly increasing,
#'   within 0 and 1: the score bands of `unit = "prediction"`, as in
#'   [select_clips()]. Predictions below the first limit are left out; the
#'   last band includes its upper limit.
#' @param recording_duration `NULL` or a positive numeric scalar, the length
#'   of every recording in seconds, for `unit = "minute"`. `NULL` reads it
#'   from the audio files.
#' @param expected `"constant"`, a numeric scalar in (0, 1\], or a data
#'   frame with `expected_rate`; see Expected rate and flags.
#' @param conf Numeric scalar in (0, 1), level of the Wilson intervals.
#' @param remap_from,remap_to `NULL` or character scalars, a path prefix of
#'   `source_audio` and its replacement, as in [select_clips()].
#'
#' @return A tibble (class `tbl_df`), one row per group: `species_code`
#'   (when known), `score_band` (`"prediction"`), the `by` columns,
#'   `n_available`, `n_checked`, `inclusion_rate`, `rate_lower`,
#'   `rate_upper`, `n_verdict` (checked units with a positive or negative
#'   verdict), `share_positive`, `expected_rate`, `rate_ratio` and `flag`.
#'   Attributes `"unit"` and `"units"` (see Separate, exclude or model).
#' @seealso [plot_inclusion_audit()], [threshold_record()],
#'   `vignette("validation-effort")`.
#' @examples
#' ex <- system.file("extdata", "example", package = "sheepdog")
#' det <- read_selection_tables(file.path(ex, "birdnet"))
#' # the reviewed clips of the example stand in for an inherited set
#' val <- read_validation_tables(file.path(ex, "validation",
#'                                         "validation_by_clip_ARA.csv"))
#' audit <- inclusion_audit(val, det[det$site == "ARA", ])
#' audit[, c("species_code", "score_band", "n_available", "n_checked",
#'           "inclusion_rate", "share_positive", "flag")]
#' # these clips are a "top" draw: the high bands are over-included
#' table(attr(audit, "units")$inclusion_flag)
#' @export
inclusion_audit <- function(checked, detections = NULL, recordings = NULL,
                            unit = c("prediction", "recording", "minute"),
                            by = NULL, score_breaks = c(0.1, 0.4, 0.7, 1),
                            recording_duration = NULL, expected = "constant",
                            conf = 0.95, remap_from = NULL, remap_to = NULL) {
  unit <- match.arg(unit)
  check_prob(conf, "conf", open = TRUE)
  if (!is.numeric(score_breaks) || length(score_breaks) < 2 ||
      anyNA(score_breaks) || is.unsorted(score_breaks, strictly = TRUE) ||
      score_breaks[1] < 0 || score_breaks[length(score_breaks)] > 1) {
    stop("`score_breaks` must be a strictly increasing numeric vector ",
         "within 0 and 1, of length 2 or more.", call. = FALSE)
  }
  if (!is.null(by) && !is.character(by)) {
    stop("`by` must be NULL or a character vector.", call. = FALSE)
  }
  if (is.null(by) && unit != "prediction") by <- "recording_hour"

  # 1. the checked units, as intervals of a recording
  if (is.character(checked)) {
    checked <- map(checked, \(f) read_csv(f, show_col_types = FALSE,
                                          col_types = readr::cols(
                                            .default = "c"))) |>
      bind_rows() |>
      readr::type_convert(col_types = readr::cols())
  }
  if (!is.data.frame(checked) || nrow(checked) == 0) {
    stop("`checked` must be a data frame (or csv paths) with at least one ",
         "row.", call. = FALSE)
  }
  check_columns(checked, "source_audio", "checked")
  has_sp <- "species_code" %in% names(checked)
  has_site <- "site" %in% names(checked)
  chk <- tibble(
    .row = seq_len(nrow(checked)),
    .rec = recording_name(remap_path(checked$source_audio, remap_from,
                                     remap_to)),
    .site = if (has_site) as.character(checked$site) else NA_character_,
    .sp = if (has_sp) as.character(checked$species_code) else NA_character_,
    .start = if ("clip_start" %in% names(checked)) {
      coalesce(as.numeric(checked$clip_start), 0)
    } else 0,
    .end = if ("clip_end" %in% names(checked)) {
      coalesce(as.numeric(checked$clip_end), Inf)
    } else Inf,
    .verdict = if ("verdict" %in% names(checked)) {
      as.character(checked$verdict)
    } else NA_character_)

  # 2. the units that could have been checked
  units <- if (unit == "prediction") {
    audit_predictions(detections, score_breaks, remap_from, remap_to)
  } else {
    audit_recordings(recordings, detections, unit, recording_duration,
                     remap_from, remap_to)
  }
  check_columns(units, by, "the units",
                hint = "See `by` for the columns that can group the units.")
  # with species in `checked`, each recording or minute is a unit once per
  # species; predictions already belong to a species
  if (unit != "prediction" && has_sp) {
    units <- tidyr::crossing(units, species_code = sort(unique(chk$.sp)))
  }
  units$.unit <- seq_len(nrow(units))

  # 3. which units a checked row covers
  keys <- ".rec"
  if (has_site) keys <- c(keys, "site")
  if (has_sp) keys <- c(keys, "species_code")
  hits <- units |>
    select(.unit, all_of(keys), .a, .b) |>
    inner_join(rename(chk, site = .site, species_code = .sp),
               by = keys, relationship = "many-to-many",
               na_matches = "never") |>
    filter(.a < .end, .start < .b)
  covered <- hits |>
    summarise(.checked = TRUE,
              .positive = any(.verdict %in% "positive"),
              .has_verdict = any(.verdict %in% c("positive", "negative")),
              .by = .unit)
  units <- units |>
    left_join(covered, by = ".unit") |>
    mutate(.checked = coalesce(.checked, FALSE),
           .positive = coalesce(.positive, FALSE),
           .has_verdict = coalesce(.has_verdict, FALSE))

  # 4. inclusion rate by group, with Wilson intervals
  groups <- c(if ("species_code" %in% names(units)) "species_code",
              if (unit == "prediction") "score_band", by)
  z <- stats::qnorm(1 - (1 - conf) / 2)
  out <- units |>
    summarise(n_available = n(),
              n_checked = sum(.checked),
              n_verdict = sum(.has_verdict),
              n_positive = sum(.positive & .has_verdict),
              .by = all_of(groups)) |>
    arrange(across(all_of(groups))) |>
    mutate(inclusion_rate = n_checked / n_available,
           .centre = (inclusion_rate + z^2 / (2 * n_available)) /
             (1 + z^2 / n_available),
           .half = z / (1 + z^2 / n_available) *
             sqrt(inclusion_rate * (1 - inclusion_rate) / n_available +
                    z^2 / (4 * n_available^2)),
           rate_lower = pmax(0, .centre - .half),
           rate_upper = pmin(1, .centre + .half),
           share_positive = if_else(n_verdict > 0, n_positive / n_verdict,
                                    NA_real_)) |>
    select(-.centre, -.half, -n_positive)

  # 5. expected rate and flags
  out$expected_rate <- audit_expected(out, expected, groups)
  out <- out |>
    mutate(rate_ratio = inclusion_rate / expected_rate,
           flag = case_when(is.na(expected_rate) ~ NA_character_,
                            rate_lower > expected_rate ~ "above",
                            rate_upper < expected_rate ~ "below",
                            .default = "ok")) |>
    relocate(n_verdict, share_positive, .after = rate_upper)

  # 6. the checked rows that cover a unit of an over-included group
  above <- out |>
    filter(flag %in% "above") |>
    select(all_of(groups))
  # with no grouping column there is one group: all units or none
  flagged_units <- if (length(groups) == 0) {
    if (nrow(above) > 0) units$.unit else integer()
  } else {
    units |>
      semi_join(above, by = groups) |>
      pull(.unit)
  }
  flagged_rows <- unique(hits$.row[hits$.unit %in% flagged_units])
  marked <- checked
  marked$inclusion_flag <- seq_len(nrow(checked)) %in% flagged_rows

  n_uncovered <- nrow(checked) - n_distinct(hits$.row)
  if (n_uncovered > 0) {
    warning(n_uncovered, " row(s) of `checked` cover no unit: check the ",
            "recording names, `remap_from`/`remap_to`",
            if (unit == "prediction") " and `score_breaks`", ".",
            call. = FALSE)
  }
  message(sum(out$n_checked), " of ", sum(out$n_available), " ", unit,
          "(s) checked in ", nrow(out), " group(s); ",
          sum(out$flag %in% "above"), " group(s) above and ",
          sum(out$flag %in% "below"), " below the expected rate.")
  structure(out, unit = unit, units = marked)
}

#' Predictions as units of the inclusion audit
#'
#' @param detections Predictions of [read_selection_tables()].
#' @param score_breaks Limits of the score bands.
#' @param remap_from,remap_to Path prefix and its replacement.
#' @return A tibble with `site`, `species_code`, `confidence`,
#'   `score_band`, `recording_date`, `recording_hour`, `.rec`, `.a`, `.b`
#'   and the other columns of `detections`.
#' @noRd
audit_predictions <- function(detections, score_breaks, remap_from,
                              remap_to) {
  if (is.null(detections)) {
    stop("`unit = \"prediction\"` needs `detections`.", call. = FALSE)
  }
  check_columns(detections, c("site", "species_code", "confidence",
                              "begin_path", "file_offset", "begin_time",
                              "end_time"), "detections")
  kept <- detections |>
    filter(confidence >= score_breaks[1],
           confidence <= score_breaks[length(score_breaks)])
  if (nrow(kept) == 0) {
    stop("No prediction within `score_breaks`.", call. = FALSE)
  }
  band <- findInterval(kept$confidence, score_breaks,
                       rightmost.closed = TRUE)
  labels <- paste0("[", score_breaks[-length(score_breaks)], ",",
                   score_breaks[-1], ")")
  labels[length(labels)] <- sub("\\)$", "]", labels[length(labels)])
  rec <- recording_name(remap_path(kept$begin_path, remap_from, remap_to))
  when <- parse_date_hour(rec)
  kept |>
    mutate(site = as.character(site),
           score_band = factor(labels[band], levels = labels),
           recording_date = when$recording_date,
           recording_hour = when$recording_hour,
           .rec = rec,
           .a = file_offset,
           .b = file_offset + (end_time - begin_time))
}

#' Recordings or minutes as units of the inclusion audit
#'
#' @param recordings `NULL`, a data frame or a csv path with `site` and
#'   `source_audio`.
#' @param detections `NULL` or predictions, to list the recordings when
#'   `recordings` is `NULL`.
#' @param unit `"recording"` or `"minute"`.
#' @param recording_duration `NULL` or the length of every recording (s).
#' @param remap_from,remap_to Path prefix and its replacement.
#' @return A tibble with `site`, `source_audio`, `recording_date`,
#'   `recording_hour`, the other columns of `recordings`, `.rec`, `.a` and
#'   `.b`, one row per recording or minute.
#' @noRd
audit_recordings <- function(recordings, detections, unit,
                             recording_duration, remap_from, remap_to) {
  if (is.null(recordings)) {
    if (is.null(detections)) {
      stop("`unit = \"", unit, "\"` needs `recordings` (or `detections`).",
           call. = FALSE)
    }
    message("No `recordings`: the recordings with a prediction stand in ",
            "for every recording, which over-states the inclusion rate.")
    recordings <- detections |>
      distinct(site, source_audio = begin_path)
  }
  if (is.character(recordings)) {
    recordings <- read_csv(recordings, show_col_types = FALSE)
  }
  recordings <- from_legacy(recordings)
  check_columns(recordings, c("site", "source_audio"), "recordings")
  recs <- recordings |>
    mutate(site = as.character(site),
           source_audio = remap_path(source_audio, remap_from, remap_to),
           .rec = recording_name(source_audio)) |>
    distinct(site, .rec, .keep_all = TRUE)
  when <- parse_date_hour(recs$.rec)
  recs$recording_date <- when$recording_date
  recs$recording_hour <- when$recording_hour
  if (unit == "recording") {
    recs$.a <- 0
    recs$.b <- Inf
    return(recs)
  }
  if (!is.null(recording_duration)) {
    check_number(recording_duration, "recording_duration", lower = 0)
    dur <- rep(recording_duration, nrow(recs))
  } else {
    dur <- audio_duration(recs$source_audio)
  }
  if (anyNA(dur)) {
    warning(sum(is.na(dur)), " recording(s) without a readable length ",
            "are left out; give `recording_duration`.", call. = FALSE)
  }
  recs$.dur <- dur
  recs |>
    filter(!is.na(.dur), .dur > 0) |>
    mutate(.a = map(.dur, \(d) seq(0, max(0, ceiling(d / 60) - 1)) * 60)) |>
    unnest(.a) |>
    mutate(.b = pmin(.a + 60, .dur)) |>
    select(-.dur)
}

#' Expected inclusion rate of each group
#'
#' @param out The audit table, with `n_checked`, `n_available` and the
#'   grouping columns.
#' @param expected `"constant"`, a number in (0, 1\] or a data frame with
#'   `expected_rate`.
#' @param groups Character vector, the grouping columns.
#' @return Numeric vector, one value per row of `out`.
#' @noRd
audit_expected <- function(out, expected, groups) {
  if (is.data.frame(expected)) {
    keys <- intersect(setdiff(names(expected), "expected_rate"), groups)
    if (!"expected_rate" %in% names(expected) || length(keys) == 0) {
      stop("`expected` as a data frame needs `expected_rate` and some of ",
           "the grouping columns (", paste(groups, collapse = ", "), ").",
           call. = FALSE)
    }
    exp <- expected |>
      select(all_of(c(keys, "expected_rate"))) |>
      mutate(across(all_of(keys), as.character))
    joined <- out |>
      mutate(across(all_of(keys), as.character)) |>
      left_join(exp, by = keys, relationship = "many-to-one")
    if (anyNA(joined$expected_rate)) {
      warning(sum(is.na(joined$expected_rate)), " group(s) have no ",
              "`expected_rate` and are not flagged.", call. = FALSE)
    }
    return(joined$expected_rate)
  }
  if (is.numeric(expected)) {
    check_prob(expected, "expected")
    if (expected <= 0) {
      stop("`expected` must be greater than 0.", call. = FALSE)
    }
    return(rep(expected, nrow(out)))
  }
  if (!identical(expected, "constant")) {
    stop("`expected` must be \"constant\", a number in (0, 1] or a data ",
         "frame with `expected_rate`.", call. = FALSE)
  }
  pool_by <- intersect("species_code", groups)
  out |>
    mutate(.e = sum(n_checked) / sum(n_available), .by = all_of(pool_by)) |>
    pull(.e)
}

#' Plot the inclusion rate of each group
#'
#' Shows the inclusion rate of [inclusion_audit()] with its interval, by
#' score band (or by the first `by` column) and species, against the
#' expected rate (dashed). Groups flagged `"above"` or `"below"` are drawn
#' in colour.
#'
#' @param audit A tibble returned by [inclusion_audit()].
#' @return A `ggplot` object.
#' @seealso [inclusion_audit()].
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   ex <- system.file("extdata", "example", package = "sheepdog")
#'   det <- read_selection_tables(file.path(ex, "birdnet"))
#'   val <- read_validation_tables(file.path(ex, "validation",
#'                                           "validation_by_clip_ARA.csv"))
#'   plot_inclusion_audit(inclusion_audit(val, det[det$site == "ARA", ]))
#' }
#' @export
plot_inclusion_audit <- function(audit) {
  require_suggested("ggplot2", "to plot the inclusion audit")
  check_columns(audit, c("inclusion_rate", "rate_lower", "rate_upper",
                         "expected_rate", "flag"), "audit",
                hint = "Give the output of inclusion_audit().")
  x_col <- if ("score_band" %in% names(audit)) {
    "score_band"
  } else {
    setdiff(names(audit), c("species_code", "n_available", "n_checked",
                            "inclusion_rate", "rate_lower", "rate_upper",
                            "n_verdict", "share_positive", "expected_rate",
                            "rate_ratio", "flag"))[1]
  }
  if (is.na(x_col)) {
    audit$.group <- "all"
    x_col <- ".group"
  }
  audit$.x <- factor(audit[[x_col]], levels = unique(audit[[x_col]]))
  audit$.flag <- factor(coalesce(audit$flag, "ok"),
                        levels = c("ok", "above", "below"))
  p <- ggplot2::ggplot(audit, ggplot2::aes(.x, inclusion_rate,
                                           colour = .flag)) +
    ggplot2::geom_line(ggplot2::aes(y = expected_rate, group = 1),
                       linetype = "dashed", colour = "grey50") +
    ggplot2::geom_pointrange(ggplot2::aes(ymin = rate_lower,
                                          ymax = rate_upper)) +
    ggplot2::scale_colour_manual(values = c(ok = "grey30",
                                            above = "#c0392b",
                                            below = "#2a7fbf"),
                                 drop = FALSE, name = "flag") +
    ggplot2::scale_y_continuous(limits = c(0, NA)) +
    ggplot2::labs(x = if (x_col == ".group") NULL else x_col,
                  y = "Inclusion rate",
                  title = "Share of the available units that were checked",
                  subtitle = "Dashed line: expected rate") +
    ggplot2::theme_minimal(base_size = 11)
  if ("species_code" %in% names(audit)) {
    p <- p + ggplot2::facet_wrap(~ species_code)
  }
  p
}

#' Leave out the clips flagged by inclusion_audit()
#'
#' @param validation A table of clips, possibly with `inclusion_flag`.
#' @return `validation` without the rows whose `inclusion_flag` is `TRUE`.
#' @noRd
drop_flagged_inclusion <- function(validation) {
  if (!"inclusion_flag" %in% names(validation)) return(validation)
  flagged <- validation$inclusion_flag %in% TRUE
  if (any(flagged)) {
    message(sum(flagged), " clip(s) flagged by inclusion_audit() ",
            "(`inclusion_flag`) are left out; set `inclusion_flag` to FALSE ",
            "to keep them.")
  }
  validation[!flagged, , drop = FALSE]
}
