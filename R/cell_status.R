#' Status of each site x species cell for the community matrices
#'
#' Classifies each site x species cell of the calibration by whether its
#' detections can enter a community matrix, separating the absence of a
#' species from a calibration that does not work:
#'
#' * `"reliable"`: the calibrated curve reaches `p_min` within the range of
#'   reviewed scores of the cell, and the cell has at least `min_n`
#'   reviewed clips. With `detections`, a cell whose detections were all
#'   reviewed (a census) is also reliable with fewer than `min_n` clips,
#'   if a true positive scores at or above the threshold;
#' * `"probably_absent"`: clips were reviewed but none was a true positive.
#'   The species can enter the matrix with zeros at that site;
#' * `"not_detected"` (only with `detections`): the classifier made no
#'   detection of the species at the site, at or above `min_confidence`,
#'   so there was nothing to review. This means "no detection by the
#'   classifier", not a confirmed absence: the zero of such a cell carries
#'   the recall of the classifier, which [cell_status()] does not assess;
#' * `"unreliable"`: true positives were reviewed, but the curve never
#'   reaches `p_min` within the reviewed scores, or the cell has fewer than
#'   `min_n` reviewed clips (and was not reviewed in full), or no clip of
#'   its detections was reviewed. A zero in such a cell could be a false
#'   negative.
#'
#' Without `detections`, the function sees only the reviewed clips: a cell
#' with no detection and a cell whose detections were not sampled are both
#' `"unreliable"` (`"no reviewed clip"`), and a census with fewer than
#' `min_n` clips stays `"unreliable"` although more review is impossible.
#' Pass the predictions the clips were drawn from to tell these apart, as
#' in [review_support()], which calls such censuses `"exhausted"`.
#'
#' [suggest_core_species()] keeps the species without unreliable cells.
#' The final choice of core species remains with the analyst.
#'
#' @param fit A model returned by [fit_calibration()] (`glm`, `glmerMod` or
#'   `brmsfit`).
#' @param validations A data frame (or tibble) returned by
#'   [read_validations()], with columns `site`, `species`, `confidence` and
#'   `tp`: the clips the model was fitted to, one row per clip.
#' @param p_min Numeric scalar in (0, 1). Calibrated probability that makes
#'   a detection reliable, as in [detection_history()].
#' @param min_n Non-negative numeric scalar. Minimum number of reviewed clips
#'   in a cell.
#' @param by `NULL` or a character vector of column names of `validations`
#'   that split each cell, e.g.
#'   the bin of an environmental gradient or of an acoustic index from
#'   [covariate_bins()] (kept by `read_validations(keep = )` or joined
#'   afterwards). Each site x species x `by` cell gets its own status; the
#'   threshold uses the `by` columns only if the calibration model does.
#' @param detections `NULL` or a data frame (or tibble) of predictions, as
#'   returned by [read_selection_tables()] or [read_classifier_output()],
#'   with columns `site`, `species_code` and `confidence` (and the `by`
#'   columns, if any). One row per prediction: the predictions the clips
#'   were drawn from, with the same site names as `validations`.
#' @param min_confidence Numeric scalar in \[0, 1\]. With `detections`,
#'   only predictions at or above this score count, e.g. the minimum score
#'   used when the clips were extracted.
#'
#' @return A tibble (class `tbl_df`) with one row per site x species (x
#'   `by`): `site`,
#'   `species`, the `by` columns, `n_detected` (only with `detections`:
#'   predictions at or above `min_confidence`),
#'   `n_reviewed`, `n_tp`, `max_confidence` (highest reviewed score),
#'   `threshold` (lowest grid score at which the calibrated probability
#'   reaches `p_min`; `NA` if never), `status` and `reason`. The grid
#'   contains both observed endpoints and steps of 0.01 within the
#'   reviewed range.
#' @examples
#' ex <- system.file("extdata", "example", package = "sheepdog")
#' val <- read_validations(list.files(file.path(ex, "validation"),
#'                                    full.names = TRUE))
#' # A logistic calibration with fixed effects only
#' fit <- fit_calibration(val, tp ~ logit_conf * species + site)
#' status <- cell_status(fit, val, p_min = 0.95, min_n = 15)
#' table(status$species, status$status)
#' # With the predictions, cells with no detection and cells reviewed in
#' # full get their own status
#' det <- read_selection_tables(file.path(ex, "birdnet"))
#' status <- cell_status(fit, val, p_min = 0.95, min_n = 15,
#'                       detections = det)
#' table(status$species, status$status)
#' @export
cell_status <- function(fit, validations, p_min = 0.95, min_n = 15,
                        by = NULL, detections = NULL, min_confidence = 0) {
  check_number(min_n, "min_n", lower = 0)
  check_by(validations, by)
  has_det <- !is.null(detections)
  if (has_det) {
    check_prob(min_confidence, "min_confidence")
    detections <- as_input_table(
      detections, c("site", "species_code", "confidence", by), "detections",
      numeric = "confidence")
  }
  lvls <- fit_levels(fit)
  cell_summary <- validations |>
    mutate(across(c(site, species), as.character)) |>
    group_by(site, species, across(all_of(by))) |>
    summarise(n_reviewed = n(), n_tp = sum(tp),
              min_confidence = min(confidence),
              max_confidence = max(confidence),
              max_tp_confidence = if (any(tp == 1)) {
                max(confidence[tp == 1])
              } else NA_real_, .groups = "drop")

  cells <- expand_grid(site = lvls$site, species = lvls$species)
  if (!is.null(by)) {
    cells <- tidyr::crossing(cells, distinct(validations[by]))
  }
  cells <- cells |>
    left_join(cell_summary, by = c("site", "species", by)) |>
    mutate(n_reviewed = replace_na(n_reviewed, 0L),
           n_tp = replace_na(n_tp, 0L))
  if (has_det) {
    cells$n_detected <- count_detections(cells, detections, by,
                                         min_confidence)
  }

  thr <- pmap_dbl(select(cells, site, species, all_of(by), n_reviewed,
                         min_confidence, max_confidence),
                  function(site, species, n_reviewed,
                           min_confidence, max_confidence, ...) {
    if (n_reviewed == 0) return(NA_real_)
    extras <- list(...)[by]
    # Include both observed endpoints, without extrapolating below the
    # reviewed range or missing crossings between 0.99 and the maximum.
    interior <- seq(floor(min_confidence * 100) / 100,
                    max_confidence, by = 0.01)
    scores <- sort(unique(c(min_confidence,
                            interior[interior >= min_confidence &
                                       interior <= max_confidence],
                            max_confidence)))
    grid <- tibble(
      site = factor(site, levels = lvls$site),
      species = factor(species, levels = lvls$species),
      confidence = scores) |>
      mutate(logit_conf = safe_logit(confidence))
    for (col in by) grid[[col]] <- extras[[col]]
    p <- predict_tp(fit, grid)
    if (any(p >= p_min)) min(grid$confidence[p >= p_min]) else NA_real_
  })

  # Without detections, no cell is known to be empty or reviewed in full.
  n_det <- if (has_det) cells$n_detected else rep(NA_integer_, nrow(cells))
  not_detected <- !is.na(n_det) & n_det == 0 & cells$n_reviewed == 0
  census <- !is.na(n_det) & n_det > 0 & cells$n_reviewed >= n_det
  if (has_det && any(!is.na(n_det) & cells$n_reviewed > n_det)) {
    warning(sum(cells$n_reviewed > n_det), " cell(s) have more reviewed ",
            "clips than detections at or above `min_confidence`; check ",
            "that `detections` and `min_confidence` match the clips.",
            call. = FALSE)
  }
  out <- cells |>
    mutate(
      threshold = thr,
      .census_ok = census & !is.na(threshold) &
        !is.na(max_tp_confidence) & max_tp_confidence >= threshold,
      status = case_when(
        not_detected                             ~ "not_detected",
        n_reviewed > 0 & n_tp == 0               ~ "probably_absent",
        n_reviewed >= min_n & !is.na(threshold)  ~ "reliable",
        .census_ok                               ~ "reliable",
        .default = "unreliable"
      ),
      reason = case_when(
        status == "not_detected"    ~ "no detection by the classifier",
        status == "probably_absent" ~ "no true positive among the reviewed clips",
        status == "reliable" & n_reviewed >= min_n ~ "reaches p_min",
        status == "reliable"        ~ paste("all detections reviewed; a true",
                                            "positive reaches p_min"),
        n_reviewed == 0             ~ "no reviewed clip",
        census                      ~ paste("all detections reviewed; no true",
                                            "positive reaches p_min"),
        n_reviewed < min_n          ~ "fewer than min_n reviewed clips",
        .default = "does not reach p_min within the reviewed scores"
      )
    ) |>
    select(site, species, all_of(by), any_of("n_detected"), n_reviewed,
           n_tp, max_confidence, threshold, status, reason) |>
    arrange(species, site, across(all_of(by)))
  out
}

#' Count the predictions of each cell of cell_status()
#'
#' @param cells A data frame with `site`, `species` and the `by` columns.
#' @param detections A data frame of predictions with `site`,
#'   `species_code`, `confidence` and the `by` columns.
#' @param by `NULL` or a character vector of column names.
#' @param min_confidence Numeric scalar, lowest score counted.
#' @return Integer vector, the number of predictions of each row of
#'   `cells` at or above `min_confidence` (0 for none).
#' @noRd
count_detections <- function(cells, detections, by, min_confidence) {
  key_cols <- c("site", "species", by)
  det <- detections |>
    filter(!is.na(confidence), confidence >= min_confidence) |>
    mutate(site = as.character(site),
           species = folder_name(as.character(species_code)))
  # The by columns may differ in type between the two tables (factor in
  # the validations, character in the predictions): match them as text.
  key <- function(tab) {
    do.call(paste, c(lapply(tab[key_cols], as.character), sep = "\r"))
  }
  counts <- table(key(det))
  n <- counts[key(cells)]
  as.integer(replace_na(as.vector(n), 0L))
}

#' Suggest the core species of the community matrices
#'
#' Keeps the species with no unreliable site x species cell in the table of
#' [cell_status()] and at least one reliable cell: reliable where present,
#' and probably absent or not detected elsewhere. Cells `"not_detected"`
#' (with `detections` in [cell_status()]) do not exclude a species, but
#' their zeros rest on the recall of the classifier, not on review.
#'
#' @param status A data frame (or tibble) returned by [cell_status()].
#'
#' @return A character vector of species codes (the `species` column of
#'   the history).
#' @examples
#' ex <- system.file("extdata", "example", package = "sheepdog")
#' val <- read_validations(list.files(file.path(ex, "validation"),
#'                                    full.names = TRUE))
#' fit <- fit_calibration(val, tp ~ logit_conf * species + site)
#' status <- cell_status(fit, val, p_min = 0.95, min_n = 15)
#' suggest_core_species(status)
#' @export
suggest_core_species <- function(status) {
  status |>
    group_by(species) |>
    summarise(ok = !any(status == "unreliable"),
              any_reliable = any(status == "reliable"), .groups = "drop") |>
    filter(ok, any_reliable) |>
    pull(species) |>
    as.character()
}
