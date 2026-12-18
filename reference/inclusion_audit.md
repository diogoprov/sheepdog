# Audit how a validation set was included

Validation sets are often inherited: clips, minutes or recordings that
someone checked by ear for another purpose. They give unbiased precision
and recall only if each unit's chance of being checked is known and does
not depend on whether the species was present. A set can be drawn
independently of the scores and still fail this, for instance when units
were added afterwards to reach a minimum number of presences per site.
Weighting by `1 / inclusion_prob` does not fix units missing not at
random. `inclusion_audit()` compares, group by group, the units that
were checked with the units that could have been, so that such a
selection shows up before the set is used.

## Usage

``` r
inclusion_audit(
  checked,
  detections = NULL,
  recordings = NULL,
  unit = c("prediction", "recording", "minute"),
  by = NULL,
  score_breaks = c(0.1, 0.4, 0.7, 1),
  recording_duration = NULL,
  expected = "constant",
  conf = 0.95,
  remap_from = NULL,
  remap_to = NULL
)
```

## Arguments

- checked:

  A data frame (or tibble), or a character vector of paths to csv files,
  one row per checked unit: a `validation_by_clip.csv` of sheepdog or a
  plain table. It needs `source_audio`; `site`, `species_code`,
  `clip_start`, `clip_end` (seconds from the start of the recording) and
  `verdict` (`"positive"`, `"negative"`, other values count as no
  verdict) are used when present.

- detections:

  A data frame (or tibble) of predictions, as returned by
  [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md).
  Needed for `unit = "prediction"`; with `"recording"` and `"minute"`,
  used to list the recordings when `recordings` is `NULL`.

- recordings:

  `NULL`, a data frame (or tibble), or a character scalar path to a csv
  file, with `site` and `source_audio`: every recording that could have
  been checked, as in
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md).
  Needed for `unit = "recording"` or `"minute"` unless `detections` is
  given (then only recordings with a prediction count, which is not the
  full list).

- unit:

  Character scalar: `"prediction"`, `"recording"` or `"minute"`, the
  unit of the denominator. See Two checks.

- by:

  `NULL` or a character vector of grouping columns: any of `site`,
  `recording_date`, `recording_hour` (read from the file names,
  `<...>_YYYYMMDD_HHMMSS`) or a column of `detections` (`"prediction"`)
  or `recordings`. `NULL` means no extra grouping for `"prediction"` and
  `"recording_hour"` for `"recording"` and `"minute"`.

- score_breaks:

  Numeric vector of length \>= 2, strictly increasing, within 0 and 1:
  the score bands of `unit = "prediction"`, as in
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md).
  Predictions below the first limit are left out; the last band includes
  its upper limit.

- recording_duration:

  `NULL` or a positive numeric scalar, the length of every recording in
  seconds, for `unit = "minute"`. `NULL` reads it from the audio files.

- expected:

  `"constant"`, a numeric scalar in (0, 1\], or a data frame with
  `expected_rate`; see Expected rate and flags.

- conf:

  Numeric scalar in (0, 1), level of the Wilson intervals.

- remap_from, remap_to:

  `NULL` or character scalars, a path prefix of `source_audio` and its
  replacement, as in
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md).

## Value

A tibble (class `tbl_df`), one row per group: `species_code` (when
known), `score_band` (`"prediction"`), the `by` columns, `n_available`,
`n_checked`, `inclusion_rate`, `rate_lower`, `rate_upper`, `n_verdict`
(checked units with a positive or negative verdict), `share_positive`,
`expected_rate`, `rate_ratio` and `flag`. Attributes `"unit"` and
`"units"` (see Separate, exclude or model).

## Two checks

- `unit = "prediction"`: the share of the predictions of each species
  and score band (`score_breaks`) that fall in a checked unit. For a
  design declared blind to the classifier, it should be about constant
  across bands. A rise in the high bands, with few negatives there
  (`share_positive` near 1), points to presence-directed selection.

- `unit = "recording"` or `"minute"`: the share of the recordings (or
  minutes) of each group of `by` (by default the hour) that were
  checked. It should follow the declared strata; peaks at the hours,
  sites or dates of highest vocal activity that the strata do not
  explain point to the same problem.

A unit counts as checked when a row of `checked` covers it: same
recording (the file name without folder and extension) and, when
`checked` has them, the same site and species, with overlapping times. A
row without `clip_start` and `clip_end` covers the whole recording.

## Expected rate and flags

Each group gets a Wilson interval of its inclusion rate (level `conf`)
and is compared with `expected_rate`:

- `expected = "constant"` (the default): the pooled rate of the species
  (of all units, when `checked` has no species), the rate a design blind
  to the scores, or with equal effort per stratum, implies;

- a number in (0, 1\]: a declared rate, the same for every group;

- a data frame with `expected_rate` and some of the grouping columns:
  one declared rate per group (for instance proportional to the effort
  of each site).

`flag` is `"above"` when the interval lies above `expected_rate`,
`"below"` when it lies below, and `"ok"` otherwise. A flag is a reason
to look at how those units were chosen, not a test of the design: with
many groups, a few flags arise by chance. The rate ratio (`rate_ratio`)
gives its size.

## Separate, exclude or model

The attribute `"units"` of the result is `checked` with a logical column
`inclusion_flag`: `TRUE` for the rows that cover a unit of a group
flagged `"above"`.
[`suggest_thresholds()`](https://provetelab.org/sheepdog/reference/suggest_thresholds.md),
[`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
and
[`threshold_by_group()`](https://provetelab.org/sheepdog/reference/threshold_by_group.md)
leave out the rows with `inclusion_flag` `TRUE`, with a message, so
`suggest_thresholds(attr(audit, "units"))` drops the units of the
over-included groups. Set `inclusion_flag` to `FALSE` to keep them, for
instance after checking that their inclusion was planned.
[`threshold_record()`](https://provetelab.org/sheepdog/reference/threshold_record.md)
reports the flagged groups (`inclusion`).

## See also

[`plot_inclusion_audit()`](https://provetelab.org/sheepdog/reference/plot_inclusion_audit.md),
[`threshold_record()`](https://provetelab.org/sheepdog/reference/threshold_record.md),
[`vignette("validation-effort")`](https://provetelab.org/sheepdog/articles/validation-effort.md).

## Examples

``` r
ex <- system.file("extdata", "example", package = "sheepdog")
det <- read_selection_tables(file.path(ex, "birdnet"))
#> 4 combined table(s) and 0 per-audio table(s) found in 4 folder(s):
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/ARA: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/BAI: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/NHE: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/XAR: BirdNET_SelectionTable.txt
#> 7553 predictions read from 4 site(s).
# the reviewed clips of the example stand in for an inherited set
val <- read_validation_tables(file.path(ex, "validation",
                                        "validation_by_clip_ARA.csv"))
audit <- inclusion_audit(val, det[det$site == "ARA", ])
#> 593 of 1753 prediction(s) checked in 24 group(s); 6 group(s) above and 7 below the expected rate.
audit[, c("species_code", "score_band", "n_available", "n_checked",
          "inclusion_rate", "share_positive", "flag")]
#> # A tibble: 24 × 7
#>    species_code   score_band n_available n_checked inclusion_rate share_positive
#>    <chr>          <fct>            <int>     <int>          <dbl>          <dbl>
#>  1 Boana ranicep… [0.1,0.4)           49         1         0.0204          1    
#>  2 Boana ranicep… [0.4,0.7)          116        20         0.172           0.9  
#>  3 Boana ranicep… [0.7,1]            181        59         0.326           1    
#>  4 Dendropsophus… [0.1,0.4)          110         8         0.0727          0.625
#>  5 Dendropsophus… [0.4,0.7)          182        37         0.203           0.757
#>  6 Dendropsophus… [0.7,1]             92        35         0.380           0.943
#>  7 Elachistoclei… [0.1,0.4)           16         6         0.375           0    
#>  8 Elachistoclei… [0.4,0.7)           49        13         0.265           0.923
#>  9 Elachistoclei… [0.7,1]            103        61         0.592           1    
#> 10 Leptodactylus… [0.1,0.4)           21        21         1               0    
#> # ℹ 14 more rows
#> # ℹ 1 more variable: flag <chr>
# these clips are a "top" draw: the high bands are over-included
table(attr(audit, "units")$inclusion_flag)
#> 
#> FALSE  TRUE 
#>   301   292 
```
