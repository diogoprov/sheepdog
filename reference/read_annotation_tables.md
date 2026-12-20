# Read annotation tables

Reads tables of calls annotated by hand, one row per call with its start
and end time within a recording, such as the selection tables saved by
Raven or the export of an annotation platform. They are the input of
[`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md),
which labels the windows of the classifier.

## Usage

``` r
read_annotation_tables(
  path,
  format = c("raven", "csv"),
  species_column = NULL,
  pattern = NULL,
  complete = TRUE,
  keep = NULL
)
```

## Arguments

- path:

  Character vector of paths to annotation tables or to folders, searched
  recursively for files matching `pattern`.

- format:

  Character scalar, one of `"raven"` or `"csv"`.

- species_column:

  `NULL` or character scalar, the column (after standardisation of the
  names: lower case, `_` for spaces, no units) with the species of each
  call. `NULL` takes the first of `species_code`, `species`,
  `annotation`, `label` and `class`.

- pattern:

  `NULL` or character scalar, regular expression for the file names
  searched in folders. `NULL` uses `"\\.txt$"` for `"raven"` and
  `"\\.csv$"` for `"csv"`.

- complete:

  `TRUE` or a character vector of recording names (file names without
  extension): the recordings that were fully annotated. A `complete`
  column of a `"csv"` table takes precedence.

- keep:

  `NULL` or a character vector of other columns to retain, as text, e.g.
  `c("call_type", "quality", "confidence")` for the type of call, a
  quality grade or the score of a BirdNET detection. Names are
  standardised like the columns (`"Call Type"` becomes `call_type`). A
  column missing from some tables is `NA` in their rows; a column found
  in no table is an error.

## Value

A tibble (class `tbl_df`) with one row per call, and one row per
recording annotated with no call: `recording` (file name without
extension), `source_table`, `species_label` (the species as written,
`NA` for a recording with no call), `begin_time` and `end_time` (seconds
within the recording, `NA` for a recording with no call), `low_freq`,
`high_freq` and `annotator` (`NA` when the table has no such column),
`has_call` (logical) and `complete` (logical); also `begin_path` when
the tables give it, and the columns of `keep`.

## Details

Two formats are read:

- `"raven"`: tab-separated Raven selection tables, one per recording.
  The recording is taken from the `Begin Path` column when the table has
  one (with `File Offset (s)` as the time within the recording, as in
  tables that span several recordings); otherwise from the name of the
  table, without the suffix Raven adds (`.Table.1.selections.txt`) and
  without the audio extension. Raven writes one row per view
  (`Waveform 1`, `Spectrogram 1`) for each call; only the rows of one
  view are kept. A table with a header and no row is a recording
  annotated with no call.

- `"csv"`: comma-separated tables with the columns `recording` (or
  `begin_path`), `begin_time`, `end_time` and the species column. A row
  with an empty species and empty times is a recording annotated with no
  call. A logical column `complete` gives the completeness per
  recording.

**Complete recordings.** A recording is complete when every call of the
species listed for it was marked: windows of a complete recording
without a call are true negatives. Recordings that were only partly
annotated must not be used for recall. `complete = TRUE` declares every
table complete; a character vector names the complete recordings (by
file name without extension), and the others are kept with
`complete = FALSE`, so that
[`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md)
leaves them out.

## See also

[`annotations_to_windows()`](https://provetelab.org/sheepdog/reference/annotations_to_windows.md),
[`window_performance()`](https://provetelab.org/sheepdog/reference/window_performance.md).

## Examples

``` r
# a Raven selection table of one recording, with two calls (two views)
tmp <- file.path(tempdir(), "annotations")
dir.create(tmp, showWarnings = FALSE)
raven <- data.frame(
  Selection = c(1, 1, 2, 2),
  View = rep(c("Waveform 1", "Spectrogram 1"), 2),
  Channel = 1,
  `Begin Time (s)` = c(4.2, 4.2, 10.1, 10.1),
  `End Time (s)` = c(4.9, 4.9, 11.5, 11.5),
  Species = "boa-ran", check.names = FALSE)
utils::write.table(raven,
  file.path(tmp, "S1_20240101_200000.Table.1.selections.txt"),
  sep = "\t", row.names = FALSE, quote = FALSE)
read_annotation_tables(tmp)
#> 2 call(s) read from 1 recording(s), 1 of them complete.
#> # A tibble: 2 × 10
#>   recording    source_table species_label begin_time end_time low_freq high_freq
#>   <chr>        <chr>        <chr>              <dbl>    <dbl>    <dbl>     <dbl>
#> 1 S1_20240101… /tmp/RtmpA6… boa-ran              4.2      4.9       NA        NA
#> 2 S1_20240101… /tmp/RtmpA6… boa-ran             10.1     11.5       NA        NA
#> # ℹ 3 more variables: annotator <chr>, has_call <lgl>, complete <lgl>
```
