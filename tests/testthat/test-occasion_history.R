gravacoes <- function(site, days, from = "2024-01-01", time = "200000") {
  data.frame(site = site, source_audio = paste0(
    site, "_", format(as.Date(from) + days - 1, "%Y%m%d"), "_", time, ".wav"))
}

# historia minima com as colunas que occasion_history() le
historia <- function(site, species, days, detection, from = "2024-01-01") {
  data.frame(site = site, species = species,
             night = format(as.Date(from) + days - 1, "%Y%m%d"),
             n_detections = 1L, n_reliable = detection, detection = detection)
}

test_that("the example of issue #206 gives the history 1 0", {
  rec <- gravacoes("A", 1:18)
  det <- data.frame(site = "A", species_code = "Boana raniceps_boa-ran",
                    confidence = c(0.9, 0.8, 0.3),
                    begin_path = rec$source_audio[c(3, 7, 12)])
  thr <- data.frame(site = "A", species_folder = "boa_ran", threshold = 0.7)
  o <- occasion_history(threshold_history(det, thr), rec, block = 9)
  expect_named(o, c("site", "species", "occasion", "first_day", "last_day",
                    "days_recorded", "n_recordings", "n_detections",
                    "n_reliable", "detection"))
  expect_identical(o$detection, c(1L, 0L))
  expect_identical(o$days_recorded, c(9L, 9L))
  expect_identical(o$n_detections, c(2L, 1L))
  expect_identical(o$n_reliable, c(2L, 0L))
  expect_identical(o$first_day, as.Date(c("2024-01-01", "2024-01-10")))
  expect_identical(o$last_day, as.Date(c("2024-01-09", "2024-01-18")))
  expect_identical(history_matrix(o, "boa_ran"),
                   matrix(1:0, 1, dimnames = list("A", c("occasion_1",
                                                         "occasion_2"))))
})

test_that("block = 1 adds the recorded nights without a prediction", {
  rec <- rbind(gravacoes("A", 1:4), gravacoes("B", 1:2))
  o <- occasion_history(historia("A", "boa_ran", c(2, 3), c(1L, 0L)), rec)
  expect_identical(o$site, rep(c("A", "B"), c(4, 2)))
  # B nao teve predicao: 0, e nao ausente da tabela
  expect_identical(o$detection, c(0L, 1L, 0L, 0L, 0L, 0L))
})

test_that("start sets where the blocks begin", {
  rec <- rbind(gravacoes("A", 1:4), gravacoes("B", 4:7))
  h <- historia("B", "boa_ran", 4, 1L)
  por_sitio <- occasion_history(h, rec, block = 2)
  expect_identical(por_sitio$occasion[por_sitio$site == "B"], 1:2)
  expect_identical(por_sitio$first_day[por_sitio$site == "B"],
                   as.Date(c("2024-01-04", "2024-01-06")))
  por_data <- occasion_history(h, rec, block = 2, start = "date")
  b <- por_data[por_data$site == "B", ]
  expect_identical(b$occasion, 2:4)
  expect_identical(b$first_day, as.Date("2024-01-01") + c(2, 4, 6))
  expect_identical(b$days_recorded, c(1L, 2L, 1L))
  # sem dia gravado: NA na matriz
  expect_identical(unname(history_matrix(por_data, "boa_ran")),
                   rbind(c(0L, 0L, NA, NA), c(NA, 1L, 0L, 0L)))
})

test_that("occasions with fewer days than min_days are NA, detected or not", {
  rec <- gravacoes("A", c(1:3, 4, 7, 10:12))
  h <- historia("A", "boa_ran", c(4, 10), c(1L, 1L))
  expect_message(o <- occasion_history(h, rec, block = 3, min_days = 2),
                 "2 site x occasion")
  expect_identical(o$days_recorded, c(3L, 1L, 1L, 3L))
  expect_identical(o$detection, c(0L, NA, NA, 1L))
})

test_that("a cell without a threshold is never filled with zeros", {
  rec <- rbind(gravacoes("A", 1:4), gravacoes("B", 1:4))
  h <- rbind(historia("A", "boa_ran", 2, NA_integer_),
             historia("B", "boa_ran", 2, 1L))
  expect_message(o <- occasion_history(h, rec, block = 2),
                 "without a threshold")
  a <- o[o$site == "A", ]
  expect_identical(a$detection, c(NA_integer_, NA_integer_))
  expect_identical(a$n_reliable, c(NA_integer_, NA_integer_))
  expect_identical(a$n_detections, c(1L, 0L))
  expect_identical(o$detection[o$site == "B"], c(1L, 0L))
})

test_that("dawn_hour keeps a night together or gives calendar days", {
  rec <- rbind(gravacoes("A", 1), gravacoes("A", 2, time = "020000"))
  noite <- occasion_history(historia("A", "boa_ran", 1, 1L), rec)
  expect_identical(noite$n_recordings, 2L)
  dia <- occasion_history(historia("A", "boa_ran", 1:2, 1L), rec,
                          dawn_hour = 0)
  expect_identical(dia$n_recordings, c(1L, 1L))
  # noite da historia sem gravacao: erro, e nao perda silenciosa
  expect_error(occasion_history(historia("A", "boa_ran", 1:2, 1L), rec),
               "dawn_hour")
})

test_that("repeated recordings, factors and data.table do not change it", {
  rec <- gravacoes("A", 1:4)
  h <- historia("A", "boa_ran", 2, 1L)
  ref <- occasion_history(h, rec, block = 2)
  expect_identical(occasion_history(h, rbind(rec, rec), block = 2), ref)
  f <- transform(h, site = factor(site), species = factor(species),
                 night = as.integer(night))
  expect_identical(occasion_history(f, rec, block = 2), ref)
  skip_if_not_installed("data.table")
  expect_identical(occasion_history(data.table::as.data.table(h),
                                    data.table::as.data.table(rec),
                                    block = 2), ref)
})

test_that("one-day occasions keep every row of detection_history()", {
  ex <- system.file("extdata", "example", package = "sheepdog")
  h <- read.csv(file.path(ex, "nightly_detection_history.csv"),
                colClasses = c(night = "character"))
  noites <- unique(h[c("site", "night")])
  rec <- data.frame(site = noites$site,
                    source_audio = paste0(noites$site, "_", noites$night,
                                          "_200000.wav"))
  o <- occasion_history(h, rec)
  expect_identical(nrow(o), nrow(noites) * length(unique(h$species)))
  o$night <- format(o$first_day, "%Y%m%d")
  m <- merge(h, o, by = c("site", "species", "night"))
  expect_identical(nrow(m), nrow(h))
  expect_identical(m$detection.x, m$detection.y)
  expect_identical(sum(o$detection), sum(h$detection))
  # blocos conservam o esforco e as deteccoes
  b <- occasion_history(h, rec, block = 5)
  expect_identical(sum(b$days_recorded), nrow(o))
  expect_identical(sum(b$n_reliable), sum(h$n_reliable))
})

test_that("occasion_history() stops on bad input", {
  rec <- gravacoes("A", 1:4)
  h <- historia("A", "boa_ran", 2, 1L)
  expect_error(occasion_history(h, rec, block = 0), "block")
  expect_error(occasion_history(h, rec, block = 1.5), "block")
  expect_error(occasion_history(h, rec, block = 2, min_days = 3), "min_days")
  expect_error(occasion_history(h, rec, start = "week"), "should be one of")
  expect_error(occasion_history(h, rec, dawn_hour = 30), "dawn_hour")
  expect_error(occasion_history(h[-3], rec), "night")
  expect_error(occasion_history(h, rec["site"]), "source_audio")
  expect_error(occasion_history(h[0, ], rec), "no rows")
  expect_error(occasion_history(h, rec[0, ]), "no rows")
  expect_error(occasion_history(rbind(h, h), rec), "one row per")
  expect_error(occasion_history(transform(h, night = "x"), rec), "YYYYMMDD")
  expect_error(occasion_history(h, transform(rec, site = NA)), "missing sites")
  expect_error(
    occasion_history(h, rbind(rec, data.frame(site = "A",
                                              source_audio = "a.wav"))),
    "a.wav")
})

test_that("history_matrix() stops on bad input", {
  o <- data.frame(site = "A", species = "boa_ran", occasion = 1:2,
                  detection = 0:1)
  expect_error(history_matrix(o, "den_nan"), "not in")
  expect_error(history_matrix(o, c("a", "b")), "single character")
  expect_error(history_matrix(o[-3], "boa_ran"), "occasion")
  expect_error(history_matrix(rbind(o, o), "boa_ran"), "one row per")
})
