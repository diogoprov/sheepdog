#' Read BirdNET selection tables
#'
#' Finds the BirdNET selection tables (Raven format, tab-separated) under
#' `data_dir`, reads them and stacks them in one table. The site is the name
#' of the folder that contains the tables. The `output_` prefix of BirdNET
#' output folders is removed, so `output_UEM/` becomes site `UEM`.
#'
#' BirdNET-Analyzer writes the Raven selection tables in one of two ways,
#' and both are read:
#'
#' - **one table for all recordings**, `BirdNET_SelectionTable.txt`. Since
#'   version 3.0 this is what the Batch analysis tab writes by default, for
#'   all the recordings of the folder analysed; version 2.4 wrote it only
#'   when "Combine selection tables" was checked. In this table,
#'   `Begin Time (s)` keeps counting from the first recording to the last,
#'   and the time within a recording is in `File Offset (s)`, which is the
#'   column sheepdog uses to place a detection;
#' - **one table per recording**, named
#'   `<audio file>.BirdNET.selection.table.txt`: the default of version
#'   2.4, and of version 3.0 when "Split tables by input file" is checked
#'   (`--split_tables` on the command line). The tables of a folder are
#'   stacked in the order of their file names, and the `Selection` column
#'   is renumbered from 1, as in the combined table.
#'
#' By default the site is the folder of the table. Run BirdNET once per
#' site, so that the tables of each site end up in their own folder:
#' per-audio tables in subfolders of a site folder would be read as separate
#' sites. A folder that holds a combined table is read from it alone, and
#' its per-audio tables are ignored, with a message.
#'
#' When BirdNET-Analyzer 3.0 analyses a folder with one subfolder per site,
#' it writes one table for all of them, and the site has to come from the
#' recordings instead: `site_from = "audio_folder"` takes it from the folder
#' of the audio file of each prediction (`Begin Path`), and `site_pattern`
#' from the name of the audio file. When the table of a site holds
#' recordings from several folders and neither is given, a message says so;
#' set `site_from = "table_folder"` when those folders belong to one site
#' (e.g. memory cards or nights).
#'
#' Do not mix tables written by BirdNET-Analyzer 2.4 and 3.0: the two score
#' recordings differently. A warning is given when `data_dir` holds the
#' settings files of both (`BirdNET_analysis_params.csv` of 2.4,
#' `birdnet.analyze-params.csv` of 3.0).
#'
#' Column names are standardised to lower case without units or punctuation,
#' e.g. `Begin Time (s)` becomes `begin_time` and `File Offset (s)` becomes
#' `file_offset`.
#'
#' @param data_dir Character scalar, path to the root folder, searched
#'   recursively.
#' @param table_pattern Character scalar, regular expression for the file
#'   names of combined tables.
#' @param per_audio_pattern `NULL` or character scalar, regular expression
#'   for the file names of per-audio tables. `NULL` reads only combined tables.
#' @param site_pattern `NULL` or character scalar, regular expression with
#'   one capture group
#'   that takes the site from the name of the audio file in `Begin Path`,
#'   instead of from the folder of the table. For example,
#'   `"^[^_]+_([^_]+)_"` reads `Campus01` from
#'   `Campinas_Campus01_20261003_074339.flac`. Use the same pattern in
#'   [list_recordings()].
#' @param site_from `NULL` or one of `"table_folder"` and `"audio_folder"`:
#'   take the site from the folder of the selection table or from the folder
#'   of the audio file in `Begin Path`. `NULL` takes the folder of the
#'   table, with a message when the table of a site holds recordings from several
#'   folders. Cannot be combined with `site_pattern`.
#'
#' @return A tibble (class `tbl_df`) with one row per prediction, the
#'   column `site` first, followed by the standardised table columns. The
#'   columns `begin_time`, `end_time`, `species_code`, `confidence`,
#'   `begin_path` and `file_offset` are required.
#' @examples
#' ex <- system.file("extdata", "example", package = "sheepdog")
#' # one folder per site, each with a combined BirdNET_SelectionTable.txt
#' list.files(file.path(ex, "birdnet"), recursive = TRUE)
#' det <- read_selection_tables(file.path(ex, "birdnet"))
#' det[1:3, c("site", "species_code", "confidence", "begin_path",
#'            "file_offset")]
#' @export
read_selection_tables <- function(data_dir,
                                  table_pattern = "^BirdNET_SelectionTable\\.txt$",
                                  per_audio_pattern = "\\.BirdNET\\.selection\\.table\\.txt$",
                                  site_pattern = NULL,
                                  site_from = NULL) {
  check_string(data_dir, "data_dir")
  check_string(table_pattern, "table_pattern")
  check_string(per_audio_pattern, "per_audio_pattern", null_ok = TRUE)
  check_string(site_pattern, "site_pattern", null_ok = TRUE)
  site_from <- check_site_from(site_from, site_pattern)
  sources <- find_selection_tables(data_dir, table_pattern, per_audio_pattern)
  if (length(sources) == 0) {
    others <- list.files(data_dir, pattern = "(?i)selection.?table.*\\.txt$",
                         recursive = TRUE)
    hint <- if (length(others) > 0) {
      paste0("\n", length(others), " other selection table(s) found, e.g. ",
             others[1], ". Set `table_pattern` (combined tables) or ",
             "`per_audio_pattern` (one table per audio file) to match them.")
    } else ""
    stop("No selection table found in ", data_dir, " matching ",
         table_pattern,
         if (!is.null(per_audio_pattern)) paste0(" or ", per_audio_pattern),
         hint)
  }

  predictions <- imap(sources, function(files, folder) {
    tb <- read_site_tables(files)
    if (is.null(tb)) return(NULL)
    mutate(tb, site = str_remove(basename(folder), "^output_?"), .before = 1)
  }) |>
    list_rbind()

  if (is.null(predictions) || nrow(predictions) == 0) {
    stop("No prediction read - were all the tables found empty?")
  }
  check_confidence(predictions$confidence, "Confidence")
  if (!is.null(site_pattern)) {
    predictions$site <- site_from_name(predictions$begin_path, site_pattern)
  } else if (identical(site_from, "audio_folder")) {
    predictions$site <- site_from_folder(predictions$begin_path)
  } else if (is.null(site_from)) {
    note_several_audio_folders(predictions)
  }
  warn_mixed_versions(data_dir)
  message(nrow(predictions), " predictions read from ",
          n_distinct(predictions$site), " site(s).")
  predictions
}

#' Check `site_from`
#'
#' @param site_from `NULL` or character scalar.
#' @param site_pattern `NULL` or character scalar.
#' @return `site_from`, unchanged.
#' @noRd
check_site_from <- function(site_from, site_pattern) {
  if (is.null(site_from)) return(NULL)
  if (!is.character(site_from) || length(site_from) != 1 ||
      !site_from %in% c("table_folder", "audio_folder")) {
    stop("`site_from` must be NULL, \"table_folder\" or \"audio_folder\".",
         call. = FALSE)
  }
  if (!is.null(site_pattern)) {
    stop("Give `site_pattern` or `site_from`, not both.", call. = FALSE)
  }
  site_from
}

#' Tell when the table of a site holds recordings from several folders
#'
#' BirdNET-Analyzer 3.0 writes one table for all the recordings of the
#' folder analysed, so a folder with one subfolder per site gives one table
#' and, read by the folder of the table, one site. The folders may also be
#' memory cards or nights of one site, so this is a message, not a warning.
#'
#' @param predictions Tibble with `site` and `begin_path`.
#' @return `NULL`, invisibly; called for the message.
#' @noRd
note_several_audio_folders <- function(predictions) {
  folders <- basename(dirname(str_replace_all(predictions$begin_path,
                                              fixed("\\"), "/")))
  ok <- !is.na(folders) & !folders %in% c(".", "", "/")
  by_site <- split(folders[ok], predictions$site[ok])
  by_site <- lapply(by_site, unique)
  several <- by_site[lengths(by_site) > 1]
  if (length(several) == 0) return(invisible(NULL))
  ex <- several[[1]]
  message("The selection tables of site(s) ",
          paste(names(several), collapse = ", "), " hold recordings from ",
          "several folders (e.g. ", length(ex), " folders for ",
          names(several)[1], ": ", paste(utils::head(ex, 3), collapse = ", "),
          if (length(ex) > 3) ", ...", "). BirdNET-Analyzer 3.0 writes one ",
          "table for all the recordings of the folder analysed. If each ",
          "folder is a site, set `site_from = \"audio_folder\"` (or ",
          "`site_pattern`); if the folders belong to one site, set ",
          "`site_from = \"table_folder\"` to drop this message.")
  invisible(NULL)
}

#' Warn when the results of BirdNET-Analyzer 2.4 and 3.0 are mixed
#'
#' Each version writes its settings file under its own name next to the
#' results.
#'
#' @param data_dir Character scalar, root folder searched recursively.
#' @return `NULL`, invisibly; called for the warning.
#' @noRd
warn_mixed_versions <- function(data_dir) {
  old <- list.files(data_dir, "^BirdNET_analysis_params\\.csv$",
                    recursive = TRUE)
  new <- list.files(data_dir, "^birdnet\\.analyze-params\\.csv$",
                    recursive = TRUE)
  if (length(old) > 0 && length(new) > 0) {
    warning(data_dir, " holds results of BirdNET-Analyzer 2.4 (",
            old[1], ") and 3.0 (", new[1], "). The two versions score ",
            "recordings differently: do not mix their selection tables.",
            call. = FALSE)
  }
  invisible(NULL)
}

#' List the selection tables of each folder
#'
#' Takes the combined table of a folder when there is one, otherwise its
#' per-audio tables.
#'
#' @param data_dir Character scalar, root folder searched recursively.
#' @param table_pattern Character scalar, regular expression for the file
#'   names of combined tables.
#' @param per_audio_pattern Character scalar or `NULL`, regular expression for
#'   the file names of per-audio tables.
#' @return A list named by folder, each element a character vector of table
#'   paths, ordered by folder name.
#' @noRd
find_selection_tables <- function(data_dir, table_pattern, per_audio_pattern) {
  combined <- list.files(data_dir, pattern = table_pattern,
                         recursive = TRUE, full.names = TRUE)
  per_audio <- if (is.null(per_audio_pattern)) character() else
    list.files(data_dir, pattern = per_audio_pattern,
               recursive = TRUE, full.names = TRUE)
  per_audio <- setdiff(per_audio, combined)

  combined_dirs <- dirname(combined)
  ignored <- per_audio[dirname(per_audio) %in% combined_dirs]
  if (length(ignored) > 0) {
    message(length(ignored), " per-audio table(s) ignored in folder(s) ",
            "that also hold a combined table: ",
            paste(unique(dirname(ignored)), collapse = ", "))
  }
  per_audio <- setdiff(per_audio, ignored)

  sources <- c(split(combined, combined_dirs),
               split(sort(per_audio), dirname(sort(per_audio))))
  if (length(sources) == 0) return(sources)

  message(length(combined), " combined table(s) and ", length(per_audio),
          " per-audio table(s) found in ", length(sources), " folder(s):")
  iwalk(sources, \(x, folder) message("  - ", folder, ": ",
                                     if (length(x) == 1) basename(x) else
                                       paste(length(x), "per-audio tables")))
  sources[order(names(sources))]
}

#' Read the selection tables of one folder
#'
#' Reads one combined table, or stacks several per-audio tables with the
#' `selection` column renumbered, as in the combined table. Empty files are
#' skipped with a warning.
#'
#' @param files Character vector of table paths from one folder.
#' @return A tibble of predictions, or `NULL` when every file is empty.
#' @noRd
read_site_tables <- function(files) {
  empty <- file.size(files) == 0
  if (any(empty)) {
    warning("Empty table(s) skipped: ",
            paste(files[empty], collapse = ", "))
  }
  files <- files[!empty]
  if (length(files) == 0) return(NULL)
  if (length(files) == 1) return(read_selection_table(files))

  # read everything as text and convert afterwards: a table without
  # predictions has only the header, and readr would guess other types for it
  tb <- map(files, read_selection_table, as_text = TRUE) |>
    list_rbind() |>
    type_convert(col_types = cols(), na = c("", "NA"))
  if ("selection" %in% names(tb)) tb$selection <- seq_len(nrow(tb))
  tb
}

#' Read one selection table and standardise its column names
#'
#' Names become lower case, without units or punctuation, with spaces
#' replaced by `_`.
#'
#' @param path Character scalar, path to a tab-separated selection table.
#' @param as_text Logical scalar; if `TRUE`, read every column as character.
#' @return A tibble with standardised column names; errors when a required
#'   column is missing.
#' @noRd
read_selection_table <- function(path, as_text = FALSE) {
  tb <- read_tsv(path, show_col_types = FALSE,
                 col_types = if (as_text) cols(.default = col_character()),
                 na = c("", "NA"), progress = FALSE)

  names(tb) <- standardise_names(names(tb))

  required <- c("begin_time", "end_time", "species_code",
                "confidence", "begin_path", "file_offset")
  absent <- setdiff(required, names(tb))
  if (length(absent) > 0) {
    stop("Table ", path, " lacks the columns: ",
         paste(absent, collapse = ", "),
         "\nColumns found: ", paste(names(tb), collapse = ", "))
  }
  tb
}

#' Standardise the column names of a Raven table
#'
#' Lower case, without units or punctuation, with spaces replaced by `_`:
#' `Begin Time (s)` becomes `begin_time`.
#'
#' @param x Character vector of column names.
#' @return Character vector of standardised names.
#' @noRd
standardise_names <- function(x) {
  x |>
    str_to_lower() |>
    str_remove_all("\\((s|hz)\\)") |>
    str_trim() |>
    str_replace_all("[^a-z0-9]+", "_") |>
    str_remove("_$")
}
