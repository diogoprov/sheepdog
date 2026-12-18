# Plot the inclusion rate of each group

Shows the inclusion rate of
[`inclusion_audit()`](https://provetelab.org/sheepdog/reference/inclusion_audit.md)
with its interval, by score band (or by the first `by` column) and
species, against the expected rate (dashed). Groups flagged `"above"` or
`"below"` are drawn in colour.

## Usage

``` r
plot_inclusion_audit(audit)
```

## Arguments

- audit:

  A tibble returned by
  [`inclusion_audit()`](https://provetelab.org/sheepdog/reference/inclusion_audit.md).

## Value

A `ggplot` object.

## See also

[`inclusion_audit()`](https://provetelab.org/sheepdog/reference/inclusion_audit.md).

## Examples

``` r
if (requireNamespace("ggplot2", quietly = TRUE)) {
  ex <- system.file("extdata", "example", package = "sheepdog")
  det <- read_selection_tables(file.path(ex, "birdnet"))
  val <- read_validation_tables(file.path(ex, "validation",
                                          "validation_by_clip_ARA.csv"))
  plot_inclusion_audit(inclusion_audit(val, det[det$site == "ARA", ]))
}
#> 4 combined table(s) and 0 per-audio table(s) found in 4 folder(s):
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/ARA: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/BAI: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/NHE: BirdNET_SelectionTable.txt
#>   - /home/runner/work/_temp/Library/sheepdog/extdata/example/birdnet/XAR: BirdNET_SelectionTable.txt
#> 7553 predictions read from 4 site(s).
#> 593 of 1753 prediction(s) checked in 24 group(s); 6 group(s) above and 7 below the expected rate.
```
