# Cut clips of annotated calls, keeping their source

Cuts one clip per call annotated by hand (from
[`read_annotation_tables()`](https://provetelab.org/sheepdog/reference/read_annotation_tables.md),
e.g. Raven selection tables) into
`<output_dir>/clips/<species_folder>/<clip_file>`, one folder per
species, the layout of the BirdNET training folders. Each clip keeps the
record of where it came from in two places:

## Usage

``` r
annotations_to_clips(
  annotations,
  output_dir,
  audio_dir = NULL,
  clip_length = NULL,
  padding = 0,
  species_map = NULL,
  audio_ext = c("wav", "flac", "mp3", "ogg", "m4a", "aac"),
  name_fields = NULL,
  remap_from = NULL,
  remap_to = NULL,
  simulate = FALSE
)
```

## Arguments

- annotations:

  A data frame (or tibble) returned by
  [`read_annotation_tables()`](https://provetelab.org/sheepdog/reference/read_annotation_tables.md),
  one row per call. Rows of recordings with no call are left out.

- output_dir:

  Character scalar, path to the output folder; created if needed.

- audio_dir:

  `NULL` or character vector of folders searched recursively for the
  source recordings. Needed when `annotations` has no `begin_path`.

- clip_length:

  `NULL` or positive numeric scalar, the length of every clip in seconds
  (see Length).

- padding:

  Non-negative numeric scalar, seconds added before and after each call
  when `clip_length` is `NULL`.

- species_map:

  `NULL` or a named character vector, the species folder of each label,
  as `c("Boana raniceps" = "boa_ran")`. Every label must be named.
  `NULL` uses the label with every run of characters other than letters
  and digits replaced by `_`.

- audio_ext:

  Character vector, extensions of the audio files searched in
  `audio_dir` (case is ignored).

- name_fields:

  `NULL` or a character vector of columns of `annotations` whose values
  are added to the clip name, in order, after the species: e.g.
  `c("call_type", "quality")`, or `"confidence"` for clips of BirdNET
  detections (read with `read_annotation_tables(keep = )`).

- remap_from, remap_to:

  `NULL` or character scalars. Replace the prefix `remap_from` of the
  `begin_path` paths by `remap_to`, e.g. `"N:/"` and
  `"/Volumes/Arara/"`. Backslashes are turned into forward slashes
  first.

- simulate:

  Logical scalar. If `TRUE`, no audio is cut (the empty species folders
  are still created), but `status` tells what would be done. Useful to
  check a selection before cutting.

## Value

A tibble (class `tbl_df`), the table written to `annotation_clips.csv`:
`species_folder`, `clip_file`, `status` (as in
[`cut_clips()`](https://provetelab.org/sheepdog/reference/cut_clips.md)),
`recording`, `species_label`, `begin_time` and `end_time` (the call in
the recording, s), `call_start_in_clip` and `call_end_in_clip` (the call
in the clip, s), `clip_start` and `duration` (the clip in the recording,
s), `low_freq`, `high_freq`, `annotator`, `recording_date`,
`recording_hour` (from names of the form `<...>_YYYYMMDD_HHMMSS`),
`source_audio`, `begin_path`, `source_table` and the other columns of
`annotations` (but `has_call` and `complete`). With `simulate = TRUE`
nothing is written.

## Details

- its file name, `<recording>_<begin>s_<species_folder>.wav`, where
  `<begin>` is the start of the call in the source recording, in seconds
  with three decimals, followed by the values of `name_fields`, if any
  (e.g. `..._boa_ran_type-1_good.wav`); a suffix `_2`, `_3`, ...
  separates calls with the same name, e.g. from two annotators;

- the table `<output_dir>/annotation_clips.csv`, one row per clip, with
  the source recording and its path, the times of the call in the
  recording and in the clip, the frequency band, the annotator, the
  annotation table it came from and every other column of `annotations`
  (such as those kept by `read_annotation_tables(keep = )`).

The name is for reading at a glance: the values of `name_fields` lose
every character other than letters, digits, `.` and `-` (a run of them
becomes `-`; `NA` is written `NA`). The table keeps them as they were.

Exporting the selections as clips from the annotation software usually
renames the files, so the link to the source recording has to be rebuilt
by hand; here it is never lost.

**Length.** With `clip_length = NULL`, each clip spans the call plus
`padding` seconds on each side. With a number, every clip lasts
`clip_length` seconds, centred on the middle of the call (e.g. 3 s for
BirdNET training); calls longer than that are cut, with a warning. Clips
never start before 0; a clip that runs past the end of the recording is
shorter than asked (the length of the recordings is not read).

**Source recordings.** The path comes from the `begin_path` column when
the annotation tables give one (Raven tables with `Begin Path`), or else
from the audio files in `audio_dir`, found by the name of the recording
without its extension. A recording that is not found gets the status
`"audio_not_found"`; a name shared by two files is an error.

## See also

[`read_annotation_tables()`](https://provetelab.org/sheepdog/reference/read_annotation_tables.md),
[`cut_clips()`](https://provetelab.org/sheepdog/reference/cut_clips.md).

## Examples

``` r
# A Raven selection table with two calls, and a 15-s silent recording
# (16-bit PCM WAV) written with base R
tmp <- file.path(tempdir(), "annotated")
dir.create(tmp, showWarnings = FALSE)
raven <- data.frame(
  Selection = c(1, 2), View = "Spectrogram 1", Channel = 1,
  `Begin Time (s)` = c(4.2, 10.1), `End Time (s)` = c(4.9, 11.5),
  Species = "boa-ran", check.names = FALSE)
utils::write.table(raven,
  file.path(tmp, "S1_20240101_200000.Table.1.selections.txt"),
  sep = "\t", row.names = FALSE, quote = FALSE)
wav <- file.path(tmp, "S1_20240101_200000.wav")
n <- 15 * 8000
con <- file(wav, "wb")
writeChar("RIFF", con, eos = NULL)
writeBin(as.integer(36 + 2 * n), con, size = 4, endian = "little")
writeChar("WAVEfmt ", con, eos = NULL)
writeBin(16L, con, size = 4, endian = "little")
writeBin(c(1L, 1L), con, size = 2, endian = "little")
writeBin(c(8000L, 16000L), con, size = 4, endian = "little")
writeBin(c(2L, 16L), con, size = 2, endian = "little")
writeChar("data", con, eos = NULL)
writeBin(as.integer(2 * n), con, size = 4, endian = "little")
writeBin(integer(n), con, size = 2, endian = "little")
close(con)
ann <- read_annotation_tables(tmp)
#> 2 call(s) read from 1 recording(s), 1 of them complete.
out <- file.path(tempdir(), "annotation_clips")
# Other columns of the tables (a call type, a quality grade, the
# confidence of a BirdNET detection) can be kept and put in the name:
# read_annotation_tables(tmp, keep = "call_type") and then
# annotations_to_clips(ann, out, name_fields = "call_type")
# 3-s clips centred on each call; check before cutting
clips <- annotations_to_clips(ann, out, audio_dir = tmp, clip_length = 3,
                              simulate = TRUE)
#> Simulating the cut of 2 clips...
#>   simulated: 2
clips[, c("clip_file", "clip_start", "call_start_in_clip", "status")]
#> # A tibble: 2 × 4
#>   clip_file                              clip_start call_start_in_clip status   
#>   <chr>                                       <dbl>              <dbl> <chr>    
#> 1 S1_20240101_200000_4.200s_boa_ran.wav        3.05              1.15  simulated
#> 2 S1_20240101_200000_10.100s_boa_ran.wav       9.3               0.800 simulated
if (requireNamespace("av", quietly = TRUE)) {
  clips <- annotations_to_clips(ann, out, audio_dir = tmp,
                                clip_length = 3)
  list.files(out, recursive = TRUE)
}
```
