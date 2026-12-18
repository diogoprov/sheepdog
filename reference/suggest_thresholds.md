# Suggest a confidence threshold per species

For each site and species (and each level of the `by` columns), the
lowest confidence `c` such that the precision among the reviewed clips
with confidence \>= `c` reaches `target_precision`, with at least
`min_n` clips. Candidate cuts are the observed confidences rounded to
two decimals.

## Usage

``` r
suggest_thresholds(
  validation,
  target_precision = 0.9,
  min_n = 15,
  by = NULL,
  weighted = NULL,
  sustained = FALSE
)
```

## Arguments

- validation:

  A data frame (or tibble) returned by
  [`classify_review()`](https://provetelab.org/sheepdog/reference/classify_review.md),
  with columns `site`, `species_folder`, `verdict` and `confidence`. One
  row per clip.

- target_precision:

  Numeric scalar in (0, 1). Target precision.

- min_n:

  Integer scalar \>= 1. Minimum of reviewed clips for a bin to be taken
  seriously; bins with fewer are flagged in `low_support`.

- by:

  `NULL` or a character vector of column names of `validation` that
  split each site x species cell further, e.g. the bin of an
  environmental gradient or of an acoustic index joined from
  [`covariate_bins()`](https://provetelab.org/sheepdog/reference/covariate_bins.md).
  They show which parts of the gradient lack reviewed clips.

- weighted:

  `NULL`, `TRUE` or `FALSE`. Which precision chooses the cut. `NULL`
  (default): the weighted one in the cells whose clips all have
  `inclusion_prob`, the unweighted one elsewhere, with a warning that
  names those cells. `TRUE`: always the weighted one; cells with clips
  without `inclusion_prob` get no threshold, with a warning, and it is
  an error if no clip has it. `FALSE`: always the unweighted one, and
  `n_support` for `min_n`. Prefer `TRUE` when rounds of different
  designs are combined; see Cells without weights.

- sustained:

  Logical scalar. If `TRUE`, the target must also hold at every higher
  cut with at least `min_n` clips. See Sustained target.

## Value

A tibble (class `tbl_df`) with `site`, `species_folder`, the `by`
columns, `threshold`, `n_support`, `precision_at_threshold` (unweighted;
`NA` when no cut reaches the target). With `inclusion_prob`, also
`precision_weighted_at_threshold`, `n_eff` (Kish's effective sample size
at the threshold) and `precision_used` (`"weighted"` or `"unweighted"`,
the precision that chose the cut). Without any reviewed clip with a
confidence, the tibble has no rows.

## Details

**Sustained target.** With `sustained = TRUE`, the target must also hold
at every higher cut with at least `min_n` clips, the rule of
[`calibrated_thresholds()`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md).
This is not the default: the curve of the model is smooth, while the
empirical precision of a high cut rests on few clips, so a cut can fail
by chance, and the failure of the highest supported cut leaves the cell
without a threshold. In a simulation with 300 clips per cell, the share
of cells without a threshold rose from 0.09 to 0.24, and the true
precision of the cuts from 0.888 to 0.896
(`dev/sustained-threshold-rule.R`).

**Point or conservative threshold.** The threshold is an estimate from a
sample of clips. It is nearly unbiased, but its sampling variation is
large: a new sample of the same size would often give a lower cut, whose
true precision misses the target. For the threshold that is actually
applied, use `threshold_conservative` of
[`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md),
which meets the target in about `conf` of the bootstrap replicates, at
the cost of a higher cut and some recall.

The precision is computed from the reviewed clips of each cell alone, so
it is reliable only when the clips were drawn at random within the cell
and are numerous.
[`calibrated_thresholds()`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md)
derives the thresholds from the calibration model of stage 2 instead.

**Design weights.** Clips of `"random_detections"` have unequal
`inclusion_prob`: quiet strata are reviewed almost in full and choruses
lightly. The plain share of positive clips then estimates the precision
of the reviewed sample, not that of the predictions kept by the cut. So,
by default, a cell whose clips all have `inclusion_prob` is judged by
the precision weighted by `1 / inclusion_prob`, as in
[`precision_by_bin()`](https://provetelab.org/sheepdog/reference/precision_by_bin.md),
and `min_n` applies to Kish's effective sample size, \\(\sum w)^2 / \sum
w^2\\, so that a cut resting on a few heavily weighted clips is not
accepted. With equal inclusion probabilities, both choices give the same
threshold. The weights cost variance: when precision does not vary
between strata, the unweighted estimate is also unbiased and less
variable (`weighted = FALSE`).

**Cells without weights.** A cell in which some or all reviewed clips
lack `inclusion_prob` (clips of `"top"`, combined by
[`combine_rounds()`](https://provetelab.org/sheepdog/reference/combine_rounds.md)
with a `"score_bands"` or `"random_detections"` round, say; clips
inherited from such a round; clips added by hand) cannot be weighted.
When the other clips of the table have `inclusion_prob`, a warning names
those cells and says what each choice of `weighted` does with them:

- `weighted = NULL` (the default): their threshold uses the unweighted
  precision, and `precision_used` is `"unweighted"`. One call can then
  return weighted and unweighted thresholds side by side.

- `weighted = TRUE`: they get no threshold (`NA`); the other cells are
  weighted. It is an error if no reviewed clip has `inclusion_prob`.

- `weighted = FALSE`: every cell uses the unweighted precision, with no
  warning.

Clips of `"top"` are not a probability sample, and an `inclusion_prob`
given to them by hand would not make them one. When rounds of different
designs are combined, drop those clips before choosing thresholds
(`subset(val, sampling_mode != "top")`) and set `weighted = TRUE`, so
that every threshold rests on the weighted precision or is missing.

**Flagged clips.** Rows with `inclusion_flag` `TRUE` (the attribute
`"units"` of
[`inclusion_audit()`](https://provetelab.org/sheepdog/reference/inclusion_audit.md):
clips of groups checked more often than the design declares) are left
out, with a message.

## See also

[`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
for the conservative threshold to apply;
[`calibrated_thresholds()`](https://provetelab.org/sheepdog/reference/calibrated_thresholds.md)
for thresholds from the calibration model.

## Examples

``` r
ex <- system.file("extdata", "example", package = "sheepdog")
val <- read_validation_tables(list.files(file.path(ex, "validation"),
                                         full.names = TRUE))
suggest_thresholds(val, target_precision = 0.9, min_n = 10)
#> # A tibble: 32 × 5
#>    site  species_folder threshold n_support precision_at_threshold
#>    <chr> <chr>              <dbl>     <int>                  <dbl>
#>  1 ARA   boa_ran             0.36        80                  0.975
#>  2 ARA   den_nan             0.56        56                  0.911
#>  3 ARA   ela_bic             0.13        79                  0.924
#>  4 ARA   lep_fus            NA           NA                 NA    
#>  5 ARA   lep_pod             0.1         80                  0.912
#>  6 ARA   phy_cuv             0.19        79                  0.987
#>  7 ARA   pse_pla             0.8         14                  0.929
#>  8 ARA   sci_nas             0.69        43                  0.907
#>  9 BAI   boa_ran             0.39        68                  0.912
#> 10 BAI   den_nan            NA           NA                 NA    
#> # ℹ 22 more rows
# the target must also hold at every higher cut
suggest_thresholds(val, target_precision = 0.9, min_n = 10,
                   sustained = TRUE)
#> # A tibble: 32 × 5
#>    site  species_folder threshold n_support precision_at_threshold
#>    <chr> <chr>              <dbl>     <int>                  <dbl>
#>  1 ARA   boa_ran             0.36        80                  0.975
#>  2 ARA   den_nan             0.56        56                  0.911
#>  3 ARA   ela_bic             0.13        79                  0.924
#>  4 ARA   lep_fus            NA           NA                 NA    
#>  5 ARA   lep_pod             0.1         80                  0.912
#>  6 ARA   phy_cuv             0.19        79                  0.987
#>  7 ARA   pse_pla             0.8         14                  0.929
#>  8 ARA   sci_nas             0.76        24                  0.958
#>  9 BAI   boa_ran             0.39        68                  0.912
#> 10 BAI   den_nan            NA           NA                 NA    
#> # ℹ 22 more rows
```
