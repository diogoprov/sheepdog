# Labelled windows from reviewed window clips

Turns the window clips of a `"random_recordings"` draw with
`window_review = TRUE`
([`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)),
once reviewed, into the table of labelled windows of
[`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md),
so that
[`window_performance()`](https://provetelab.org/sheepdog/reference/window_performance.md)
and
[`window_calibration()`](https://provetelab.org/sheepdog/reference/window_calibration.md)
apply to them. The verdict of each window clip is its label, and its
score is the highest `confidence` of the species among the predictions
of the recording that start at the window.

## Usage

``` r
review_to_windows(
  validation,
  detections,
  min_confidence = 0.1,
  remap_from = NULL,
  remap_to = NULL
)
```

## Arguments

- validation:

  A data frame of reviewed clips (e.g. from
  [`read_validation_tables()`](https://provetelab.org/sheepdog/reference/read_validation_tables.md))
  with the window clips: `site`, `species_code`, `source_audio`,
  `clip_start`, `clip_end`, `occasion_id`, `verdict`, `review_unit` and
  `inclusion_prob`. Other clips are ignored.

- detections:

  A data frame of predictions, as returned by
  [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md),
  with `site`, `species_code`, `confidence`, `begin_path` and
  `file_offset`, including those of the annotated recordings.

- min_confidence:

  Numeric scalar in \[0, 1\], the lowest score kept in the selection
  tables.

- remap_from, remap_to:

  `NULL` or character scalars. Remapping of the audio paths of
  `detections`, as in
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md).

## Value

A tibble (class `tbl_df`) with the columns of
[`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md);
`overlap` is `NA`, since the reviewer gave no time stamps.

## Details

Only occasions whose windows were all reviewed give labels: an occasion
with a window not yet reviewed (a verdict other than positive, negative
or uncertain) is left out whole, with a message, since its missing
windows would not be missing at random.

## See also

[`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md)
(`window_review`),
[`window_performance()`](https://provetelab.org/sheepdog/reference/window_performance.md),
[`window_calibration()`](https://provetelab.org/sheepdog/reference/window_calibration.md).

## Examples

``` r
sp <- "Boana raniceps_boa-ran"
val <- data.frame(
  site = "S1", species_code = sp,
  source_audio = "/r/S1_20240101_200000.wav",
  occasion_id = "S1_20240101_200000",
  clip_start = c(0, 3, 6), clip_end = c(3, 6, 9),
  verdict = c("negative", "positive", "negative"),
  review_unit = "window", inclusion_prob = 0.1)
det <- data.frame(
  site = "S1", species_code = sp,
  begin_path = "/r/S1_20240101_200000.wav",
  file_offset = 3, confidence = 0.8)
review_to_windows(val, det)
#> # A tibble: 3 × 11
#>   site  recording    begin_path species_code window_start window_end file_offset
#>   <chr> <chr>        <chr>      <chr>               <dbl>      <dbl>       <dbl>
#> 1 S1    S1_20240101… /r/S1_202… Boana ranic…            0          3           0
#> 2 S1    S1_20240101… /r/S1_202… Boana ranic…            3          6           3
#> 3 S1    S1_20240101… /r/S1_202… Boana ranic…            6          9           6
#> # ℹ 4 more variables: label <chr>, overlap <dbl>, confidence <dbl>,
#> #   inclusion_prob <dbl>
```
