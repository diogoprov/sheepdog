# Changelog

## sheepdog (development version)

- Documentation of the thresholds and of the calibration
  ([\#211](https://github.com/diogoprov/sheepdog/issues/211), asked by
  Larissa S. M. Sugai).
  [`?calibrated_thresholds`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md),
  [`?score_detections`](https://provetelab.org/sheepdog/reference/score_detections.md)
  and
  [`?calibrate`](https://provetelab.org/sheepdog/reference/calibrate.md)
  say that the predictions are conditional on the site and species
  effects, and what happens to a site without reviewed clips with each
  engine; the warning for such sites no longer says that only the
  population-level effects are used, since the species effects are too.
  [`?compare_calibration_curves`](https://provetelab.org/sheepdog/reference/compare_calibration_curves.md)
  says that its curves are new fits without random effects, not the
  chosen calibration model.
  [`?warning_signs`](https://provetelab.org/sheepdog/reference/warning_signs.md)
  gives the numeric criterion of every sign, with the details of signs 7
  and 8. The “Choosing a route” article no longer asks for
  `"random_detections"` clips in the calibration, nor contradicts itself
  on
  [`combine_rounds()`](https://provetelab.org/sheepdog/reference/combine_rounds.md).

- [`occasion_draws()`](https://provetelab.org/sheepdog/reference/occasion_draws.md)
  now needs ‘arrow’ 17.0.0 or newer, and stops with an older version
  before it reads the export. Versions 4.0.0 to 16.1.0 can run code
  hidden in a Parquet file (CVE-2024-52338), a risk when the export
  folder comes from someone else.

- [`occasion_history()`](https://provetelab.org/sheepdog/reference/occasion_history.md)
  joins the nights of
  [`threshold_history()`](https://provetelab.org/sheepdog/reference/threshold_history.md)
  or
  [`detection_history()`](https://provetelab.org/sheepdog/reference/detection_history.md)
  into occasions of `block` days, for occupancy models
  ([\#206](https://github.com/diogoprov/sheepdog/issues/206), proposed
  by Larissa S. M. Sugai). It takes the list of recordings, so the
  recorded days without a prediction enter as non-detections, and
  reports the effort of each occasion (`days_recorded`, `n_recordings`).
  Blocks start on the first day of each site or on the same date at all
  sites (`start`), and occasions with fewer than `min_days` recorded
  days are `NA`. Site x species cells without a threshold stay `NA`
  instead of being filled with zeros.
  [`history_matrix()`](https://provetelab.org/sheepdog/reference/history_matrix.md)
  gives the site x occasion matrix of a species.

- [`annotations_to_clips()`](https://provetelab.org/sheepdog/reference/annotations_to_clips.md)
  cuts one clip per call annotated by hand (Raven selection tables or
  csv, read with
  [`read_annotation_tables()`](https://provetelab.org/sheepdog/reference/read_annotation_tables.md)),
  into one folder per species, the layout of the BirdNET training
  folders. The clip file name carries the source recording, the start of
  the call and the species, and `annotation_clips.csv` links each clip
  to its recording, the times of the call in the recording and in the
  clip, the frequency band, the annotator and the annotation table,
  which exporting clips from the annotation software usually loses.
  Clips span the call plus `padding`, or have a fixed `clip_length`
  centred on the call. Other fields of the annotations, such as the call
  type, a quality grade or the confidence of a BirdNET detection, are
  kept with the new argument `keep` of
  [`read_annotation_tables()`](https://provetelab.org/sheepdog/reference/read_annotation_tables.md),
  go into the table, and can be added to the clip name with
  `name_fields`.

- [`cell_status()`](https://provetelab.org/sheepdog/reference/cell_status.md)
  takes the predictions as an optional `detections` argument (with
  `min_confidence`), as
  [`review_support()`](https://provetelab.org/sheepdog/reference/review_support.md)
  does ([\#198](https://github.com/diogoprov/sheepdog/issues/198)).
  Without them, a cell with no detection and a fully reviewed cell with
  fewer than `min_n` clips were both `"unreliable"`, so
  [`suggest_core_species()`](https://provetelab.org/sheepdog/reference/suggest_core_species.md)
  could return no species in designs with many rare species. With them,
  cells with no detection get the status `"not_detected"` (“no detection
  by the classifier”, not a confirmed absence), which does not exclude a
  species from the core, and a cell whose detections were all reviewed
  is `"reliable"` when a true positive scores at or above the threshold,
  whatever `min_n`. The output gains `n_detected`. Without `detections`,
  the results are unchanged.

- [`combine_rounds()`](https://provetelab.org/sheepdog/reference/combine_rounds.md)
  gives dual-frame weights to `"score_bands"` and `"random_detections"`
  clips above the `threshold` of the random rounds. Their weights were
  added as they were, so the pooled weighted precision was biased
  upwards at cuts below that threshold (found in
  [\#187](https://github.com/diogoprov/sheepdog/issues/187)). In each
  site x species cell, the weights of the two designs above the
  threshold are now scaled by the share of each design among those
  clips; the design probabilities are kept in `inclusion_prob_design`,
  which
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  uses.

- [`inclusion_audit()`](https://provetelab.org/sheepdog/reference/inclusion_audit.md)
  checks how a validation set was included, before it is used
  ([\#191](https://github.com/diogoprov/sheepdog/issues/191)). It
  compares the units that were checked with those that could have been:
  predictions by species and score band (`unit = "prediction"`), or
  recordings or minutes by hour, site or date (`unit = "recording"`,
  `"minute"`). Each group gets its inclusion rate with a Wilson
  interval, the share of positive verdicts, and a flag when the interval
  excludes the expected rate (constant by default, or one declared per
  group). It reads a `validation_by_clip.csv` or a plain table of
  checked units (`source_audio`, optional times, species and verdicts).
  The checked rows of over-included groups are marked in
  `inclusion_flag`, which
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md),
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
  and
  [`threshold_by_group()`](https://provetelab.org/sheepdog/reference/threshold_by_group.md)
  leave out with a message.
  [`plot_inclusion_audit()`](https://provetelab.org/sheepdog/reference/plot_inclusion_audit.md)
  draws the rates, and `threshold_record(inclusion = )` reports the
  flagged groups.

- Which design feeds the empirical threshold
  ([\#187](https://github.com/diogoprov/sheepdog/issues/187)):
  [`?select_clips`](https://provetelab.org/sheepdog/reference/select_clips.md)
  has a new section, Designs for the threshold. It recommends
  `"score_bands"` for the threshold and `"random_detections"` for
  false-positive occupancy models only, and gives the order of the two
  rounds when a project needs both. The “Choosing a route” article now
  says that route A works with any weighted design, best
  `"score_bands"`, applies `threshold_conservative` in its code, and
  shows the two-round workflow;
  [`?review_support`](https://provetelab.org/sheepdog/reference/review_support.md)
  says how its labels behave with each design. The help of
  [`combine_rounds()`](https://provetelab.org/sheepdog/reference/combine_rounds.md)
  now warns that the pooled weighted precision of a `"score_bands"`
  round and `"random_detections"` rounds is biased upwards at cuts below
  the `threshold` of the `"random_detections"` rounds; it is unbiased at
  or above it.

- [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  and
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
  now name, in their warning, every cell whose reviewed clips lack
  `inclusion_prob` in part or in full, and say what `weighted` does with
  them ([\#190](https://github.com/diogoprov/sheepdog/issues/190)).
  Before, a cell whose clips all lacked it (only `"top"` clips, say)
  fell back to the unweighted precision without a warning, and
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
  did not warn at all.
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
  also checks `weighted`, stops when `weighted = TRUE` and no clip has
  `inclusion_prob`, and returns `precision_used`. The help of
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  has a new section, Cells without weights, and recommends dropping
  `"top"` clips and setting `weighted = TRUE` when rounds of different
  designs are combined.

- Window-level ground truth from annotated recordings
  ([\#185](https://github.com/diogoprov/sheepdog/issues/185)):
  [`read_annotation_tables()`](https://provetelab.org/sheepdog/reference/read_annotation_tables.md)
  reads tables of calls with their start and end (Raven selection tables
  or csv files, with a completeness flag per recording), and
  [`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md)
  labels every classifier window of the complete recordings as positive,
  negative or uncertain by an explicit overlap rule, with the score of
  the species in the window and its inclusion probability.
  [`window_performance()`](https://provetelab.org/sheepdog/reference/window_performance.md)
  gives precision, recall and F-score per window and threshold, weighted
  by `1 / inclusion_prob`, with intervals from a bootstrap of whole
  recordings;
  [`window_calibration()`](https://provetelab.org/sheepdog/reference/window_calibration.md)
  compares the calibration model with the share of positive windows, out
  of the sample it was fitted on.

- `select_clips(sampling_mode = "random_recordings", window_review = TRUE)`
  cuts each drawn recording (or minute) into the windows of the
  classifier (`window`, `window_step`), one clip per window and species,
  so that every window gets a verdict without time stamps
  ([\#185](https://github.com/diogoprov/sheepdog/issues/185)). The
  manifest gains the column `review_unit` (`"occasion"`, `"window"` or
  `"detection"`).
  [`review_to_windows()`](https://provetelab.org/sheepdog/reference/review_to_windows.md)
  turns the reviewed windows into the table of
  [`window_performance()`](https://provetelab.org/sheepdog/reference/window_performance.md)
  and
  [`window_calibration()`](https://provetelab.org/sheepdog/reference/window_calibration.md),
  and
  [`recall_ceiling()`](https://provetelab.org/sheepdog/reference/recall_ceiling.md)
  and
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  read them per occasion (positive when any window is positive).

- The documentation of
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  and the article on sampling designs now state how `target_total` and
  `max_per_species` choose the units within an hour: in a random order
  controlled by `seed`, not by confidence, in `"top"` and in
  `"random_detections"`
  ([\#183](https://github.com/diogoprov/sheepdog/issues/183)).

- The articles of the website are grouped in six menus (Get started,
  Stage 1: selecting and reviewing clips, Stage 2: calibration, Stage 3:
  from detections to results, Case studies, Beyond the workflow), each
  with a short description. The articles on reviewing in the BirdNET GUI
  and in the review app were merged into one, “Reviewing clips: the
  BirdNET GUI or the sheepdog app”, which compares the two tools and has
  a single section on several reviewers. Old URLs redirect to the new
  sections, and the original sources are kept in
  `dev/articles-archive/`. The “Where next” of
  [`vignette("sheepdog")`](https://provetelab.org/sheepdog/articles/sheepdog.md)
  now lists every article, grouped as on the website.

- [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md)
  and
  [`extract_validation_clips()`](https://provetelab.org/sheepdog/reference/extract_validation_clips.md)
  follow the output of BirdNET-Analyzer 3.0, which writes one selection
  table for all the recordings of the folder analysed. The new argument
  `site_from = "audio_folder"` takes the site from the folder of each
  recording in `Begin Path`, for a single run over one subfolder per
  site; a message says when the table of a site holds recordings from
  several folders. A warning is given when the settings files of
  BirdNET-Analyzer 2.4 and 3.0 sit under the same folder, since the two
  versions score recordings differently. The other changes of the 3.0
  tables (the `Scientific Name` column, the new column order,
  confidences with all their digits and `Begin Time (s)` counting across
  recordings) need no change: sheepdog reads columns by name and places
  detections by `File Offset (s)`.

- [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  writes schema 1.5, which only adds to 1.4: `identity` and
  `identity_certainty` in `validation.csv`, the identity a reviewer gave
  to a negative or uncertain clip in
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md) or
  with
  [`join_identities()`](https://provetelab.org/sheepdog/reference/join_identities.md)
  (empty where none was given). A reader can tell confusion between
  classes from noise by matching `identity` against the classifier
  labels, as
  [`confuser_summary()`](https://provetelab.org/sheepdog/reference/confuser_summary.md)
  does.

- New
  [`read_classifier_output()`](https://provetelab.org/sheepdog/reference/read_classifier_output.md)
  reads the predictions of Perch (the inference CSV of perch-hoplite and
  of the earlier perch repository), of OpenSoundscape (the table of
  [`predict()`](https://rdrr.io/r/stats/predict.html)) and of Arbimon
  pattern matching jobs (with the reviews done in Arbimon in `verdict`),
  and returns them in the shape of
  [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md).
  Logits are turned into confidences with the logistic function
  (`score_scale`), and the original score is kept.

- [`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md)
  also takes a table of predictions, such as the output of
  [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md)
  or
  [`read_classifier_output()`](https://provetelab.org/sheepdog/reference/read_classifier_output.md),
  instead of paths to selection tables.

- [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
  now defaults to `sustained = NULL`, which still means `TRUE` but warns
  once per session: in the next minor version the default becomes
  `FALSE`, as in
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md),
  so that the point `threshold` of the bootstrap matches the threshold
  of
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  and
  [`threshold_record()`](https://provetelab.org/sheepdog/reference/threshold_record.md)
  compares like with like. Set `sustained = TRUE` to keep the current
  thresholds.

- Stricter argument checks, from the findings of `autotest`: scalar
  arguments (seeds, minimum counts, probabilities, paths and patterns)
  now stop when given a vector, a non-whole number where a count is
  expected, or a value out of the documented range, and logical
  arguments stop on anything but `TRUE` or `FALSE`. Column names given
  as arguments (`threshold_column`, `within`) are checked against the
  table, and `confuser_summary(verdicts)` against the known verdicts.
  Valid input gives the same results as before; the `@return` sections
  now name the class returned.

- [`calibrated_thresholds()`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md)
  always returns a tibble, also when `scored` or `cells` is a data.frame
  or a data.table, and `p_tp_at_threshold` no longer carries names.

- [`cut_clips()`](https://provetelab.org/sheepdog/reference/cut_clips.md)
  checks up front that the manifest has the columns it uses.

- The examples that fit a brms model run with
  `@examplesIf interactive()` instead of `\dontrun{}`.

- Every exported function now has examples, built on the data shipped in
  `inst/extdata/example`. The examples that fit a brms model, or that
  need an export written with one, are not run.

- Messages and warnings caught while fitting are collected without
  global assignment, and the spectrogram panel of
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md)
  restores the graphical parameters with `on.exit(add = TRUE)`.

- [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  gains `control`: a
  [`lme4::glmerControl()`](https://rdrr.io/pkg/lme4/man/lmerControl.html)
  object or a list of
  [`stats::glm.control()`](https://rdrr.io/r/stats/glm.control.html)
  arguments with `engine = "lme4"` (to change the optimiser, the
  evaluation budget or the convergence tolerances), or the list of
  sampler settings of
  [`brms::brm()`](https://paulbuerkner.com/brms/reference/brm.html) with
  `engine = "brms"`. The defaults are unchanged.

- [`plot_calibration()`](https://provetelab.org/sheepdog/reference/plot_calibration.md)
  gains `interval` and `level`: a pointwise band around each curve, a
  Wald confidence interval for `glm` fits, the same from the fixed
  effects only for `glmerMod` fits, and posterior quantiles for
  `brmsfit` fits. Off by default.

- Tables given to the sampling and threshold functions
  ([`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md),
  [`select_directed()`](https://provetelab.org/sheepdog/reference/select_directed.md),
  [`threshold_history()`](https://provetelab.org/sheepdog/reference/threshold_history.md),
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md),
  [`precision_by_bin()`](https://provetelab.org/sheepdog/reference/precision_by_bin.md),
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md),
  [`compare_thresholds()`](https://provetelab.org/sheepdog/reference/compare_thresholds.md)
  and the other functions that read reviewed clips) are converted to a
  tibble on entry: a `data.table` or a column with extra classes (such
  as ‘units’) now gives the same result as a plain data frame, and list
  columns raise an error. Predictions without a score or an audio path
  are left out with a message, as are clips reviewed with a known design
  but without a score.

- New option `sheepdog.missing`: `options(sheepdog.missing = "error")`
  stops on missing values instead of leaving the rows out with a message
  (see
  [`?sheepdog`](https://provetelab.org/sheepdog/reference/sheepdog-package.md),
  section “Input tables and missing values”).

- [`vignette("performance")`](https://provetelab.org/sheepdog/articles/performance.md)
  reports how the fitting time scales with the number of reviewed clips
  and compares partial pooling with per-species and global
  [`glm()`](https://rdrr.io/r/stats/glm.html) fits
  (`dev/benchmarks/scaling.R`).

- The README gains CRAN status, CRAN downloads and lifecycle (stable)
  badges. `data.table` is now suggested, for the tests of the table
  classes.

- Internal code: local variables, internal arguments and comments are
  now in English, and every internal function has a roxygen block (not
  exported, no help page). The argument documentation of the exported
  functions now opens with the expected type and length of each input.
  No change to arguments, outputs or messages.

- [`combine_rounds()`](https://provetelab.org/sheepdog/reference/combine_rounds.md)
  keeps the clips of a `"score_bands"` round (or of any other design) as
  they are: their `inclusion_prob`, `n_candidates` and `n_drawn` are no
  longer overwritten by those of the `"random_detections"` stratum, and
  an occasion drawn by both designs no longer stops it as a repeated
  round. `post_validation(previous = )` of a `"score_bands"` round drawn
  after random rounds now works. Documented in
  [`combine_rounds()`](https://provetelab.org/sheepdog/reference/combine_rounds.md),
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  and
  [`vignette("validation-effort")`](https://provetelab.org/sheepdog/articles/validation-effort.md).

- The documentation now names the project DiverSons instead of FrogNet.
  The vignette `frognet-workflow` is now `diversons-workflow` (also its
  Portuguese translation); the old article addresses redirect to the new
  ones.

- Infrastructure following the rOpenSci packaging guide: `inst/CITATION`
  (so that `citation("sheepdog")` works), `codemeta.json`, a
  contributing guide and a code of conduct (in `.github/`), and
  repostatus and R-CMD-check badges in the README.

- `CITATION.cff` and the README now point to the Zenodo concept DOI
  (10.5281/zenodo.22696209), which always resolves to the latest
  version; they pointed to the DOI of version 1.0.0.

- The rOpenSci statistical standards of the General, Regression and
  Bayesian categories are documented with `srr` tags
  (`R/srr-stats-standards.R`; the roclet runs with
  `devtools::document()`). The triage and the remaining gaps are in
  `dev/ropensci-stats/gap-table.md`.

- `calibrate(engine = "brms")` now passes its `seed` to the Bayesian
  refit (unless `brms_args` has one), so the whole run is reproducible;
  before, the refit drew a random seed.
  `fit_calibration(engine = "brms")` draws a seed from R’s generator
  when none is given (reproducible with
  [`set.seed()`](https://rdrr.io/r/base/Random.html)) and keeps it in
  `attr(fit, "sheepdog_seed")`;
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  writes it to `calibration_model.txt`.

- Documentation for the rOpenSci statistical standards:
  [`?fit_calibration`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  now describes how the formula becomes a model matrix, the fixed ‘lme4’
  optimiser settings, the computational defaults of the Bayesian fit
  (NUTS through ‘brms’ and Stan, with references), initial values,
  verbosity, and the intervals and residuals of the fitted models. The
  convergence diagnostics are documented with their reference and with
  trace plots.
  [`calibration_prior()`](https://provetelab.org/sheepdog/reference/calibration_prior.md),
  [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  and
  [`prior_predictive_calibration()`](https://provetelab.org/sheepdog/reference/prior_predictive_calibration.md)
  have examples.
  [`?sheepdog`](https://provetelab.org/sheepdog/reference/sheepdog-package.md)
  has a glossary and documents that option arguments are case-sensitive;
  the README shows how to set the prior and how sheepdog relates to a
  per-species [`glm()`](https://rdrr.io/r/stats/glm.html) calibration;
  the contributing guide has a life cycle statement and explains how to
  run the tests that fit Stan models.

- The description of the posterior grid in
  [`?score_detections`](https://provetelab.org/sheepdog/reference/score_detections.md)
  had slipped into the documentation of the argument `grid_step` (also
  inherited by
  [`history_draws()`](https://provetelab.org/sheepdog/reference/history_draws.md),
  [`calibrated_thresholds()`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md)
  and
  [`compare_thresholds()`](https://provetelab.org/sheepdog/reference/compare_thresholds.md));
  it is now in the Details.

- Input checks (rOpenSci standards, phase 3).
  [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  and
  [`compare_calibration_models()`](https://provetelab.org/sheepdog/reference/compare_calibration_models.md)
  check that `validations` is a data frame with the needed columns, that
  `tp` is 0/1 and the formula’s response, and convert the table to a
  tibble; rows with missing values in the formula’s variables are left
  out with a message. Before a fit,
  [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  stops when all verdicts are equal or the fixed effects are collinear,
  warns when the verdicts are completely separated by the score, and
  reports species with one verdict class; with `engine = "brms"`,
  `prior` must be a `brmsprior`.
  [`read_validations()`](https://provetelab.org/sheepdog/reference/read_validations.md)
  and
  [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md)
  stop on confidence scores that are NaN, infinite or outside 0 to 1,
  and
  [`read_validations()`](https://provetelab.org/sheepdog/reference/read_validations.md)
  reports the clips left out for a missing score and the scores bounded
  before the logit. Scalar arguments of
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md),
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md),
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md),
  [`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md),
  [`history_draws()`](https://provetelab.org/sheepdog/reference/history_draws.md),
  [`calibration_diagnostics()`](https://provetelab.org/sheepdog/reference/calibration_diagnostics.md),
  [`calibration_ppc()`](https://provetelab.org/sheepdog/reference/calibration_ppc.md)
  and
  [`plot_calibration_draws()`](https://provetelab.org/sheepdog/reference/plot_calibration_draws.md)
  are checked for length and range.
  [`calibration_prior()`](https://provetelab.org/sheepdog/reference/calibration_prior.md)
  warns when a covariate given the normal(0, 1) prior is not
  standardised. Output files of
  [`list_recordings()`](https://provetelab.org/sheepdog/reference/list_recordings.md),
  [`threshold_record()`](https://provetelab.org/sheepdog/reference/threshold_record.md),
  [`warning_signs()`](https://provetelab.org/sheepdog/reference/warning_signs.md)
  and
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md)
  get their extension when it is missing.

- [`compare_calibration_models()`](https://provetelab.org/sheepdog/reference/compare_calibration_models.md)
  now stops when a model uses a column that `validations` lacks, instead
  of warning that the fit failed in every fold.

- Tests for the rOpenSci standards (phase 4): parameter recovery of
  [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  under several seeds, estimates improving with more reviewed clips,
  edge conditions (empty, non-numeric, constant and collinear input,
  separation), noise at machine precision, stability across seeds, and
  the accessor methods of the fitted models. Extended tests, switched on
  by `SHEEPDOG_EXTENDED_TESTS=true` (the earlier `SHEEPDOG_TEST_BRMS`
  still works), fit Stan models to check prior and posterior recovery
  and scaling with the data; a GitHub Actions workflow runs them weekly.

- [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  now stops when a grouping factor of the random effects has one level
  per reviewed clip; ‘lme4’ fitted such models with an unidentifiable
  variance.

- Condition messages shared by several functions now have one wording:
  missing columns are reported as “`x` lacks the column(s): …”
  everywhere (some functions said “lacks column(s)” or “needs the
  column(s)”), a missing `cluster` column of
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
  and
  [`recall_ceiling()`](https://provetelab.org/sheepdog/reference/recall_ceiling.md)
  is reported the same way, and `conf` of
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md),
  [`recall_ceiling()`](https://provetelab.org/sheepdog/reference/recall_ceiling.md)
  and
  [`compare_calibration_curves()`](https://provetelab.org/sheepdog/reference/compare_calibration_curves.md)
  must be “a number strictly between 0 and 1”.
  [`read_validations()`](https://provetelab.org/sheepdog/reference/read_validations.md)
  now distinguishes files without reviewed clips from clips without a
  verdict and a score.

## sheepdog 3.4.1

CRAN release: 2026-12-14

- CRAN incoming checks: the examples of
  [`compare_calibration_curves()`](https://provetelab.org/sheepdog/reference/compare_calibration_curves.md)
  (now the logistic and quadratic curves with three folds) and
  [`warning_signs()`](https://provetelab.org/sheepdog/reference/warning_signs.md)
  (30 bootstrap replicates) run faster.

## sheepdog 3.4.0

- CRAN review: the Description no longer starts with “Tools to”, and the
  examples that were in `\dontrun{}` now run on the example data of
  `inst/extdata/example` (or, for
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md),
  only in interactive sessions).

- New
  [`read_pamdp()`](https://provetelab.org/sheepdog/reference/read_pamdp.md)
  reads a pamDP data package (the format of pamflow, adapted from
  Camtrap DP): the machine predictions of `observations.csv` come in the
  shape of
  [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md),
  and the audio files of `media.csv` in the shape of
  [`list_recordings()`](https://provetelab.org/sheepdog/reference/list_recordings.md),
  including those without predictions. Both go to
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  and
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md).

- The help page of
  [`warning_signs()`](https://provetelab.org/sheepdog/reference/warning_signs.md)
  now presents the verdict as a diagnosis of the heterogeneity of the
  data (what the ecological model has to account for), not of the
  reliability of the threshold. In resamples of a real data set and in
  simulations, the verdict did not tell apart the samples whose
  threshold missed the target, and no change of its rule that was tried
  fixed that; the reliability of the threshold is left to
  `threshold_conservative`. The rule and the labels of the verdict did
  not change. The Markdown report says the same in its header
  (`dev/verdict-6c.md`).

- Larissa S. M. Sugai and Liliana Piatti are now copyright holders with
  Diogo B. Provete (`LICENSE`, `LICENSE.md` and the `cph` role in
  `DESCRIPTION`).

- The documentation now recommends the conservative threshold of
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
  (`threshold_conservative`) as the threshold to apply, instead of the
  point threshold of
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md):
  the point threshold is nearly unbiased but misses the target in a
  large share of samples by sampling variation alone, and no warning
  sign from the same sample tells those samples apart (`dev/oob-6b/`).
  The help pages of
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md),
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md),
  [`threshold_history()`](https://provetelab.org/sheepdog/reference/threshold_history.md)
  and
  [`warning_signs()`](https://provetelab.org/sheepdog/reference/warning_signs.md),
  the vignette `validation-effort`, the article *Choosing a route* and
  the diagram of stage 1 were updated. No default changed.

- The help page of
  [`compare_calibration_curves()`](https://provetelab.org/sheepdog/reference/compare_calibration_curves.md)
  now says that `"keep_logistic"` does not guarantee the target when the
  precision levels off just above it, and that the verdict is a check of
  the shape of the curve, not the choice of the threshold. In
  simulations, choosing the logistic threshold when the verdict keeps
  the logistic, and the conservative threshold otherwise, missed the
  target in a third to two thirds of the samples in that case, against
  3-4% for the conservative threshold alone (`dev/oob-6b/`).

- [`warning_signs()`](https://provetelab.org/sheepdog/reference/warning_signs.md)
  gains sign 9: the design effect of the false positives above the
  threshold by recording (new arguments `cluster` and `max_deff`). False
  positives that concentrate in a few recordings make intervals that
  treat clips as independent too narrow, and can turn into false
  occupied sites. Sign 9 is computed whenever the reviewed clips have
  `source_audio` and several clips per recording, so `n_checked` and the
  verdict of existing calls may change.

- `compare_calibration_curves(n_boot = )` resamples whole recordings to
  give a bootstrap interval of the difference between the logistic and
  the weighted thresholds (`diff_weighted_lower`,
  `diff_weighted_upper`). With it, a difference larger than `tolerance`
  counts against the logistic only when the interval excludes 0, that is
  when the two thresholds disagree more than the sample allows. The
  default `n_boot = 0` keeps the previous behaviour.

- [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
  stops with an error when `cluster` is constant within the cells
  (`"site"`, `"species_folder"` or a `by` column), and gives `NA` in
  `threshold_median`, `threshold_conservative` and `share_reached`, with
  a warning, for a cell with a single resampling unit. Before, such
  cells got an interval of zero width.

- The documentation of
  [`warning_signs()`](https://provetelab.org/sheepdog/reference/warning_signs.md)
  states that its verdict is not a probability that the threshold fails:
  the signs reach further with larger samples, so a large sample tends
  to raise more of them even when its threshold is more precise. The
  documentation of
  [`compare_calibration_curves()`](https://provetelab.org/sheepdog/reference/compare_calibration_curves.md)
  states that its verdict detects a drop of the precision at the top of
  the scores (false positives with high scores), and is not a general
  choice of the best curve.

- [`compare_calibration_curves()`](https://provetelab.org/sheepdog/reference/compare_calibration_curves.md)
  takes several targets in one call (`target = c(0.90, 0.95)`): the
  curves and the cross-validation are fitted once per group, and the
  result gains a `target` column, with one row per group x target x
  curve. The new argument `cv = FALSE` skips the cross-validation when
  only the thresholds and the verdict are needed.

- `select_clips(sampling_mode = "score_bands")` accepts
  `strata = "species"`, which pools the sites and draws `n_top` clips
  per species x score band, for a threshold of the species when the cut
  per site x band would be too coarse.

- [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md),
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  and the other functions built on the empirical threshold are faster:
  the precision at every candidate cut is computed in one pass over the
  clips sorted by score, with the same result (about ten times faster in
  a bootstrap of 360 clips).

- Bug fix: `select_clips(sampling_mode = "random_recordings", sites = )`
  now restricts the list of recordings to `sites`; it only filtered the
  predictions, so every site of `recordings` was drawn.

- New
  [`warning_signs()`](https://provetelab.org/sheepdog/reference/warning_signs.md):
  for each species, the warning signs of the threshold workflow that a
  review sample can show (1, low recall ceiling, from
  [`recall_ceiling()`](https://provetelab.org/sheepdog/reference/recall_ceiling.md);
  2, the threshold discards most true positives; 6, false-positive rates
  that vary by site or season, with the main confusing identity; 7, a
  threshold below target in some group, from
  [`threshold_by_group()`](https://provetelab.org/sheepdog/reference/threshold_by_group.md);
  8, a logistic curve wrong near the threshold, from
  [`compare_calibration_curves()`](https://provetelab.org/sheepdog/reference/compare_calibration_curves.md)),
  and a verdict: `"trustworthy_with_care"`, `"use_with_caveats"` or
  `"not_trustworthy"`. Optionally writes the report as Markdown.

- New
  [`recall_ceiling()`](https://provetelab.org/sheepdog/reference/recall_ceiling.md):
  from the occasions of `"random_recordings"` annotated by ear and the
  highest score of the species in each, the recall ceiling (share of the
  occasions with the species that have any prediction at or above
  `min_confidence`) and the recall at one or more thresholds (a vector,
  or a table of thresholds per group such as the output of
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  or
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)),
  weighted by `1 / inclusion_prob`, with intervals from a bootstrap of
  whole recordings. Also reports the occasions with the species and no
  prediction (`n_missed`). The `validation-effort` vignette gains a
  section on it.

- New
  [`compare_calibration_curves()`](https://provetelab.org/sheepdog/reference/compare_calibration_curves.md):
  checks the shape of the calibration curve before a threshold is taken
  from it. For each species (or `by` group), fits the logistic in the
  logit of the score, a quadratic, a GAM (`mgcv`) and a monotone GAM
  (`scam`), weighted by `1 / inclusion_prob` when the clips have it, and
  reports the cross-validated log-loss (folds of whole recordings), the
  calibration error in the high score bins, the thresholds of each curve
  (probability and precision rules) against the weighted count of
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md),
  and a verdict from the decision table of the threshold workflow
  (`"keep_logistic"`, `"use_monotone_or_weighted"`,
  `"no_curve_reaches_target"`, `"sample_more_near_threshold"`).
  [`plot_calibration_curves()`](https://provetelab.org/sheepdog/reference/plot_calibration_curves.md)
  draws the curves over the observed precision by bin. `mgcv` and `scam`
  join Suggests; a curve whose package is missing is left out with a
  message. The `calibration` vignette gains a section on it.

- The Setup tab of
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md)
  offers `sampling_mode = "score_bands"`, with its strata and score
  bands; fields the mode does not take (total and maximum per species,
  threshold) are not passed on. The vignette `sampling-designs` gains a
  section on the mode.

- New `sampling_mode = "score_bands"` in
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md):
  `n_top` clips drawn at random in each stratum x score band
  (`score_breaks`, default 0.1, 0.4, 0.7, 1), with `inclusion_prob` =
  drawn / candidates of the stratum x band. These clips are meant for
  thresholds and calibration curves across the whole score range, not
  for the false-positive rate of an occupancy model, because they were
  chosen by their score. The documentation of
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  gains a table of which design serves which use.
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  warns that crywolf drops these clips.

- New
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md):
  the uncertainty of the threshold of
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  by resampling whole recordings (or nights) within each cell, with a
  conservative threshold (an upper quantile) and the share of replicates
  that reach the target.

- New
  [`threshold_by_group()`](https://provetelab.org/sheepdog/reference/threshold_by_group.md):
  the precision that one threshold per cell gives in each month, hour or
  other group, flagging the groups below the target.

- New
  [`threshold_record()`](https://provetelab.org/sheepdog/reference/threshold_record.md):
  one table (and optionally a Markdown file) with the threshold, its
  interval, the groups below the target and the provenance of the clips.

- `run_app(blind = TRUE)`: blind review, which hides the score, the
  sampling design and the clip file name, and shuffles the queue once
  per reviewer.

- New
  [`select_directed()`](https://provetelab.org/sheepdog/reference/select_directed.md):
  a review round aimed by a model. Units (such as site x month x
  species) are drawn with probability proportional to a size, typically
  the expected gain of a review, with a floor that keeps every unit
  drawable; one candidate occasion is drawn in each unit and all its
  predictions \>= `threshold` become clips. The manifest has
  `sampling_mode = "directed_pps"` and `inclusion_prob` = probability of
  the unit / candidate occasions of the unit; the units and their
  inclusion probabilities are returned in the attribute `"units"`. Clips
  of earlier rounds (`previous`) are left out.

- [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  writes clips of `"directed_pps"` to `validation.csv`, with
  `review_scope = "occasion"` when every prediction of the occasion has
  a verdict, as in `"random_detections"`. The warning about clips in
  more than one design now covers every pair of designs.

- The Review tab of
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md)
  has an optional *Identity* field for what a negative or uncertain clip
  is (free text or suggestions from the manifest classes and the new
  [`identity_categories()`](https://provetelab.org/sheepdog/reference/identity_categories.md)),
  marked *sure* or *probable*. The verdicts file gains the columns
  `identity` and `identity_certainty`; files of earlier versions are
  still read, and are rewritten once with the new columns at their next
  verdict.
  [`app_verdicts()`](https://provetelab.org/sheepdog/reference/app_verdicts.md)
  returns both columns.

- New
  [`join_identities()`](https://provetelab.org/sheepdog/reference/join_identities.md):
  adds identities recorded outside the app (a spreadsheet with one row
  per clip) to a table of verdicts, keeping those of the app and warning
  about identities on clips that are not negative.

- New
  [`confuser_summary()`](https://provetelab.org/sheepdog/reference/confuser_summary.md):
  for each target class, the identities of its negative clips, flagging
  those that are classes of the classifier.

- [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md),
  `review_queue()` and
  [`post_validation()`](https://provetelab.org/sheepdog/reference/post_validation.md)
  stop with a clear error when the manifest file is empty (0 bytes or
  only the header) or missing, instead of reporting missing columns. An
  empty (0-byte) `verdicts_file` also stops with a clear error, since
  new verdicts would be written without the header.

- [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  writes schema 1.4, which only adds to 1.3: `n_windows` in
  `occasions.csv` (new argument `window_step`), `round`, `stratum`,
  `n_candidates`, `n_drawn` and `review_scope` in `validation.csv`, and
  the design of the draw in `schema.json` (new argument `candidates`).
  The version no longer depends on the tables written.

- The stage figures now also appear in the vignettes and articles, with
  new figures on where false positives come from and on occupancy with
  false positives. The site has a new Cheat sheets tab, with a cheat
  sheet and an illustrated guide by Larissa S. M. Sugai to download.

- New
  [`threshold_history()`](https://provetelab.org/sheepdog/reference/threshold_history.md):
  the nightly history of the empirical route, from the thresholds of
  [`review_support()`](https://provetelab.org/sheepdog/reference/review_support.md),
  with no calibration model. Nights of cells without a threshold stay in
  the history as effort, with `NA` in the detection columns.

- `previous` in
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  and
  [`extract_validation_clips()`](https://provetelab.org/sheepdog/reference/extract_validation_clips.md)
  also takes the reviews of the other random design
  (`"random_detections"` and `"random_recordings"`). The draw stays
  independent, and `previously_reviewed` marks the clips that overlap an
  earlier review. With the new `inherit = TRUE`, clips whose verdict
  follows from that review get `inherited_verdict`: an absent recording
  makes its predictions negative, a positive prediction makes its
  recording present.
  [`cut_clips()`](https://provetelab.org/sheepdog/reference/cut_clips.md)
  and the review app skip them,
  [`post_validation()`](https://provetelab.org/sheepdog/reference/post_validation.md)
  fills them in, and
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  leaves them out with a warning, as they repeat a judgement and are
  chosen by their verdict. It also warns about occasions in both
  `validation` and `recordings_verified`, which a model takes as two
  independent reviews
  ([\#102](https://github.com/diogoprov/sheepdog/issues/102)).

- New
  [`compare_thresholds()`](https://provetelab.org/sheepdog/reference/compare_thresholds.md):
  the thresholds of
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  and
  [`calibrated_thresholds()`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md)
  side by side for each site x species, with a `flag` that compares the
  empirical and the model-precision thresholds, the
  [`calibration_quality()`](https://provetelab.org/sheepdog/reference/calibration_quality.md)
  status and a mark for model thresholds above the highest reviewed
  score. `post_validation(fit = )` writes it to
  `thresholds_compared.csv`
  ([\#104](https://github.com/diogoprov/sheepdog/issues/104)).

- [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  gains `sustained`: with `TRUE`, the target precision must also hold at
  every higher cut with at least `min_n` clips, the rule of
  [`calibrated_thresholds()`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md).
  The default, `FALSE`, keeps the thresholds as they were, because the
  empirical precision of high cuts is noisy; the documentation gives the
  cost ([\#104](https://github.com/diogoprov/sheepdog/issues/104)).

- Review rounds:
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  and
  [`extract_validation_clips()`](https://provetelab.org/sheepdog/reference/extract_validation_clips.md)
  gain `previous`, `candidates` and `cells`, to draw another round of a
  design without repeating what was reviewed. In `"random_detections"`,
  the occasions drawn earlier leave the pool and the rounds together are
  a simple random sample of each stratum. The first round writes
  `candidates.csv`, later rounds draw from it, and a different
  `threshold`, `occasion_unit` or `strata`, or a cap, is refused.
  Manifests gain `round`, `n_candidates`, `n_drawn` and
  `inclusion_prob_round`. The new
  [`combine_rounds()`](https://provetelab.org/sheepdog/reference/combine_rounds.md),
  also through `read_validation_tables(candidates = )` and
  `post_validation(previous = )`, gives every clip the cumulative
  `inclusion_prob`;
  [`review_support()`](https://provetelab.org/sheepdog/reference/review_support.md)
  then adds `n_rounds` and `reached_last_round`.
  [`vignette("validation-effort")`](https://provetelab.org/sheepdog/articles/validation-effort.md)
  measures the bias of stopping when a cell reaches the target
  ([\#107](https://github.com/diogoprov/sheepdog/issues/107)).

- [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md):
  weighted cells no longer fail when the highest score rounds up past
  itself (0.996 gives the cut 1).

- [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  now chooses the cut with the precision weighted by
  `1 / inclusion_prob` in the cells whose clips all have it, as
  `"random_detections"` draws strata with unequal probabilities. `min_n`
  applies there to Kish’s effective sample size, given in `n_eff`, and
  `precision_used` says which precision chose each cut. **Thresholds of
  such cells can change**; `weighted = FALSE`, also in
  [`post_validation()`](https://provetelab.org/sheepdog/reference/post_validation.md)
  and
  [`review_support()`](https://provetelab.org/sheepdog/reference/review_support.md),
  restores the previous choice. Cells that mix clips with and without
  `inclusion_prob` use the unweighted precision, with a warning. Tables
  without `inclusion_prob` are unchanged
  ([\#103](https://github.com/diogoprov/sheepdog/issues/103)).

- New
  [`calibration_quality()`](https://provetelab.org/sheepdog/reference/calibration_quality.md):
  checks the calibrated probabilities by species (or by cell) on
  held-out clips, with the gain in log-loss over a null model, the AUC
  of the probabilities and of the raw score within the group, the
  calibration intercept and slope, and a `status`. The measures of
  [`compare_calibration_models()`](https://provetelab.org/sheepdog/reference/compare_calibration_models.md)
  cover all the clips and can hide a species whose score says little.
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  writes `calibration_quality.csv`, returns `quality` and names the
  groups marked `"poor"`.

- [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md):
  `"random_detections"` now says so when every candidate occasion was
  taken (all `inclusion_prob` equal to 1), which is a census and not a
  random draw.

- [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md):
  the app opens on a new Intro tab with a graphical abstract of the
  sampling designs and an Audio panel, where the audio folder (new
  `audio_dir` argument, listed into `recordings.csv`), the BirdNET
  results and the validation folder can be chosen with the system’s
  folder dialog. Folders given to
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md)
  are confirmed when the app opens, and
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md)
  can be called without arguments. The panel shows the recordings per
  site and night, coloured by the share of hours with predictions of the
  chosen species, with the number of predictions on hover.

- [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md):
  every field has a short help note; the threshold is marked
  “(required)” for `"random_detections"`. After each draw the Sampling
  tab checks that the recordings exist and, with *Audio folder*, finds
  moved recordings by file name and offers to use them. A cut that finds
  no audio says so, and a manifest without cut clips no longer stops the
  app from opening.

- [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md),
  Review tab: the spectrogram has a palette, the FFT window, the maximum
  frequency (12 kHz by default, also `max_freq`), brightness and
  contrast above it, uses 90% overlap, and a dashed line follows the
  audio. The clip number is shown above the spectrogram, and space now
  plays or pauses the clip (the right arrow moves to the next one).

- New argument `site_pattern` of
  [`list_recordings()`](https://provetelab.org/sheepdog/reference/list_recordings.md),
  [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md),
  [`extract_validation_clips()`](https://provetelab.org/sheepdog/reference/extract_validation_clips.md)
  and
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md)
  (also a field of the Audio panel): a regular expression with one
  capture group that takes the site from the file name, for recordings
  or tables of several sites in one folder.

- [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md):
  the moved-recording check of the Sampling tab reuses the list of the
  audio folder made by the Audio panel instead of scanning the folder
  again at each draw, and the folder dialog also works on Linux (through
  ‘tcltk’, when there is a display).

- The review-app article describes the Intro tab, the Audio panel and
  its recording summary, `site_pattern` and the spectrogram controls,
  and gives the new default of `max_freq` (12 kHz).

- [`post_validation()`](https://provetelab.org/sheepdog/reference/post_validation.md)
  reads the verdicts of the review app: with `verdicts_file` (and
  optionally `reviewer`) it takes the verdicts from
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md)
  instead of the review folders, combines clips reviewed by more than
  one reviewer with
  [`consensus_verdicts()`](https://provetelab.org/sheepdog/reference/consensus_verdicts.md)
  and writes the same outputs. `review_dir` is then optional and only
  fills `reviewed_path`.

- [`precision_by_bin()`](https://provetelab.org/sheepdog/reference/precision_by_bin.md)
  adds `precision_weighted` and
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  adds `precision_weighted_at_threshold` when the reviewed clips carry
  `inclusion_prob` (`"random_detections"`): the precision weighted by
  `1 / inclusion_prob`, which estimates the precision among all the
  predictions rather than among the reviewed clips. The thresholds are
  still chosen from the unweighted precision, and tables without
  `inclusion_prob` are unchanged.

- [`app_verdicts()`](https://provetelab.org/sheepdog/reference/app_verdicts.md)
  reports how many clips a reviewer marked more than once and how many
  of them changed verdict (the last verdict counts).

- New
  [`list_recordings()`](https://provetelab.org/sheepdog/reference/list_recordings.md):
  builds the list of all recordings (`site`, `source_audio`) from the
  audio folders, including those without any prediction, for
  `recordings` in
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md),
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  and
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md).
  The site is the first folder below the root; `remap_from`/`remap_to`
  rewrite the prefix to match `Begin Path`, and `predictions` checks
  that the audio files of the predictions are in the list. It can write
  `recordings.csv`
  ([\#81](https://github.com/diogoprov/sheepdog/issues/81)).

- New article, “Organising the data”: the folder layout sheepdog
  expects, file names, the paths written by BirdNET and the list of
  recordings.

- New
  [`calibrated_thresholds()`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md):
  confidence thresholds per site and species from the calibration model
  of stage 2
  ([`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)),
  following Wood & Kahl (2024), instead of from the reviewed clips of
  each cell alone as in
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md).
  `rule = "probability"` gives the lowest score at which P(TP) reaches
  the target; `rule = "precision"` the lowest score at which the
  expected precision of the detections kept, from
  [`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md),
  reaches it. With a `brms` model, a conservative threshold from the
  lower quantile of the posterior is added. The calibration vignette has
  a new section. The default target, 0.95, is the `p_min` of
  [`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md)
  and
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md).

- [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  writes `thresholds.csv` and returns `thresholds`: the
  [`calibrated_thresholds()`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md)
  of each site x species with `rule = "probability"` and
  `target = p_min`, the score equivalent of the cut on P(TP) used for
  the detection histories.

- The sampling-designs vignette opens with a figure that matches each
  design to the question it answers, and the calibration vignette has a
  guide to choosing a confidence threshold.

- [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md)
  also reads the per-audio selection tables that the BirdNET GUI writes
  by default (`<audio>.BirdNET.selection.table.txt`, new argument
  `per_audio_pattern`), besides the combined table of each site
  (`BirdNET_SelectionTable.txt`, written when “Combine selection tables”
  is checked). The per-audio tables of a folder are stacked and the
  `Selection` column is renumbered, which gives the same result as the
  combined table.
  [`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md),
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  and
  [`extract_validation_clips()`](https://provetelab.org/sheepdog/reference/extract_validation_clips.md)
  accept them too: in `tables` and `prediction_tables`, give the folder
  of a site instead of the path of its combined table. The vignettes say
  where each format comes from.

- `export_occupancy_data(species = )` now filters by the species asked
  for. The argument was masked by the `species` column of the
  predictions, so any value left no prediction and stopped the export.
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  uses the same filter and is protected the same way.

- [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  gains `min_verified` (default 10) and warns about species with
  predictions but fewer reviewed detection clips, or without any
  positive or any negative clip: their false-positive rates will rest on
  the other species or on the prior. A simulation in
  `dev/verification-by-species/` shows that no sampling design of
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  gives a truly rare species enough reviewed clips.

- New fixture of the data contract,
  `tests/testthat/fixtures/export-1.3-ms` (built by
  `data-raw/make_export_fixture_ms.R`), shared with crywolf for its
  multi-species model: three species of the example data, one of them
  rare (detected at two sites, 15 reviewed clips per site), with a
  calibration on temperature and species and site x species effects. The
  contract tests check that every table and the occasion versions keep
  their keys by species, and that crywolf reads each species with the
  versions of the export.

- `dev/roadmap-integration.md`: CRAN submissions of sheepdog 3.3.2 and
  crywolf 2.1.0, and steps 5 to 7 of
  [`crywolf::fp_occu_dyn()`](https://provetelab.org/crywolf/reference/fp_occu_dyn.html).

- `dev/roadmap-integration.md`: step 8 of
  [`crywolf::fp_occu_dyn()`](https://provetelab.org/crywolf/reference/fp_occu_dyn.html)
  (blocked cross-validation on the Curiango data) and the multi-species
  model (phase 5) moved ahead of phase 2, with the sheepdog side of it:
  a multi-species fixture of the data contract and a check of
  verification per species.

## sheepdog 3.3.3

Resubmission to CRAN, answering the review of 3.3.2. The installed code
is the same as 3.3.2.

- DESCRIPTION cites the methods the package implements: the
  multiple-method (Miller et al. 2011) and observation-confirmation
  (Chambert et al. 2015) designs and the conversion of confidence scores
  into probabilities (Wood & Kahl 2024).
- `Additional_repositories` lists only
  <https://diogoprov.r-universe.dev> (for crywolf, in Suggests); the
  repository of cmdstanr, which sheepdog does not use, is no longer
  declared.

## sheepdog 3.3.2

Submission candidate for CRAN, replacing 3.3.1 (never uploaded).

- [`occasion_draws()`](https://provetelab.org/sheepdog/reference/occasion_draws.md)
  reads `calibration_draws.parquet` without memory mapping, so the file
  is no longer locked on Windows after the call (it could not be removed
  or replaced, and a test failed on win-builder).

## sheepdog 3.3.1

Submission candidate for CRAN, replacing 3.3.0 (never uploaded). The
installed package is the same as 3.3.0, apart from the vignette below.

- [`vignette("crywolf-integration")`](https://provetelab.org/sheepdog/articles/crywolf-integration.md)
  cites the Curiango article as accepted, without its DOI, which the
  publisher has not yet registered (the link failed the URL check).

### Repository only

- Test coverage is uploaded to Codecov, with a badge in the README; the
  coverage checks are informational and never block a merge.
- `dev/benchmarks/curiango-export.R`: `CALIB_COVARIATE` adds a night
  covariate to the calibration (schema 1.3) and `ADAPT_DELTA` is passed
  to brms; `curiango-flow.R` reads such exports and takes `CLASSIFIERS`.
  On the Curiango, a calibration with night temperature restores the
  temperature effect on occupancy that the Monte Carlo path had lost
  with the custom classifier.
- `dev/benchmarks/`: `curiango-mc-stability.R` (choice of the number of
  versions M of the Monte Carlo propagation) and `curiango-fig4-mc.R`
  (the Monte Carlo path beside the threshold paths of the Curiango
  article); `curiango-flow.R` can save the draws of each fit
  (`DRAWS_DIR`).
- `inst/benchmarks/curiango-mc-stability.csv`: stability of the pooled
  Monte Carlo summaries of the Curiango by number of versions (M =
  2-50). Rule of thumb, from a pilot run: M = 100 x the largest
  between-fit share of the variance keeps the Monte Carlo error under
  10% of the posterior SD.

## sheepdog 3.3.0

This release adds the data contract with the crywolf package and the
Monte Carlo propagation of the calibration (phases 0 and 1 of the
integration), a local app to draw, review and export clips, and the
splits and checks for retraining BirdNET-Analyzer.

- Integration with crywolf:
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  (schema `sheepdog-occupancy` 1.1-1.3),
  [`occasion_draws()`](https://provetelab.org/sheepdog/reference/occasion_draws.md),
  [`calibration_ppc()`](https://provetelab.org/sheepdog/reference/calibration_ppc.md),
  [`covariate_bins()`](https://provetelab.org/sheepdog/reference/covariate_bins.md)
  and a contract test against crywolf.
- Review:
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md),
  [`app_verdicts()`](https://provetelab.org/sheepdog/reference/app_verdicts.md)
  and
  [`review_support()`](https://provetelab.org/sheepdog/reference/review_support.md).
- Retraining:
  [`build_training_set()`](https://provetelab.org/sheepdog/reference/build_training_set.md)
  with splits by night, a validation set by night, a cap per site x
  species and non-event negatives;
  [`training_nights()`](https://provetelab.org/sheepdog/reference/training_nights.md)
  and
  [`exclude_training_clips()`](https://provetelab.org/sheepdog/reference/exclude_training_clips.md)
  by recording or night.

### All changes

- [`build_training_set()`](https://provetelab.org/sheepdog/reference/build_training_set.md)
  gains `negatives_folder`: with a non-event class of BirdNET-Analyzer
  (e.g. `"Noise"`), every negative goes to that folder, named
  `<species>-<site>-<clip_file>`, instead of a `-<species_code>` folder.
  In BirdNET-Analyzer 2.4.0 those folders get the label -1, which makes
  the loss unbounded and inflates the validation AUPRC (BirdNET-Analyzer
  issue 1033); the documentation recommends `"Noise"` until this is
  fixed. `NULL`, the default, keeps the previous layout.
- [`build_training_set()`](https://provetelab.org/sheepdog/reference/build_training_set.md)
  gains `val_prop` and `val_seed`: a validation set by night, drawn from
  the training nights left after the test draw and the cap, never from
  `exclude_from_test`, written to `val/` to be passed as `--test_data`.
  It gives the same split as a second call on the training rows (checked
  on the DiverSons M3 training set: 288 nights and 824 clips). The
  checks gain `val_nights_in_train` and `val_nights_excluded`.
- [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md)
  gains the Sampling and Export tabs, opened with `selection_dir` and
  `output_dir`. Sampling is a form for the design of
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md):
  *Draw* shows the clips per site and species and their inclusion
  probabilities, and warns that `"top"` clips do not estimate the
  false-positive rate; *Cut clips* calls
  [`cut_clips()`](https://provetelab.org/sheepdog/reference/cut_clips.md)
  (or simulates it) and writes `clip_manifest.csv`,
  `extraction_info.csv` and `clips/`, and the new clips go straight to
  the Review tab. Export calls
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  with the verdicts of the app (combined by
  [`consensus_verdicts()`](https://provetelab.org/sheepdog/reference/consensus_verdicts.md)
  across reviewers) and shows the summary of `schema.json`. New
  arguments `recordings` and `classifier`;
  `run_app(manifest, clips_dir)` works as before.
- New
  [`run_app()`](https://provetelab.org/sheepdog/reference/run_app.md): a
  local ‘shiny’ app to review the clips one at a time, with spectrogram,
  player, the data of each clip and keyboard shortcuts (`p`, `n`, `u`,
  arrows); `max_freq` limits the spectrogram band. Each verdict
  (`"positive"`, `"negative"` or `"uncertain"`) is appended at once to a
  CSV file, so an interrupted review resumes where it stopped; with a
  manifest from
  [`assign_reviewers()`](https://provetelab.org/sheepdog/reference/assign_reviewers.md),
  each reviewer sees only their clips. New
  [`app_verdicts()`](https://provetelab.org/sheepdog/reference/app_verdicts.md)
  turns that file into the table of
  [`classify_review()`](https://provetelab.org/sheepdog/reference/classify_review.md),
  so the rest of stage 1, the agreement between reviewers and the
  calibration work unchanged. New article “Sampling, reviewing and
  exporting in the sheepdog app”. ‘shiny’ joins Suggests.
- [`exclude_training_clips()`](https://provetelab.org/sheepdog/reference/exclude_training_clips.md)
  with a table of
  [`training_nights()`](https://provetelab.org/sheepdog/reference/training_nights.md)
  and `level = "recording"` reads `source_audio` with the pattern given
  to
  [`training_nights()`](https://provetelab.org/sheepdog/reference/training_nights.md)
  (kept in the attribute `"pattern"` of its table), or with the new
  argument `pattern`, instead of always the default pattern; it warns
  when no `source_audio` matches, instead of excluding nothing in
  silence.
- [`build_training_set()`](https://provetelab.org/sheepdog/reference/build_training_set.md)
  gains `split`: `"site"` (the previous behaviour, with `test_sites`),
  `"night"` (a proportion `test_prop` of the nights of each site goes to
  the test set, for all species together), `"site_species_night"`
  (nights drawn within site x species, as in the 2.x DiverSons scripts;
  warns, since a night can then be in both sets) and `"none"`. The draws
  use `seed` and leave the global random number generator as it was. New
  arguments: `max_per_site_species` (cap on the positive training clips
  of a site x species, taken from the nights in turn),
  `exclude_from_test` (nights that must stay out of the test set),
  `copy = FALSE` (write only `training_set.csv`), `remap_from` /
  `remap_to` and `strict`. The result gains `night` and the attribute
  `"checks"`: test nights with training clips, test nights in
  `exclude_from_test` and test clips overlapping training clips. On the
  DiverSons M3 data, the result is identical clip by clip to the
  reference script for `split = "night"` and `"site_species_night"`.
- New
  [`training_nights()`](https://provetelab.org/sheepdog/reference/training_nights.md):
  site, recording and night from the names of training clips (a
  configurable regular expression, folders listed recursively,
  `site_map`, `night_cutoff`), for `exclude_from_test` and
  [`exclude_training_clips()`](https://provetelab.org/sheepdog/reference/exclude_training_clips.md).
- [`exclude_training_clips()`](https://provetelab.org/sheepdog/reference/exclude_training_clips.md)
  gains `level` (`"clip"`, the previous behaviour, `"recording"` or
  `"night"`) and `any_species`, and takes the table of
  [`training_nights()`](https://provetelab.org/sheepdog/reference/training_nights.md).
- The README figures are redrawn (`data-raw/diagram_pipeline.R`,
  `data-raw/diagram_extraction.R`): the pipeline shows the reviewers,
  the model selection by log-loss, the Bayesian calibration and its
  checks,
  [`review_support()`](https://provetelab.org/sheepdog/reference/review_support.md),
  [`cell_status()`](https://provetelab.org/sheepdog/reference/cell_status.md),
  [`community_matrices_draws()`](https://provetelab.org/sheepdog/reference/community_matrices_draws.md)
  and the occupancy branch
  ([`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  \>
  [`occasion_draws()`](https://provetelab.org/sheepdog/reference/occasion_draws.md)
  \> crywolf); the extraction flow shows the strata of
  `"random_detections"` and
  [`covariate_bins()`](https://provetelab.org/sheepdog/reference/covariate_bins.md).
  The README function table lists
  [`covariate_bins()`](https://provetelab.org/sheepdog/reference/covariate_bins.md),
  [`review_support()`](https://provetelab.org/sheepdog/reference/review_support.md),
  [`calibration_ppc()`](https://provetelab.org/sheepdog/reference/calibration_ppc.md),
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  and
  [`occasion_draws()`](https://provetelab.org/sheepdog/reference/occasion_draws.md).
- The contract test reads the fixture `export-1.3` in crywolf as well
  (with crywolf \>= 2.1.0.9000): `fp_draws_data()` returns the versions
  of `occasion_draws.parquet` and refuses a different seed.
- New
  [`review_support()`](https://provetelab.org/sheepdog/reference/review_support.md):
  for each site x species cell, the reviewed clips at high scores, their
  precision, the high-score detections not yet reviewed, the threshold
  of
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  and a diagnosis (`"reached"`, `"exhausted"`, `"unreliable"`,
  `"review more"`, `"not reviewed"`). It replaces the code of the
  `support` table of
  [`vignette("validation-effort")`](https://provetelab.org/sheepdog/articles/validation-effort.md)
  and gives the same result. With `by` and `covariates` (e.g. from
  [`covariate_bins()`](https://provetelab.org/sheepdog/reference/covariate_bins.md)),
  the diagnosis is repeated within the bins of an environmental gradient
  or acoustic index, counting the unreviewed detections by bin too.
- [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  exports a calibration on continuous covariates of the occasion
  (`tp ~ logit_conf + temp_z`), schema `sheepdog-occupancy` 1.3: P(TP)
  is computed for each prediction, the versions of the detections are
  drawn in the export and written to `occasion_draws.parquet`, and
  `calibration_draws.parquet` is not written. `schema.json` records the
  covariates (`calibration$covariates`), their range in the calibration
  data and their standardisation (`covariate_scaling`). New arguments
  `n_versions`, `rule`, `p_min` and `covariate_scaling`; without
  covariates, `n_versions` calls
  [`occasion_draws()`](https://provetelab.org/sheepdog/reference/occasion_draws.md)
  on the folder (schema 1.2).
  [`occasion_draws()`](https://provetelab.org/sheepdog/reference/occasion_draws.md)
  refuses a folder of schema 1.3, which has no grid. New fixture
  `tests/testthat/fixtures/export-1.3`, checked by the contract test.
  Agreed with crywolf (`dev/proposal-calibration-covariates.md` there),
  which will read version 1.3 later.
- [`calibration_prior()`](https://provetelab.org/sheepdog/reference/calibration_prior.md)
  gives other population-level terms, such as a continuous covariate, a
  `normal(0, 1)` prior; the slope of `logit_conf` then keeps
  `normal(1, 1)` without the truncation at 0, since ‘brms’ cannot bound
  a single coefficient.
- New
  [`covariate_bins()`](https://provetelab.org/sheepdog/reference/covariate_bins.md)
  cuts a covariate of the occasions (an environmental gradient, such as
  the temperature of the night, or an acoustic index of the recording or
  minute) into bins, by default quantiles within each site.
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  gains `covariates`, so that the `"random_detections"` draw can be
  stratified by those bins (`strata = "temp_bin"`) with exact inclusion
  probabilities, and a message recalls that a stratum related to the
  verdict should enter the calibration.
  [`precision_by_bin()`](https://provetelab.org/sheepdog/reference/precision_by_bin.md),
  [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  and
  [`cell_status()`](https://provetelab.org/sheepdog/reference/cell_status.md)
  gain `by`, to check each site x species cell within the bins.
  [`vignette("validation-effort")`](https://provetelab.org/sheepdog/articles/validation-effort.md)
  has a new section, “Stage 1 along a gradient”, with both examples and
  their caveats.
- `man/sheepdog-package.Rd` lists the three authors (it was not
  regenerated when `Authors@R` changed).
- [`vignette("crywolf-integration")`](https://provetelab.org/sheepdog/articles/crywolf-integration.md):
  the Curiango data come from seven recorders, not four, and the
  calibration model is chosen among three candidates, not two.
- Larissa S. M. Sugai and Liliana Piatti, who designed the validation
  protocol, are now listed as authors (`Authors@R` and `CITATION.cff`).
- New
  [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  writes, in one folder, the data of an occupancy model with false
  positives (schema `sheepdog-occupancy`, version 1): every occasion,
  with or without predictions (`occasions.csv`), the predictions above
  `min_confidence` (`detections.csv`) and their highest score per
  occasion x species (`scores.csv`), the reviewed clips with their
  design and inclusion probability (`validation.csv`), the recordings
  annotated by ear (`recordings_verified.csv`), the site covariates
  (`sites.csv`) and, with a model fitted with `engine = "brms"`,
  posterior draws of P(TP) on a grid of scores
  (`calibration_draws.parquet`). `schema.json` records the version of
  the schema and the settings of the export.
  [`vignette("crywolf-integration")`](https://provetelab.org/sheepdog/articles/crywolf-integration.md)
  documents every column.
- ‘jsonlite’ is imported and ‘arrow’ is suggested, for the export.
- [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  drops predictions that repeat the site, recording, offset and species
  of another (e.g. a selection table read twice), with a warning, and
  warns when most occasion x species with several predictions share a
  single score, a sign that one score per occasion was copied to several
  rows.
- [`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
  writes version 1.1 of the `sheepdog-occupancy` schema, which only adds
  to version 1: `occasion_covariates` appends covariates of the
  occasions (matched by `occasion_id` or by recording) to
  `occasions.csv`, and `calibration_keys` exports a calibration that
  depends on a property of the occasion, such as the month
  (`tp ~ logit_conf + (1 | month)`): each key becomes a text column of
  `occasions.csv` and of `calibration_draws.parquet`, which covers every
  level found among the occasions (levels absent from the calibration
  data are drawn as new levels). `schema.json` lists them in
  `occasion_covariates` and `calibration$keys`. A small export of the
  example data in this schema, made by `data-raw/make_export_fixture.R`,
  is shared with crywolf as a test fixture.
- New
  [`occasion_draws()`](https://provetelab.org/sheepdog/reference/occasion_draws.md)
  turns an export with calibration draws into one version of the
  detection data per posterior draw: in each draw an occasion is a
  detection when at least one of its predictions is judged true, either
  at random with its probability of being true (`"sample"`) or above
  `p_min` (`"threshold"`). It writes `occasion_draws.parquet` in the
  export (schema version 1.2), so that any occupancy software can
  propagate the uncertainty of the calibration. The random numbers
  follow those of
  [`crywolf::fp_draws_data()`](https://provetelab.org/crywolf/reference/fp_draws_data.html),
  and a test checks that both give the same detections;
  `tests/testthat/fixtures/export-1.2/` holds the shared case.
- [`vignette("crywolf-integration")`](https://provetelab.org/sheepdog/articles/crywolf-integration.md)
  runs the whole flow on the Curiango data (one-minute recordings, two
  classifiers): export, posterior predictive check of the calibration,
  [`occasion_draws()`](https://provetelab.org/sheepdog/reference/occasion_draws.md)
  and the Monte Carlo propagation in crywolf (`fp_draws_data()`,
  `fp_occu_mc()`), with results cached in
  `inst/benchmarks/curiango-flow-*.csv`.
- A contract test (`tests/testthat/test-contract.R`, the counterpart of
  crywolf’s `test-read_sheepdog.R`) checks that exports follow the
  schema documented in
  [`vignette("crywolf-integration")`](https://provetelab.org/sheepdog/articles/crywolf-integration.md):
  the fields of `schema.json` and the row counts it declares, the
  columns and keys of every table, `scores.csv` against
  `detections.csv`, calibration keys as text covering every level of the
  occasions, and the layout of `occasion_draws.parquet`. With crywolf
  installed, it also checks that crywolf reads each export and the
  stored occasion draws.
- New
  [`calibration_ppc()`](https://provetelab.org/sheepdog/reference/calibration_ppc.md)
  checks a Bayesian calibration model against the reviewed clips: the
  observed share of true positives against its posterior predictive
  distribution, overall and by score bin, site, species and any column
  of the validation data (e.g. month), with a mid-p Bayesian p-value.
  [`plot_calibration_ppc()`](https://provetelab.org/sheepdog/reference/plot_calibration_ppc.md)
  draws one check.
- [`vignette("sampling-designs")`](https://provetelab.org/sheepdog/articles/sampling-designs.md)
  gains a section on recorders that run the classifier on the device and
  discard the audio: keep a probability sample of the raw audio, drawn
  without looking at the scores, so that the calibration and the
  false-positive rate can still be estimated.
- The v1.2.0 reproduction test compares the `auc_sd` column of the
  effort curve with a relative tolerance of 1e-2 (1e-3 elsewhere): with
  lme4 2.1-0 this standard deviation over three small fits moves by
  about 0.4%.

## sheepdog 3.2.1

- Added fast tests for posterior matrix uncertainty, training
  provenance, overlap boundaries, missing clips and degenerate reviewer
  agreement.
- Corrected the minimum dplyr version for join relationship checks.
- Fixed the performance article index and replaced an unresolved
  manuscript DOI link with the validated Zenodo data citation.
- Declared the repositories needed by the optional crywolf integration
  in `Additional_repositories` for CRAN checks.

## sheepdog 3.2.0

- `calibration_models(single_species = TRUE)` provides global and site-
  effect candidates for one species, including an optional uncorrelated
  site-slope model.
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  and
  [`compare_calibration_models()`](https://provetelab.org/sheepdog/reference/compare_calibration_models.md)
  automatically choose candidates from the observed species and sites;
  explicit model lists still override automatic selection in the latter.
  The multispecies candidate family and its ordering are unchanged.
- New performance vignette summarises the Curiango benchmark, regression
  checks and a reproducible multispecies simulation with held-out
  nights.

## sheepdog 3.1.0

- [`cell_status()`](https://provetelab.org/sheepdog/reference/cell_status.md)
  includes both observed score endpoints in its grid and never
  extrapolates below the reviewed minimum. Crossings between 0.99 and
  the reviewed maximum are no longer missed.
- New
  [`calibration_folds()`](https://provetelab.org/sheepdog/reference/calibration_folds.md)
  exposes reproducible fold assignments.
  [`compare_calibration_models()`](https://provetelab.org/sheepdog/reference/compare_calibration_models.md)
  and
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  accept `fold_group`, e.g. `"source_audio"` or `"night"`, to keep
  groups intact across species within a site. The default clip
  assignment is unchanged.
- `read_validations(keep = )` optionally retains grouping metadata;
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  requests it automatically and saves grouped assignments in
  `calibration_folds.csv`. Missing IDs and insufficient groups raise
  clear errors. Single-verdict test folds retain probability scores and
  have missing AUC without counting as failed fits.

## sheepdog 3.0.0

### Breaking changes

- [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  and
  [`select_calibration_model()`](https://provetelab.org/sheepdog/reference/select_calibration_model.md)
  now default to `"one_se_logloss"`: choose the simplest candidate
  within one standard error of the lowest cross-validated log-loss,
  excluding candidates singular in most folds unless all are singular
  (with a warning). Supply `select = "best_auc"` (or `rule = "best_auc"`
  in the selector) to retain the 2.x selection. The comparison table
  still reports all metrics and is ordered by AUC; its first row is not
  necessarily the selected model. See the migration guide for a
  reproducible example.

### Documentation and infrastructure

- Added the 2.x to 3.0.0 migration guide.
- CI measures test coverage with `covr` and uploads an HTML report and
  Cobertura XML as workflow artifacts, without a third-party token.

### Documentation

- New article “Reviewing clips in the BirdNET GUI” (site only): the
  review in the Review tab of the BirdNET-Analyzer GUI, from the folder
  of clips to the `Positive` and `Negative` folders read by
  [`classify_review()`](https://provetelab.org/sheepdog/reference/classify_review.md),
  with screenshots in English and Portuguese (where the result folders
  are `positivo` and `negativo`), the regression panel of the GUI
  compared with the calibration of stage 2, and the review with several
  reviewers.

### Sampling

- `select_clips(strata = )` gains the presets `"hour"` (pooling the
  nights), `"week"` (ISO week of the night) and `"month"`, and accepts a
  character vector of column names for strata defined by the user, e.g.
  `c("month", "moon")` with a column added to the detections before the
  call. `site` and `species_code` are always added to the strata,
  columns that depend on the score (`confidence`, `rank`) are refused,
  and every stratum column must be constant within an occasion.

### Calibration

- [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  (and
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md))
  passes on the messages of
  [`lme4::glmer()`](https://rdrr.io/pkg/lme4/man/glmer.html), prefixed
  by `lme4:`, instead of hiding them; the message on singular fits is
  not repeated, since it already becomes a warning. Every message of the
  fit is kept in the attribute `sheepdog_messages` of the model, and
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  appends them to `calibration_model.txt`. The fits of the
  cross-validation folds and of the effort curve stay quiet.

## sheepdog 2.2.0

### Calibration

- [`compare_calibration_models()`](https://provetelab.org/sheepdog/reference/compare_calibration_models.md)
  also scores the predicted probabilities on the held-out folds:
  log-loss and Brier score (proper scoring rules), calibration intercept
  and slope, the share of singular fold fits (`prop_singular`) and the
  position of each model (`complexity`).
- New
  [`select_calibration_model()`](https://provetelab.org/sheepdog/reference/select_calibration_model.md),
  with the rules `"best_auc"` (the rule of 2.x) and `"one_se_logloss"`
  (the simplest model within one standard error of the lowest log-loss,
  leaving out singular fits).
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  takes the rule in `select`; the default stays `"best_auc"` until
  3.0.0, when it becomes `"one_se_logloss"`.
- `calibration_models(uncorrelated = TRUE)` adds
  `m5_species_x_site_uncorrelated`, the m4 structure without the
  correlation between the species intercepts and slopes, which avoids
  the singular fits of m4;
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  takes it with `uncorrelated = TRUE`.

### Bayesian calibration

- [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  gains `engine = "brms"`: the model is fitted with ‘brms’ (Bernoulli,
  logit link). The prior must be given explicitly. Convergence
  diagnostics run after the fit and warn when R-hat, the effective
  sample sizes or the divergent transitions fail the usual limits.
- New
  [`calibration_prior()`](https://provetelab.org/sheepdog/reference/calibration_prior.md):
  a weakly informative example prior centred on an already calibrated
  score (slope 1, intercept at the mean logit score), with the slope
  truncated at 0, `exponential(1)` on the standard deviations and
  `lkj(2)` on the correlations; only the classes present in the formula
  are returned.
- New
  [`prior_predictive_calibration()`](https://provetelab.org/sheepdog/reference/prior_predictive_calibration.md)
  and
  [`plot_calibration_draws()`](https://provetelab.org/sheepdog/reference/plot_calibration_draws.md)
  for prior predictive checks and for the uncertainty of the fitted
  curve;
  [`calibration_diagnostics()`](https://provetelab.org/sheepdog/reference/calibration_diagnostics.md);
  [`calibration_sensitivity()`](https://provetelab.org/sheepdog/reference/calibration_sensitivity.md),
  a power-scaling sensitivity analysis with ‘priorsense’.
- [`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md)
  with a ‘brms’ model computes the posterior on a grid of scores per
  site x species and returns `p_tp` (posterior mean), `p_tp_lower` and
  `pr_reliable` (posterior probability that P(TP) \>= `p_min`).
- [`detection_history()`](https://provetelab.org/sheepdog/reference/detection_history.md)
  gains `rule = c("mean", "probability")` and `prob_min`: a detection is
  reliable when its posterior mean reaches `p_min`, or when
  `pr_reliable` reaches `prob_min`.
- New
  [`history_draws()`](https://provetelab.org/sheepdog/reference/history_draws.md)
  and
  [`community_matrices_draws()`](https://provetelab.org/sheepdog/reference/community_matrices_draws.md):
  the detection histories and the community matrices over posterior
  draws, with the posterior mean and an interval for each cell.
- [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  gains `engine`, `prior` (a prior or a function of the selected
  formula, such as `calibration_prior`), `brms_args`, `rule` and
  `prob_min`; with ‘brms’ it also writes `calibration_diagnostics.csv`.
- New
  [`vignette("bayesian-calibration")`](https://provetelab.org/sheepdog/articles/bayesian-calibration.md),
  precomputed.
- ‘brms’, ‘posterior’ and ‘priorsense’ are suggested packages.

### Sampling

- [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  gains `strata` (`"night_hour"`, the rule of 2.0.0, `"night"` or
  `"site_species"`) for the occasion draw of `"random_detections"`. With
  one recording per hour, the default stratum holds a single occasion
  and draws nothing; a coarser stratum makes the draw random. A coarser
  stratum combined with `balance_by_hour = TRUE` under a target or limit
  warns that `inclusion_prob` is conditional on the first draw.
- [`extract_validation_clips()`](https://provetelab.org/sheepdog/reference/extract_validation_clips.md)
  writes `extraction_info.csv` with the provenance of the run (date,
  versions of sheepdog and R, folder of the tables, the new `classifier`
  label and every argument of
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)).
- The message on predictions dropped by `min_confidence` is no longer
  printed when none is dropped.

### Review and retraining

- New
  [`read_validation_tables()`](https://provetelab.org/sheepdog/reference/read_validation_tables.md):
  stacks the `validation_by_clip.csv` tables of several sites or rounds
  with every column and verdict (unlike
  [`read_validations()`](https://provetelab.org/sheepdog/reference/read_validations.md),
  which keeps only what the calibration needs).
- New
  [`build_training_set()`](https://provetelab.org/sheepdog/reference/build_training_set.md):
  copies the reviewed clips into the training layout of BirdNET-Analyzer
  (positives in `<species_code>/`, negatives in `-<species_code>/`),
  with the sites in `test_sites` in a separate `test` folder for
  `--test_data`; writes `training_set.csv` and warns about classes with
  fewer positive files than `min_files`.
- New
  [`exclude_training_clips()`](https://provetelab.org/sheepdog/reference/exclude_training_clips.md):
  drops from a manifest the clips that overlap a clip used in training
  (same species and recording).
- [`vignette("retraining")`](https://provetelab.org/sheepdog/articles/retraining.md)
  uses the new functions.

### Community matrices

- New
  [`cell_status()`](https://provetelab.org/sheepdog/reference/cell_status.md):
  classifies each site x species cell of the calibration as `"reliable"`
  (the calibrated curve reaches `p_min` within the reviewed scores, with
  at least `min_n` clips), `"probably_absent"` (no true positive among
  the reviewed clips) or `"unreliable"`, separating the absence of a
  species from a calibration that fails.
- New
  [`suggest_core_species()`](https://provetelab.org/sheepdog/reference/suggest_core_species.md):
  the species with no unreliable cell.
- [`community_matrices()`](https://provetelab.org/sheepdog/reference/community_matrices.md)
  gains `drop_empty` (drop the site x month rows without any core
  species) and returns `trials`, the matrix of nights recorded with the
  dimensions of the species counts, for the `Ntrials` of a binomial
  model such as
  [`gllvm::gllvm()`](https://jenniniku.github.io/gllvm/reference/gllvm.html).
- [`vignette("community-matrices")`](https://provetelab.org/sheepdog/articles/community-matrices.md)
  uses the new functions.

### Several reviewers

- New
  [`assign_reviewers()`](https://provetelab.org/sheepdog/reference/assign_reviewers.md):
  splits the clips of a manifest among reviewers, balanced within
  species, with a fraction (`overlap`) given to a second reviewer.
- New
  [`split_by_reviewer()`](https://provetelab.org/sheepdog/reference/split_by_reviewer.md):
  copies each reviewer’s clips to their own folder tree for the BirdNET
  GUI.
- New
  [`reviewer_agreement()`](https://provetelab.org/sheepdog/reference/reviewer_agreement.md):
  agreement and kappa per species on the clips reviewed more than once
  (Cohen’s kappa for two reviewers, Fleiss’ kappa otherwise).
- New
  [`consensus_verdicts()`](https://provetelab.org/sheepdog/reference/consensus_verdicts.md):
  one verdict per clip; conflicting clips get `verdict = "disagreement"`
  and are left out of precision and calibration.

## sheepdog 2.1.0

### Bug fixes

- [`classify_review()`](https://provetelab.org/sheepdog/reference/classify_review.md)
  classified the clips wrongly on Windows when `review_dir` had
  backslashes (e.g. `E:\validation\clips`): the name of the review
  folder entered the search for the verdict, so a folder named after a
  verdict marked every clip with it.

### Warnings and diagnostics

- [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)
  warns when the fitted GLMM is singular (a variance estimated at zero
  or a correlation at +-1);
  [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md)
  passes the warning on.
- [`compare_calibration_models()`](https://provetelab.org/sheepdog/reference/compare_calibration_models.md)
  warns about, and counts in the new column `n_failed`, the folds whose
  fit failed; before, they were silently left out of the mean AUC.
- [`calibration_effort()`](https://provetelab.org/sheepdog/reference/calibration_effort.md)
  warns when `n_train` exceeds the smallest site x species cell minus
  five, and returns `n_train_mean`, `n_test_mean` and `n_failed`.
- The documentation of
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
  explains that `target_total` gives rare species higher inclusion
  probabilities (weight pooled estimates by `1 / inclusion_prob`) and
  that the default `recording_fraction = 0.01` draws one recording per
  site in small projects.

### Documentation

- New articles, run on a simulated example data set:
  [`vignette("sheepdog")`](https://provetelab.org/sheepdog/articles/sheepdog.md)
  (Get started),
  [`vignette("sampling-designs")`](https://provetelab.org/sheepdog/articles/sampling-designs.md),
  [`vignette("validation-effort")`](https://provetelab.org/sheepdog/articles/validation-effort.md),
  [`vignette("calibration")`](https://provetelab.org/sheepdog/articles/calibration.md),
  [`vignette("community-matrices")`](https://provetelab.org/sheepdog/articles/community-matrices.md)
  and
  [`vignette("retraining")`](https://provetelab.org/sheepdog/articles/retraining.md)
  (training folders for BirdNET-Analyzer from the reviewed clips).
- The example data set (4 sites x 8 species x 6 months; selection
  tables, the list of recordings, reviewed clips and a calibrated
  nightly history) ships in
  `system.file("extdata", "example", package = "sheepdog")`;
  `data-raw/make_example_data.R` generates it.
- [`plot_precision()`](https://provetelab.org/sheepdog/reference/plot_precision.md)
  draws one line per site when the table has several sites; before, the
  lines of different sites were joined in the same panel (also in the
  `precision_by_bin.png` of
  [`post_validation()`](https://provetelab.org/sheepdog/reference/post_validation.md)).
- [`vignette("community-matrices")`](https://provetelab.org/sheepdog/articles/community-matrices.md)
  uses a PCoA on square-root Bray-Curtis
  ([`ape::pcoa()`](https://rdrr.io/pkg/ape/man/pcoa.html)) and a
  binomial GLLVM (‘gllvm’) for a model-based ordination and a test of
  the season effect; ‘ape’, ‘gllvm’ and ‘vegan’ are suggested packages,
  used only there.
- The vignette `crywolf-contract` is now `crywolf-integration`
  (“Integration with crywolf”).
- The repository was renamed to `diogoprov/sheepdog`; the package site
  is <https://provetelab.org/sheepdog/>.
- The package can be installed from r-universe
  (`install.packages("sheepdog", repos = c("https://diogoprov.r-universe.dev", "https://cloud.r-project.org"))`),
  with binaries for Windows, macOS and Linux.

### Tests

- The comparisons with the v1.2.0 outputs tolerate floating-point
  differences between platforms (relative tolerance 1e-3 for the
  calibration outputs, 1e-8 for the others); R CMD check runs on macOS,
  Windows and Ubuntu in GitHub Actions.

## sheepdog 2.0.0

The four scripts of birdnet-validation-sampler v1.2.0 become the R
package **sheepdog**. With the same settings and seed, the package
writes the same tables as v1.2.0, after the renaming below; the test
suite checks this against outputs of the v1.2.0 scripts on simulated
data. The scripts are preserved in the `v1.2.0` tag.

### From scripts to functions

| v1.2.0 script | sheepdog |
|----|----|
| `extrair_clipes_validacao.R` | [`extract_validation_clips()`](https://provetelab.org/sheepdog/reference/extract_validation_clips.md); steps [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md), [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md), [`cut_clips()`](https://provetelab.org/sheepdog/reference/cut_clips.md), [`pack_clips()`](https://provetelab.org/sheepdog/reference/pack_clips.md) |
| `pos_validacao.R` | [`post_validation()`](https://provetelab.org/sheepdog/reference/post_validation.md); steps [`classify_review()`](https://provetelab.org/sheepdog/reference/classify_review.md), [`precision_by_bin()`](https://provetelab.org/sheepdog/reference/precision_by_bin.md), [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md), [`nightly_presence()`](https://provetelab.org/sheepdog/reference/nightly_presence.md), [`retraining_clips()`](https://provetelab.org/sheepdog/reference/retraining_clips.md), [`plot_precision()`](https://provetelab.org/sheepdog/reference/plot_precision.md) |
| `calibracao.R` | [`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md); steps [`read_validations()`](https://provetelab.org/sheepdog/reference/read_validations.md), [`calibration_models()`](https://provetelab.org/sheepdog/reference/calibration_models.md), [`compare_calibration_models()`](https://provetelab.org/sheepdog/reference/compare_calibration_models.md), [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md), [`calibration_effort()`](https://provetelab.org/sheepdog/reference/calibration_effort.md), [`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md), [`detection_history()`](https://provetelab.org/sheepdog/reference/detection_history.md), [`summarise_history()`](https://provetelab.org/sheepdog/reference/summarise_history.md), [`plot_calibration()`](https://provetelab.org/sheepdog/reference/plot_calibration.md) |
| `gerar_matrizes_comunidade.R` | [`build_community_matrices()`](https://provetelab.org/sheepdog/reference/build_community_matrices.md); step [`community_matrices()`](https://provetelab.org/sheepdog/reference/community_matrices.md) |

[`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
is a pure function: it returns the clip manifest without reading or
writing audio.

### Settings become arguments

Defaults are those of the `config` blocks, except project paths and
project-specific lists, which are now required arguments (or `NULL`).

| v1.2.0 `config` | argument |
|----|----|
| `dir_dados`, `padrao_tabela` | `data_dir`, `table_pattern` |
| `dir_saida` | `output_dir` |
| `modo_amostragem` | `sampling_mode` |
| `unidade_ocasiao` (`"arquivo"`, `"minuto"`) | `occasion_unit` (`"file"`, `"minute"`) |
| `limiar` | `threshold` |
| `n_top` | `n_top` |
| `fracao_gravacoes`, `n_gravacoes_por_local` | `recording_fraction`, `n_recordings_per_site` |
| `tabela_gravacoes`, `padrao_audio`, `duracao_gravacao` | `recordings`, `audio_pattern`, `recording_duration` |
| `conf_minima` | `min_confidence` |
| `locais`, `especies` | `sites`, `species` |
| `data_inicio`, `data_fim` | `date_start`, `date_end` |
| `hora_inicio`, `hora_fim` | `hour_start`, `hour_end` |
| `alternar_dias` | `alternate_days` |
| `meta_total`, `max_por_especie` | `target_total`, `max_per_species` |
| `balancear_por_hora` | `balance_by_hour` |
| `remap_de`, `remap_para` | `remap_from`, `remap_to` |
| `fazer_zip`, `simular` | `make_zip`, `simulate` |
| seed 2026 (fixed) | `seed = 2026` |
| `dir_validado`, `caminho_manifesto` | `review_dir`, `manifest_path` |
| `padrao_positivo`, `padrao_negativo` | `positive_pattern`, `negative_pattern` |
| `faixas`, `precisao_alvo`, `n_minimo` | `bins`, `target_precision`, `min_n` |
| `arquivos_validacao`, `tabelas_predicao` | `validation_files`, `prediction_tables` |
| `normalizar_locais` | `site_map` (default `NULL`) |
| `p_min`, `min_deteccoes_noite`, `hora_madrugada` | `p_min`, `min_detections_night`, `dawn_hour` |
| `k_folds`, `semente` | `k_folds`, `seed` |
| `fazer_curva_esforco`, `esforco_n`, `esforco_repeticoes` | `effort_curve`, `effort_n`, `effort_reps` |
| `arquivo_historico` | `history_file` |
| `k_min`, `especies_nucleo`, `min_noites_mes` | `k_min`, `core_species` (required), `min_nights_month` |

### Output files, columns and values in English

- Files: `manifesto_clipes.csv` → `clip_manifest.csv`;
  `validacao_por_clipe.csv` → `validation_by_clip.csv`;
  `precisao_por_faixa` → `precision_by_bin`; `thresholds_sugeridos` →
  `suggested_thresholds`; `presenca_por_noite` → `nightly_presence`;
  `clipes_para_retreino` → `retraining_clips`; `comparacao_modelos` →
  `model_comparison`; `modelo_calibracao` → `calibration_model`;
  `curvas_calibradas` → `calibration_curves`; `curva_esforco` →
  `effort_curve`; `deteccoes_calibradas_<local>` →
  `calibrated_detections_<site>`; `historico_deteccao_noite` →
  `nightly_detection_history`; `resumo_deteccao_especie_local` →
  `detection_summary`; `matriz_frequencia_local_mes_k<k>` →
  `frequency_matrix_site_month_k<k>`; `matriz_contagens_local_mes_k<k>`
  → `count_matrix_site_month_k<k>`; `esforco_local_mes` →
  `effort_site_month`. Folders `clipes/` and `pacotes/` → `clips/` and
  `packages/`.
- Columns and values of the manifest and the validation table: see
  `vignette("crywolf-contract")`. Other columns: `especie` → `species`,
  `data` → `date`, `hora` → `hour`, `n_deteccoes` → `n_detections`,
  `n_confiaveis` → `n_reliable`, `deteccao(_k1..k3)` →
  `detection(_k1..k3)`, `faixa` → `bin`, `n_validados` → `n_reviewed`,
  `n_positivos` → `n_positive`, `precisao` → `precision`,
  `pouco_suporte` → `low_support`, `n_suporte` → `n_support`,
  `precisao_no_corte` → `precision_at_threshold`, `n_clipes` →
  `n_clips`, `presenca` → `presence` (`confirmed`,
  `not_detected_in_reviewed`, `not_reviewed`), `conf_max_positivo` →
  `max_confidence_positive`, `modelo` → `model`, `auc_media`/`auc_dp` →
  `auc_mean`/`auc_sd`, `n_por_celula` → `n_per_cell`, `noites(_k1..k3)`
  → `nights(_k1..k3)`, `mes` → `month`, `n_noites_gravadas` →
  `n_nights_recorded`, `incluido` → `included`, `n_noites_deteccao` →
  `n_nights_detected`, `frequencia` → `frequency`.
- Calibration models: `m1_int_especie` → `m1_species_intercept`,
  `m2_slope_especie` → `m2_species_slope`, `m3_mais_local` →
  `m3_plus_site`, `m4_especie_x_local` → `m4_species_x_site`; the model
  terms use `species` and `site`.
- Whole-recording clips are named `rec_...` instead of `grav_...`.
- Messages, warnings and errors are in English.

### Reading v1.2.0 files

[`post_validation()`](https://provetelab.org/sheepdog/reference/post_validation.md),
[`classify_review()`](https://provetelab.org/sheepdog/reference/classify_review.md),
[`calibrate()`](https://provetelab.org/sheepdog/reference/calibrate.md),
[`read_validations()`](https://provetelab.org/sheepdog/reference/read_validations.md),
[`community_matrices()`](https://provetelab.org/sheepdog/reference/community_matrices.md)
and
[`build_community_matrices()`](https://provetelab.org/sheepdog/reference/build_community_matrices.md)
read manifests, validation tables and histories written by v1.2.0 and
rename them on reading, so validated data stay usable.

### Changes in behaviour

- Random draws use
  [`withr::with_seed()`](https://withr.r-lib.org/reference/with_seed.html):
  the draws are those of v1.2.0, and the global random number generator
  is left as it was.
- [`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)
  returns an empty table when no reviewed clip has a confidence score
  (whole recordings only); v1.2.0 wrote a row of `NA`.
- The verdict patterns of the review are case-insensitive and only match
  the subfolders below `review_dir`, not the review folder itself.
- A manifest without a `confidence` column is accepted.
- [`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md)
  warns about prediction tables named after a site that is not in the
  calibration, and keeps the site name in the output.
- The random-effects models of the calibration need ‘lme4’, and the
  package now stops when it is missing instead of letting those fits
  fail.
- ‘av’, ‘lme4’ and ‘ggplot2’ are suggested packages, needed only to cut
  audio, to fit hierarchical models and to draw the figures.
