# Check the calibration on labelled windows

Compares the probability that a detection is true, predicted by a
calibration model
([`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md)),
with the share of positive windows among the windows with a prediction,
in bins of score. The windows come from recordings drawn regardless of
the score, so this is a check out of the sample the model was fitted on,
which was selected by score. The windows are not used to fit the model.

## Usage

``` r
window_calibration(
  windows,
  fit,
  breaks = seq(0.1, 1, 0.1),
  by = "species_code",
  min_confidence = 0.1,
  uncertain = c("drop", "negative", "positive"),
  n_boot = 1000,
  cluster = "recording",
  conf = 0.95,
  seed = 2026
)
```

## Arguments

- windows:

  A data frame from
  [`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md).

- fit:

  A `glm`, `glmerMod` or `brmsfit` returned by
  [`fit_calibration()`](https://provetelab.org/sheepdog/reference/fit_calibration.md).

- breaks:

  Numeric vector, increasing, in \[0, 1\]: the limits of the score bins.

- by:

  Character vector of columns of `windows` that define the groups, e.g.
  `"species_code"`.

- min_confidence:

  Numeric scalar in \[0, 1\], passed to
  [`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md).

- uncertain:

  Character scalar, what to do with `"uncertain"` windows: `"drop"` (the
  default), or count them as `"negative"` or `"positive"`.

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

A tibble (class `tbl_df`) with one row per group and score bin: the `by`
columns, `score_bin`, `n_windows`, `n_positive`, `predicted` (mean
`p_tp`, weighted), `observed` (weighted share of positive windows),
`observed_lower` and `observed_upper`.

## Details

Each window with a score of at least `min_confidence` is scored with
[`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md);
the observed share is weighted by `1 / inclusion_prob` and its interval
comes from a bootstrap of whole recordings. A predicted probability
outside the interval of the observed share points to a calibration that
does not carry over to the random recordings (another site, season or
prevalence). Bins with few windows (`n_windows`) say little.

## See also

[`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md),
[`window_performance()`](https://provetelab.org/sheepdog/reference/window_performance.md),
[`calibration_quality()`](https://provetelab.org/sheepdog/reference/calibration_quality.md).

## Examples

``` r
ex <- system.file("extdata", "example", package = "sheepdog")
val <- read_validations(list.files(file.path(ex, "validation"),
                                   full.names = TRUE))
#> 2467 reviewed clips (1577 TP / 890 FP) of 8 species at 4 sites.
fit <- fit_calibration(val, tp ~ logit_conf + species)
det <- read_selection_tables(file.path(ex, "birdnet"))
#> 4 combined table(s) and 0 per-audio table(s) found in 4 folder(s):
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/ARA: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/BAI: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/NHE: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/XAR: BirdNET_SelectionTable.txt
#> 7553 predictions read from 4 site(s).
# windows of three recordings, labelled here at random for the example
set.seed(1)
win <- det |>
  dplyr::filter(begin_path %in% unique(begin_path)[1:3]) |>
  dplyr::transmute(site, species_code, begin_path, file_offset,
                   confidence, recording = basename(begin_path),
                   inclusion_prob = 0.2,
                   label = ifelse(stats::runif(dplyr::n()) < confidence,
                                  "positive", "negative"))
window_calibration(win, fit, breaks = c(0.1, 0.5, 1), n_boot = 50)
#> # A tibble: 13 × 8
#>    species_code score_bin n_windows n_positive predicted observed observed_lower
#>    <chr>        <fct>         <int>      <int>     <dbl>    <dbl>          <dbl>
#>  1 Boana ranic… [0.1,0.5)         3          0    0.245     0              0    
#>  2 Boana ranic… [0.5,1]           7          3    0.715     0.429          0.333
#>  3 Dendropsoph… [0.1,0.5)         5          2    0.146     0.4            0    
#>  4 Dendropsoph… [0.5,1]           5          2    0.584     0.4            0.333
#>  5 Elachistocl… [0.1,0.5)         1          0    0.135     0              0    
#>  6 Leptodactyl… [0.1,0.5)         1          0    0.111     0              0    
#>  7 Leptodactyl… [0.5,1]           1          1    0.502     1              1    
#>  8 Leptodactyl… [0.1,0.5)         2          0    0.651     0              0    
#>  9 Leptodactyl… [0.5,1]           7          5    0.939     0.714          0.5  
#> 10 Physalaemus… [0.1,0.5)         1          0    0.0883    0              0    
#> 11 Pseudis pla… [0.1,0.5)         7          2    0.0499    0.286          0.2  
#> 12 Pseudis pla… [0.5,1]           5          3    0.462     0.6            0    
#> 13 Scinax nasi… [0.5,1]           4          4    0.508     1              1    
#> # ℹ 1 more variable: observed_upper <dbl>
```
