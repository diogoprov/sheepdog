# Label the classifier windows from annotated calls

Turns the calls of fully annotated recordings (from
[`read_annotation_tables()`](https://provetelab.org/sheepdog/reference/read_annotation_tables.md))
into one label per classifier window and species, and adds the score the
classifier gave the species in that window. Every window of the
recording is labelled, with or without a prediction, so the result shows
what the classifier misses, also below `min_confidence`.

## Usage

``` r
annotations_to_windows(
  annotations,
  detections,
  species = NULL,
  window = 3,
  step = window,
  recording_duration = NULL,
  overlap_rule = c("fraction", "seconds"),
  min_overlap = 0.5,
  min_confidence = 0.1,
  inclusion_prob = NULL,
  remap_from = NULL,
  remap_to = NULL
)
```

## Arguments

- annotations:

  A data frame from
  [`read_annotation_tables()`](https://provetelab.org/sheepdog/reference/read_annotation_tables.md).
  Recordings with `complete = FALSE` are left out.

- detections:

  A data frame of predictions, as returned by
  [`read_selection_tables()`](https://provetelab.org/sheepdog/reference/read_selection_tables.md),
  with `site`, `species_code`, `confidence`, `begin_path` and
  `file_offset`, including those of the annotated recordings.

- species:

  `NULL` or character vector of species (codes, short codes or
  scientific names) to label. `NULL` labels the species found in the
  annotations.

- window:

  Numeric scalar \> 0, length of a classifier window (s).

- step:

  Numeric scalar \> 0, time between the starts of consecutive windows
  (s): `window` without overlap.

- recording_duration:

  `NULL`, a numeric scalar (s), or a data frame with the columns
  `recording` and `duration`. `NULL` reads the length of each recording
  from its audio file (`begin_path` of the predictions or of the
  annotations) with the 'av' package.

- overlap_rule:

  Character scalar, `"fraction"` or `"seconds"`.

- min_overlap:

  Numeric scalar \> 0: a fraction in (0, 1\] with
  `overlap_rule = "fraction"`, seconds with `"seconds"`.

- min_confidence:

  Numeric scalar in \[0, 1\], the lowest score kept in the selection
  tables.

- inclusion_prob:

  `NULL`, a numeric scalar in (0, 1\], or a data frame with
  `source_audio` (or `recording`) and `inclusion_prob`, such as the clip
  manifest of a `"random_recordings"` draw. With `clip_start` and
  `clip_end` (minute occasions), each window takes the probability of
  the occasion that holds its start. `NULL` gives every window the
  weight of 1.

- remap_from, remap_to:

  `NULL` or character scalars. Remapping of the audio paths of
  `detections`, as in
  [`select_clips()`](https://provetelab.org/sheepdog/reference/select_clips.md).

## Value

A tibble (class `tbl_df`) with one row per recording, window and
species: `site`, `recording`, `begin_path`, `species_code`,
`window_start`, `window_end`, `file_offset` (the window start, for
[`score_detections()`](https://provetelab.org/sheepdog/reference/score_detections.md)),
`label` (`"positive"`, `"negative"` or `"uncertain"`), `overlap`
(seconds of the window covered by calls), `confidence` (`NA` without a
prediction at or above `min_confidence`) and `inclusion_prob`.

## Details

**Windows.** The windows start at 0, `step`, `2 * step`, ... while the
start is before the end of the recording, and last `window` seconds (the
last one is cut at the end of the recording). Use the window length and
overlap the classifier was run with: for BirdNET, `window = 3` and
`step = 3 - overlap`. With overlapping windows, one call falls in
several windows, which are not independent:
[`window_performance()`](https://provetelab.org/sheepdog/reference/window_performance.md)
resamples whole recordings.

**Overlap rule.** A window is `"positive"` for a species when one of its
calls overlaps the window enough: with `overlap_rule = "fraction"`, by
at least `min_overlap` times the length of the call or of the window,
whichever is shorter (so a short call counts when most of it is in the
window, and a long chorus counts when it fills most of the window); with
`"seconds"`, by at least `min_overlap` seconds. A window that a call
touches without reaching the rule is `"uncertain"`; one that no call
touches is `"negative"`. The rule changes the labels: report it.

**Scores.** The score of a window is the highest `confidence` of the
species among the predictions of the recording whose `file_offset` is
the start of the window; `NA` when there is none at or above
`min_confidence`. Predictions whose offset falls on no window start are
counted in a warning: check `window` and `step`.

**Species.** An annotation label matches a species of `detections` when
it equals its `species_code`, its short code (the part after the last
`_`, e.g. `boa-ran`) or its scientific name (the part before), ignoring
case. Every complete recording is labelled for every species in
`species`, so a recording annotated with no call of a species gives
negative windows for it: list only the species the annotators looked
for.

## See also

[`read_annotation_tables()`](https://provetelab.org/sheepdog/reference/read_annotation_tables.md),
[`window_performance()`](https://provetelab.org/sheepdog/reference/window_performance.md),
[`window_calibration()`](https://provetelab.org/sheepdog/reference/window_calibration.md),
[`recall_ceiling()`](https://provetelab.org/sheepdog/reference/recall_ceiling.md).

## Examples

``` r
sp <- "Boana raniceps_boa-ran"
ann <- data.frame(
  recording = "S1_20240101_200000", source_table = "a.txt",
  species_label = "boa-ran", begin_time = c(4.2, 10.1),
  end_time = c(4.9, 11.5), low_freq = NA, high_freq = NA,
  annotator = NA, has_call = TRUE, complete = TRUE)
det <- data.frame(
  site = "S1", species_code = sp,
  begin_path = "/r/S1_20240101_200000.wav",
  file_offset = c(3, 9, 15), confidence = c(0.8, 0.4, 0.2))
annotations_to_windows(ann, det, recording_duration = 18)
#> No `inclusion_prob`: every window gets the weight of 1.
#> 6 windows labelled in 1 recording(s) and 1 species (4 negative, 2 positive; rule fraction >= 0.5).
#> # A tibble: 6 × 11
#>   site  recording    begin_path species_code window_start window_end file_offset
#>   <chr> <chr>        <chr>      <chr>               <dbl>      <dbl>       <dbl>
#> 1 S1    S1_20240101… /r/S1_202… Boana ranic…            0          3           0
#> 2 S1    S1_20240101… /r/S1_202… Boana ranic…            3          6           3
#> 3 S1    S1_20240101… /r/S1_202… Boana ranic…            6          9           6
#> 4 S1    S1_20240101… /r/S1_202… Boana ranic…            9         12           9
#> 5 S1    S1_20240101… /r/S1_202… Boana ranic…           12         15          12
#> 6 S1    S1_20240101… /r/S1_202… Boana ranic…           15         18          15
#> # ℹ 4 more variables: label <chr>, overlap <dbl>, confidence <dbl>,
#> #   inclusion_prob <dbl>
```
