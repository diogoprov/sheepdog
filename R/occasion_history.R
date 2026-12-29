#' Detection history in occasions of one or more days
#'
#' Joins the nights of [threshold_history()] or [detection_history()] into
#' occasions of `block` days, and adds the days that were recorded but have
#' no prediction, which are non-detections. Those histories only have the
#' nights with at least one prediction, so the other recorded days have to
#' come from the list of recordings.
#'
#' An occasion has a detection (1) when any of its days has one, by the rule
#' used to make `history` (its column `detection`). Longer occasions raise
#' the probability of detection per occasion and keep a run of days of the
#' same calling bout from counting as independent replicates, at the cost of
#' fewer replicates.
#'
#' @section Missing values and zeros:
#' * A day that was recorded and has no row in `history` for the species is
#'   a non-detection (0).
#' * A site x species cell with `NA` in `history` has no threshold (see
#'   [threshold_history()]). Its days with predictions are unknown, and
#'   filling only its other days with 0 would give a history that can hold
#'   0 but never 1, as if the species had not been detected. All the
#'   occasions of such a cell are therefore `NA`, except those with a
#'   detection, if there are any.
#' * A site x species cell without any row in `history` had no prediction, so
#'   it has 0 in every recorded occasion, whatever its threshold.
#' * An occasion with fewer than `min_days` recorded days is `NA`, also when
#'   it has a detection: dropping only the short occasions without one would
#'   select them by their result.
#' * An occasion without any recorded day has no row, and is `NA` in
#'   [history_matrix()].
#'
#' The history still has the false positives that passed the threshold. For
#' occupancy models that estimate them, see [export_occupancy_data()].
#'
#' @param history A data frame (or tibble), the output of
#'   [threshold_history()] or [detection_history()], with one row per site x
#'   species x night. Species without any row are not in the result.
#' @param recordings A data frame (or tibble) with `site` and
#'   `source_audio`, one row per recording made, such as the output of
#'   [list_recordings()]. It must include the recordings without
#'   predictions, and those of every night of `history`. The file names carry
#'   the date and time as `YYYYMMDD_HHMMSS`.
#' @param block Integer scalar >= 1, days in each occasion; 1 keeps the
#'   nightly occasion.
#' @param start Character scalar, one of `"site"` (default) or `"date"`.
#'   `"site"`: the blocks start on the first recorded day of each site.
#'   `"date"`: they start on the first recorded day of all sites, so that an
#'   occasion has the same dates everywhere, for covariates that change with
#'   the date.
#' @param min_days Integer scalar between 1 and `block`. Occasions with fewer
#'   recorded days get `NA` in `detection`, not 0.
#' @param dawn_hour Numeric scalar, an hour of the day: the value used to
#'   make `history`. 12 keeps a night together; 0 gives calendar days.
#'
#' @return A tibble (class `tbl_df`) with one row per site x species x
#'   occasion with recordings: `site`, `species`, `occasion` (integer, from
#'   1), `first_day` and `last_day` (dates, the limits of the block, which may
#'   go beyond the recorded days), `days_recorded` and `n_recordings` (the
#'   effort), `n_detections`, `n_reliable` (`NA` in cells without a threshold)
#'   and `detection` (1, 0 or `NA`).
#' @seealso [threshold_history()], [detection_history()],
#'   [list_recordings()], [history_matrix()]
#' @export
#' @examples
#' # One site recorded on 18 days; the species was detected on days 3 and 7
#' # and had one prediction below the threshold on day 12
#' days <- format(as.Date("2024-01-01") + 0:17, "%Y%m%d")
#' recordings <- data.frame(site = "A",
#'                          source_audio = paste0("A_", days, "_200000.wav"))
#' detections <- data.frame(
#'   site = "A", species_code = "Boana raniceps_boa-ran",
#'   confidence = c(0.9, 0.8, 0.3),
#'   begin_path = recordings$source_audio[c(3, 7, 12)])
#' thresholds <- data.frame(site = "A", species_folder = "boa_ran",
#'                          threshold = 0.7)
#' history <- threshold_history(detections, thresholds)
#' occasions <- occasion_history(history, recordings, block = 9)
#' occasions
#' history_matrix(occasions, "boa_ran")
occasion_history <- function(history, recordings, block = 1,
                             start = c("site", "date"), min_days = 1,
                             dawn_hour = 12) {
  start <- match.arg(start)
  check_number(block, "block", lower = 1, integer = TRUE)
  check_number(min_days, "min_days", lower = 1, upper = block, integer = TRUE)
  check_number(dawn_hour, "dawn_hour", lower = 0, upper = 24)
  block <- as.integer(round(block))
  history <- as_input_table(
    history, c("site", "species", "night", "n_detections", "n_reliable",
               "detection"), "history",
    numeric = c("n_detections", "n_reliable", "detection"))
  recordings <- as_input_table(recordings, c("site", "source_audio"),
                               "recordings")
  if (nrow(history) == 0) stop("`history` has no rows.", call. = FALSE)
  if (nrow(recordings) == 0) stop("`recordings` has no rows.", call. = FALSE)

  daily <- history |>
    transmute(site = as.character(site), species = as.character(species),
              day = as.Date(as.character(night), "%Y%m%d"),
              n_detections, n_reliable, detection)
  if (anyNA(daily[c("site", "species", "day")])) {
    stop("`history` has missing sites or species, or nights that are not ",
         "dates as YYYYMMDD.", call. = FALSE)
  }
  if (anyDuplicated(daily[c("site", "species", "day")])) {
    stop("`history` must have one row per site x species x night.",
         call. = FALSE)
  }

  # effort: the days recorded at each site, with or without predictions
  recordings <- distinct(recordings, site = as.character(site),
                         source_audio = as.character(source_audio))
  date_hour <- parse_date_hour(basename(
    str_replace_all(recordings$source_audio, fixed("\\"), "/")))
  recordings$day <- as.Date(night_of(date_hour$recording_date,
                                     date_hour$recording_hour, dawn_hour),
                            "%Y%m%d")
  undated <- is.na(recordings$day)
  if (any(undated)) {
    stop(sum(undated), " recording(s) without a date and time as ",
         "YYYYMMDD_HHMMSS in the file name (e.g. ",
         basename(recordings$source_audio[undated][1]), "); their day ",
         "cannot be read.", call. = FALSE)
  }
  if (anyNA(recordings$site)) {
    stop("`recordings` has missing sites.", call. = FALSE)
  }
  effort <- count(recordings, site, day, name = "n_recordings")

  # a night of the history without recordings would be lost in the join
  unlisted <- anti_join(daily, effort, by = c("site", "day")) |>
    distinct(site, day)
  if (nrow(unlisted) > 0) {
    stop(nrow(unlisted), " site x night(s) of `history` have no recording in ",
         "`recordings` (e.g. ", unlisted$site[1], ", ",
         format(unlisted$day[1], "%Y%m%d"), "). List every recording, and use ",
         "the `dawn_hour` that made `history`.", call. = FALSE)
  }

  origin <- min(effort$day)
  if (start == "site") {
    effort <- mutate(effort, .start = min(day), .by = site)
  } else {
    effort <- mutate(effort, .start = origin)
  }
  effort <- effort |>
    mutate(occasion = as.integer(day - .start) %/% block + 1L,
           first_day = .start + (occasion - 1L) * block,
           last_day = first_day + block - 1L)

  occasions <- effort |>
    cross_join(distinct(daily, species)) |>
    left_join(mutate(daily, .reported = TRUE),
              by = c("site", "species", "day")) |>
    # NA in any night of the cell: no threshold, so the cell is unknown
    mutate(.unknown = any(.reported & is.na(detection), na.rm = TRUE),
           .by = c(site, species)) |>
    mutate(
      n_detections = if_else(is.na(.reported), 0, n_detections),
      n_reliable = case_when(!is.na(.reported) ~ n_reliable,
                             .unknown ~ NA_real_,
                             .default = 0),
      detection = case_when(!is.na(.reported) ~ detection,
                            .unknown ~ NA_real_,
                            .default = 0)) |>
    summarise(days_recorded = n(),
              n_recordings = sum(n_recordings),
              n_detections = as.integer(sum(n_detections)),
              n_reliable = as.integer(sum(n_reliable)),
              # any() gives NA when there is no 1 and some day is unknown
              detection = as.integer(any(detection == 1)),
              .by = c(site, species, occasion, first_day, last_day)) |>
    mutate(detection = if_else(days_recorded < min_days, NA_integer_,
                               detection)) |>
    arrange(site, species, occasion)

  no_thr <- filter(daily, is.na(detection)) |>
    distinct(site, species)
  if (nrow(no_thr) > 0) {
    message(nrow(no_thr), " site x species cell(s) without a threshold: ",
            "their occasions without a detection are NA, not 0.")
  }
  n_short <- effort |>
    summarise(days_recorded = n(), .by = c(site, occasion)) |>
    filter(days_recorded < min_days) |>
    nrow()
  if (n_short > 0) {
    message(n_short, " site x occasion(s) with fewer than ", min_days,
            " recorded day(s): `detection` is NA for every species.")
  }
  occasions
}

#' Site x occasion matrix of one species
#'
#' The detection history of a species in the wide format that occupancy
#' models read, with one row per site and one column per occasion.
#'
#' Every site of `x` has a row, also those where the species was never
#' detected. With `start = "site"` in [occasion_history()], a column holds
#' different dates at different sites.
#'
#' @param x A data frame (or tibble), the output of [occasion_history()].
#' @param species Character scalar, the species code, as in the column
#'   `species` of `x`.
#'
#' @return An integer matrix with 1 (detection), 0 (non-detection) and `NA`
#'   (no recorded day, too few recorded days, or no threshold). The row names
#'   are the sites and the column names are `occasion_1`, `occasion_2`, and so
#'   on.
#' @seealso [occasion_history()]
#' @export
#' @examples
#' occasions <- data.frame(site = c("A", "A", "B"), species = "boa_ran",
#'                         occasion = c(1, 2, 1), detection = c(1, 0, 0))
#' history_matrix(occasions, "boa_ran")
history_matrix <- function(x, species) {
  check_string(species, "species")
  x <- as_input_table(x, c("site", "species", "occasion", "detection"), "x",
                      numeric = c("occasion", "detection"))
  if (!species %in% x$species) {
    stop("Species ", species, " is not in `x`.", call. = FALSE)
  }
  x <- x[x$species == species, ]
  if (anyDuplicated(x[c("site", "occasion")])) {
    stop("`x` must have one row per site x species x occasion.",
         call. = FALSE)
  }
  sites <- sort(unique(as.character(x$site)))
  n_occ <- max(x$occasion)
  m <- matrix(NA_integer_, nrow = length(sites), ncol = n_occ,
              dimnames = list(sites, paste0("occasion_", seq_len(n_occ))))
  m[cbind(match(as.character(x$site), sites), x$occasion)] <-
    as.integer(x$detection)
  m
}
