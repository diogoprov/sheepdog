# Read BirdNET selection tables

Finds the BirdNET selection tables (Raven format, tab-separated) under
`data_dir`, reads them and stacks them in one table. The site is the
name of the folder that contains the tables. The `output_` prefix of
BirdNET output folders is removed, so `output_UEM/` becomes site `UEM`.

## Usage

``` r
read_selection_tables(
  data_dir,
  table_pattern = "^BirdNET_SelectionTable\\.txt$",
  per_audio_pattern = "\\.BirdNET\\.selection\\.table\\.txt$",
  site_pattern = NULL,
  site_from = NULL
)
```

## Arguments

- data_dir:

  Character scalar, path to the root folder, searched recursively.

- table_pattern:

  Character scalar, regular expression for the file names of combined
  tables.

- per_audio_pattern:

  `NULL` or character scalar, regular expression for the file names of
  per-audio tables. `NULL` reads only combined tables.

- site_pattern:

  `NULL` or character scalar, regular expression with one capture group
  that takes the site from the name of the audio file in `Begin Path`,
  instead of from the folder of the table. For example,
  `"^[^_]+_([^_]+)_"` reads `Campus01` from
  `Campinas_Campus01_20261003_074339.flac`. Use the same pattern in
  [`list_recordings()`](https://provetelab.org/sheepdog/reference/list_recordings.md).

- site_from:

  `NULL` or one of `"table_folder"` and `"audio_folder"`: take the site
  from the folder of the selection table or from the folder of the audio
  file in `Begin Path`. `NULL` takes the folder of the table, with a
  message when the table of a site holds recordings from several
  folders. Cannot be combined with `site_pattern`.

## Value

A tibble (class `tbl_df`) with one row per prediction, the column `site`
first, followed by the standardised table columns. The columns
`begin_time`, `end_time`, `species_code`, `confidence`, `begin_path` and
`file_offset` are required.

## Details

BirdNET-Analyzer writes the Raven selection tables in one of two ways,
and both are read:

- **one table for all recordings**, `BirdNET_SelectionTable.txt`. Since
  version 3.0 this is what the Batch analysis tab writes by default, for
  all the recordings of the folder analysed; version 2.4 wrote it only
  when "Combine selection tables" was checked. In this table,
  `Begin Time (s)` keeps counting from the first recording to the last,
  and the time within a recording is in `File Offset (s)`, which is the
  column sheepdog uses to place a detection;

- **one table per recording**, named
  `<audio file>.BirdNET.selection.table.txt`: the default of version
  2.4, and of version 3.0 when "Split tables by input file" is checked
  (`--split_tables` on the command line). The tables of a folder are
  stacked in the order of their file names, and the `Selection` column
  is renumbered from 1, as in the combined table.

By default the site is the folder of the table. Run BirdNET once per
site, so that the tables of each site end up in their own folder:
per-audio tables in subfolders of a site folder would be read as
separate sites. A folder that holds a combined table is read from it
alone, and its per-audio tables are ignored, with a message.

When BirdNET-Analyzer 3.0 analyses a folder with one subfolder per site,
it writes one table for all of them, and the site has to come from the
recordings instead: `site_from = "audio_folder"` takes it from the
folder of the audio file of each prediction (`Begin Path`), and
`site_pattern` from the name of the audio file. When the table of a site
holds recordings from several folders and neither is given, a message
says so; set `site_from = "table_folder"` when those folders belong to
one site (e.g. memory cards or nights).

Do not mix tables written by BirdNET-Analyzer 2.4 and 3.0: the two score
recordings differently. A warning is given when `data_dir` holds the
settings files of both (`BirdNET_analysis_params.csv` of 2.4,
`birdnet.analyze-params.csv` of 3.0).

Column names are standardised to lower case without units or
punctuation, e.g. `Begin Time (s)` becomes `begin_time` and
`File Offset (s)` becomes `file_offset`.

## Examples

``` r
ex <- system.file("extdata", "example", package = "sheepdog")
# one folder per site, each with a combined BirdNET_SelectionTable.txt
list.files(file.path(ex, "birdnet"), recursive = TRUE)
#> [1] "ARA/BirdNET_SelectionTable.txt" "BAI/BirdNET_SelectionTable.txt"
#> [3] "NHE/BirdNET_SelectionTable.txt" "XAR/BirdNET_SelectionTable.txt"
det <- read_selection_tables(file.path(ex, "birdnet"))
#> 4 combined table(s) and 0 per-audio table(s) found in 4 folder(s):
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/ARA: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/BAI: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/NHE: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/XAR: BirdNET_SelectionTable.txt
#> 7553 predictions read from 4 site(s).
det[1:3, c("site", "species_code", "confidence", "begin_path",
           "file_offset")]
#> # A tibble: 3 × 5
#>   site  species_code                 confidence begin_path           file_offset
#>   <chr> <chr>                             <dbl> <chr>                      <dbl>
#> 1 ARA   Boana raniceps_boa-ran            0.504 "N:\\pam\\audio\\AR…          57
#> 2 ARA   Dendropsophus nanus_den-nan       0.372 "N:\\pam\\audio\\AR…          66
#> 3 ARA   Leptodactylus fuscus_lep-fus      0.267 "N:\\pam\\audio\\AR…         150
```
