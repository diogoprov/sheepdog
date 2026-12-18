# Precision and recall per classifier window

From windows labelled by
[`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md),
counts, for each threshold, the windows the classifier gets right and
wrong: a window is detected at threshold `t` when its `confidence` is at
least `t`. The counts are weighted by `1 / inclusion_prob`, so windows
of recordings drawn with different probabilities count for what they
stand for. The intervals come from a bootstrap of whole recordings
within each group, since the windows of one recording (and overlapping
windows) are not independent.

## Usage

``` r
window_performance(
  windows,
  thresholds = seq(0.1, 0.95, 0.05),
  by = "species_code",
  uncertain = c("drop", "negative", "positive"),
  beta = 1,
  n_boot = 1000,
  cluster = "recording",
  conf = 0.95,
  seed = 2026
)
```

## Arguments

- windows:

  A data frame from
  [`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md),
  with `label`, `confidence`, `inclusion_prob`, the `by` columns and the
  `cluster` column.

- thresholds:

  Numeric vector in \[0, 1\], the thresholds.

- by:

  Character vector of columns that define the groups, e.g.
  `"species_code"` or `c("site", "species_code")`.

- uncertain:

  Character scalar, what to do with `"uncertain"` windows: `"drop"` (the
  default), or count them as `"negative"` or `"positive"`.

- beta:

  Numeric scalar \> 0, the weight of recall in `f_beta`.

- n_boot:

  Integer scalar \>= 0, number of bootstrap replicates; 0 skips the
  intervals.

- cluster:

  Character scalar, the column resampled whole in the bootstrap:
  `"recording"` (the default) or e.g. `"site"`.

- conf:

  Numeric scalar in (0, 1), probability of the intervals.

- seed:

  Integer scalar, seed of the bootstrap. The global random number
  generator is left as it was.

## Value

A tibble (class `tbl_df`) with one row per group and threshold: the `by`
columns, `threshold`, `n_windows`, `n_positive` (windows with the
species, unweighted), the weighted counts `tp`, `fp`, `fn`, `tn`,
`prevalence`, `precision`, `recall` and `f_beta`, and the bounds
`precision_lower`, `precision_upper`, `recall_lower`, `recall_upper`,
`f_beta_lower`, `f_beta_upper`. Ratios with a zero denominator are `NA`.

## Details

**Reading it.** Unlike
[`recall_ceiling()`](https://provetelab.org/sheepdog/reference/recall_ceiling.md),
which says whether the species was detected somewhere in an occasion,
`recall` here is the share of the windows with the species that the
classifier detects, so it shows the calls missed inside detected
occasions. `recall` at the lowest threshold is the window ceiling: below
`min_confidence` the classifier gave no score. Random recordings hold
few windows with the species and fewer at high scores, so the precision
at high thresholds rests on few windows (`tp` + `fp`): the samples of
`"score_bands"` and `"random_detections"` describe the score scale near
the threshold better.

**Choosing a threshold.** Besides the lowest threshold that reaches a
target precision
([`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md)),
the table gives the highest threshold that keeps a target recall, the
threshold of the largest `f_beta` (`beta > 1` weighs recall more,
`beta < 1` precision), and how much recall each step of precision costs;
see the examples.

## See also

[`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md),
[`window_calibration()`](https://provetelab.org/sheepdog/reference/window_calibration.md),
[`recall_ceiling()`](https://provetelab.org/sheepdog/reference/recall_ceiling.md),
[`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md).

## Examples

``` r
set.seed(1)
win <- data.frame(
  species_code = "Boana raniceps_boa-ran",
  recording = rep(paste0("r", 1:10), each = 20),
  label = sample(c("positive", "negative"), 200, TRUE, c(0.2, 0.8)),
  inclusion_prob = 0.1)
win$confidence <- ifelse(win$label == "positive",
                         stats::runif(200, 0, 1), stats::runif(200, 0, 0.6))
win$confidence[win$confidence < 0.1] <- NA
perf <- window_performance(win, thresholds = seq(0.1, 0.9, 0.1),
                           n_boot = 100)
perf[, c("threshold", "precision", "recall", "f_beta")]
#> # A tibble: 9 × 4
#>   threshold precision recall f_beta
#>       <dbl>     <dbl>  <dbl>  <dbl>
#> 1       0.1     0.190 0.914   0.315
#> 2       0.2     0.181 0.771   0.293
#> 3       0.3     0.217 0.657   0.326
#> 4       0.4     0.247 0.514   0.333
#> 5       0.5     0.333 0.4     0.364
#> 6       0.6     1     0.2     0.333
#> 7       0.7     1     0.143   0.25 
#> 8       0.8     1     0.0857  0.158
#> 9       0.9     1     0.0857  0.158
# highest threshold that keeps a recall of at least 0.5
perf |>
  dplyr::filter(recall >= 0.5) |>
  dplyr::slice_max(threshold)
#> # A tibble: 1 × 18
#>   species_code threshold n_windows n_positive    tp    fp    fn    tn prevalence
#>   <chr>            <dbl>     <int>      <int> <dbl> <dbl> <dbl> <dbl>      <dbl>
#> 1 Boana ranic…       0.4       200         35   180   550   170  1100      0.175
#> # ℹ 9 more variables: precision <dbl>, precision_lower <dbl>,
#> #   precision_upper <dbl>, recall <dbl>, recall_lower <dbl>,
#> #   recall_upper <dbl>, f_beta <dbl>, f_beta_lower <dbl>, f_beta_upper <dbl>
# threshold of the largest F1
dplyr::slice_max(perf, f_beta, with_ties = FALSE)
#> # A tibble: 1 × 18
#>   species_code threshold n_windows n_positive    tp    fp    fn    tn prevalence
#>   <chr>            <dbl>     <int>      <int> <dbl> <dbl> <dbl> <dbl>      <dbl>
#> 1 Boana ranic…       0.5       200         35   140   280   210  1370      0.175
#> # ℹ 9 more variables: precision <dbl>, precision_lower <dbl>,
#> #   precision_upper <dbl>, recall <dbl>, recall_lower <dbl>,
#> #   recall_upper <dbl>, f_beta <dbl>, f_beta_lower <dbl>, f_beta_upper <dbl>
```
