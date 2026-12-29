# Site x occasion matrix of one species

The detection history of a species in the wide format that occupancy
models read, with one row per site and one column per occasion.

## Usage

``` r
history_matrix(x, species)
```

## Arguments

- x:

  A data frame (or tibble), the output of
  [`occasion_history()`](https://provetelab.org/sheepdog/reference/occasion_history.md).

- species:

  Character scalar, the species code, as in the column `species` of `x`.

## Value

An integer matrix with 1 (detection), 0 (non-detection) and `NA` (no
recorded day, too few recorded days, or no threshold). The row names are
the sites and the column names are `occasion_1`, `occasion_2`, and so
on.

## Details

Every site of `x` has a row, also those where the species was never
detected. With `start = "site"` in
[`occasion_history()`](https://provetelab.org/sheepdog/reference/occasion_history.md),
a column holds different dates at different sites.

## See also

[`occasion_history()`](https://provetelab.org/sheepdog/reference/occasion_history.md)

## Examples

``` r
occasions <- data.frame(site = c("A", "A", "B"), species = "boa_ran",
                        occasion = c(1, 2, 1), detection = c(1, 0, 0))
history_matrix(occasions, "boa_ran")
#>   occasion_1 occasion_2
#> A          1          0
#> B          0         NA
```
