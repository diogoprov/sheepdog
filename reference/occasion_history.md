# Detection history in occasions of one or more days

Joins the nights of
[`threshold_history()`](https://provetelab.org/sheepdog/reference/threshold_history.md)
or
[`detection_history()`](https://provetelab.org/sheepdog/reference/detection_history.md)
into occasions of `block` days, and adds the days that were recorded but
have no prediction, which are non-detections. Those histories only have
the nights with at least one prediction, so the other recorded days have
to come from the list of recordings.

## Usage

``` r
occasion_history(
  history,
  recordings,
  block = 1,
  start = c("site", "date"),
  min_days = 1,
  dawn_hour = 12
)
```

## Arguments

- history:

  A data frame (or tibble), the output of
  [`threshold_history()`](https://provetelab.org/sheepdog/reference/threshold_history.md)
  or
  [`detection_history()`](https://provetelab.org/sheepdog/reference/detection_history.md),
  with one row per site x species x night. Species without any row are
  not in the result.

- recordings:

  A data frame (or tibble) with `site` and `source_audio`, one row per
  recording made, such as the output of
  [`list_recordings()`](https://provetelab.org/sheepdog/reference/list_recordings.md).
  It must include the recordings without predictions, and those of every
  night of `history`. The file names carry the date and time as
  `YYYYMMDD_HHMMSS`.

- block:

  Integer scalar \>= 1, days in each occasion; 1 keeps the nightly
  occasion.

- start:

  Character scalar, one of `"site"` (default) or `"date"`. `"site"`: the
  blocks start on the first recorded day of each site. `"date"`: they
  start on the first recorded day of all sites, so that an occasion has
  the same dates everywhere, for covariates that change with the date.

- min_days:

  Integer scalar between 1 and `block`. Occasions with fewer recorded
  days get `NA` in `detection`, not 0.

- dawn_hour:

  Numeric scalar, an hour of the day: the value used to make `history`.
  12 keeps a night together; 0 gives calendar days.

## Value

A tibble (class `tbl_df`) with one row per site x species x occasion
with recordings: `site`, `species`, `occasion` (integer, from 1),
`first_day` and `last_day` (dates, the limits of the block, which may go
beyond the recorded days), `days_recorded` and `n_recordings` (the
effort), `n_detections`, `n_reliable` (`NA` in cells without a
threshold) and `detection` (1, 0 or `NA`).

## Details

An occasion has a detection (1) when any of its days has one, by the
rule used to make `history` (its column `detection`). Longer occasions
raise the probability of detection per occasion and keep a run of days
of the same calling bout from counting as independent replicates, at the
cost of fewer replicates.

## Missing values and zeros

- A day that was recorded and has no row in `history` for the species is
  a non-detection (0).

- A site x species cell with `NA` in `history` has no threshold (see
  [`threshold_history()`](https://provetelab.org/sheepdog/reference/threshold_history.md)).
  Its days with predictions are unknown, and filling only its other days
  with 0 would give a history that can hold 0 but never 1, as if the
  species had not been detected. All the occasions of such a cell are
  therefore `NA`, except those with a detection, if there are any.

- A site x species cell without any row in `history` had no prediction,
  so it has 0 in every recorded occasion, whatever its threshold.

- An occasion with fewer than `min_days` recorded days is `NA`, also
  when it has a detection: dropping only the short occasions without one
  would select them by their result.

- An occasion without any recorded day has no row, and is `NA` in
  [`history_matrix()`](https://provetelab.org/sheepdog/reference/history_matrix.md).

The history still has the false positives that passed the threshold. For
occupancy models that estimate them, see
[`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md).

## See also

[`threshold_history()`](https://provetelab.org/sheepdog/reference/threshold_history.md),
[`detection_history()`](https://provetelab.org/sheepdog/reference/detection_history.md),
[`list_recordings()`](https://provetelab.org/sheepdog/reference/list_recordings.md),
[`history_matrix()`](https://provetelab.org/sheepdog/reference/history_matrix.md)

## Examples

``` r
# One site recorded on 18 days; the species was detected on days 3 and 7
# and had one prediction below the threshold on day 12
days <- format(as.Date("2024-01-01") + 0:17, "%Y%m%d")
recordings <- data.frame(site = "A",
                         source_audio = paste0("A_", days, "_200000.wav"))
detections <- data.frame(
  site = "A", species_code = "Boana raniceps_boa-ran",
  confidence = c(0.9, 0.8, 0.3),
  begin_path = recordings$source_audio[c(3, 7, 12)])
thresholds <- data.frame(site = "A", species_folder = "boa_ran",
                         threshold = 0.7)
history <- threshold_history(detections, thresholds)
occasions <- occasion_history(history, recordings, block = 9)
occasions
#> # A tibble: 2 × 10
#>   site  species occasion first_day  last_day   days_recorded n_recordings
#>   <chr> <chr>      <int> <date>     <date>             <int>        <int>
#> 1 A     boa_ran        1 2024-01-01 2024-01-09             9            9
#> 2 A     boa_ran        2 2024-01-10 2024-01-18             9            9
#> # ℹ 3 more variables: n_detections <int>, n_reliable <int>, detection <int>
history_matrix(occasions, "boa_ran")
#>   occasion_1 occasion_2
#> A          1          0
```
