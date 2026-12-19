test_that("cell_status() separates reliable, absent and unreliable cells", {
  skip_if_not_installed("lme4")
  ex <- system.file("extdata", "example", "validation", package = "sheepdog")
  val <- suppressMessages(read_validations(list.files(ex, full.names = TRUE)))
  # o m4 e singular nestes dados; o aviso nao interessa aqui
  fit <- suppressWarnings(fit_calibration(
    val, calibration_models()$m4_species_x_site))
  st <- cell_status(fit, val, p_min = 0.95, min_n = 15)
  expect_identical(nrow(st), 8L * 4L)
  expect_true(all(st$status %in% c("reliable", "probably_absent",
                                   "unreliable")))
  # pse-pla e a especie dificil do exemplo: nunca chega a 0.95
  expect_true(all(st$status[st$species == "pse_pla"] != "reliable"))
  # celulas confiaveis tem limiar dentro da faixa revisada
  rel <- st[st$status == "reliable", ]
  expect_true(all(rel$threshold <= rel$max_confidence))
  # celulas sem TP revisado = provavelmente ausentes
  expect_true(all(st$status[st$n_tp == 0 & st$n_reviewed > 0] ==
                    "probably_absent"))
  core <- suggest_core_species(st)
  expect_false("pse_pla" %in% core)
  expect_true(all(c("boa_ran", "phy_cuv") %in% core))
})

test_that("suggest_core_species() needs no unreliable cell", {
  st <- tibble::tibble(
    species = c("a", "a", "b", "b", "c", "c"),
    status = c("reliable", "probably_absent", "reliable", "unreliable",
               "probably_absent", "probably_absent"))
  expect_identical(suggest_core_species(st), "a")
})

test_that("cell_status() includes extreme endpoints without extrapolation", {
  fit <- structure(list(), sheepdog_levels = list(site = "A", species = "sp"))
  seen <- NULL
  local_mocked_bindings(predict_tp = function(modelo, dados) {
    seen <<- dados$confidence
    dados$confidence
  })
  validations <- function(scores) tibble::tibble(
    site = factor("A"), species = factor("sp"),
    confidence = scores, tp = rep(1L, length(scores)))

  # A crossing above .99 used to be missed even though the maximum
  # reviewed score reached it (the Curiango regression).
  st <- cell_status(fit, validations(seq(.991, .9998, length.out = 20)),
                    p_min = .995)
  expect_identical(st$status, "reliable")
  expect_equal(st$threshold, .9998)
  expect_true(all(seen >= .991 & seen <= .9998))
  expect_true(all(c(.991, .9998) %in% seen))

  # Rounding the lower endpoint down used to report an unreviewed score.
  st <- cell_status(fit, validations(seq(.123, .127, length.out = 20)),
                    p_min = .12)
  expect_equal(st$threshold, .123)
  expect_true(all(seen >= .123 & seen <= .127))

  st <- cell_status(fit, validations(rep(.9998, 20)), p_min = .995)
  expect_equal(st$threshold, .9998)
  expect_equal(seen, .9998)

  st <- cell_status(fit, validations(rep(.994, 20)), p_min = .995)
  expect_identical(st$status, "unreliable")
  expect_true(is.na(st$threshold))
})

test_that("cell_status() separates cells with no detection and censuses (#198)", {
  fit <- structure(list(), sheepdog_levels = list(site = c("A", "B", "C"),
                                                  species = "sp"))
  # P(TP) = score: p_min = 0.9 is reached at 0.9
  local_mocked_bindings(predict_tp = function(modelo, dados) dados$confidence)
  val <- tibble::tibble(
    site = factor(c(rep("A", 8), rep("B", 5))), species = factor("sp"),
    confidence = c(seq(0.5, 0.95, length.out = 8), seq(0.5, 0.95, length.out = 5)),
    tp = c(rep(1L, 8), 1L, 1L, 1L, 1L, 0L))
  # A: 8 detections, all reviewed (a census); B: 20 detections, 5
  # reviewed; C: no detection at all
  det <- tibble::tibble(
    site = c(rep("A", 8), rep("B", 20)),
    species_code = "Genus species_sp",
    confidence = c(val$confidence[1:8], seq(0.5, 0.95, length.out = 20)))

  # Without the detections, every cell is unreliable (the reported bug)
  old <- cell_status(fit, val, p_min = 0.9, min_n = 15)
  expect_identical(old$status, rep("unreliable", 3))
  expect_identical(old$reason[old$site == "C"], "no reviewed clip")
  expect_false("n_detected" %in% names(old))
  expect_identical(suggest_core_species(old), character())

  st <- cell_status(fit, val, p_min = 0.9, min_n = 15, detections = det)
  expect_identical(st$n_detected, c(8L, 20L, 0L))
  expect_identical(st$status, c("reliable", "unreliable", "not_detected"))
  expect_identical(st$reason, c(
    "all detections reviewed; a true positive reaches p_min",
    "fewer than min_n reviewed clips",
    "no detection by the classifier"))
  # B is still unreliable, so the species stays out of the core
  expect_identical(suggest_core_species(st), character())
  expect_identical(suggest_core_species(st[st$site != "B", ]), "sp")

  # A census whose true positives all score below the threshold stays
  # unreliable, with its own reason
  val_low <- val
  val_low$tp[val_low$site == "A" & val_low$confidence >= 0.9] <- 0L
  st <- cell_status(fit, val_low, p_min = 0.9, min_n = 15, detections = det)
  expect_identical(st$status[1], "unreliable")
  expect_identical(st$reason[1],
                   "all detections reviewed; no true positive reaches p_min")

  # min_confidence drops low predictions before counting: with 0.6, A keeps
  # 6 of its 8 detections and B 15 of 20, and a warning flags that A has
  # more reviewed clips than detections
  expect_warning(
    st <- cell_status(fit, val, p_min = 0.9, min_n = 15, detections = det,
                      min_confidence = 0.6),
    "more reviewed clips than detections")
  expect_identical(st$n_detected, c(6L, 15L, 0L))
  expect_identical(st$status[1], "reliable")

  expect_error(cell_status(fit, val, detections = det[, 1:2]), "confidence")
  expect_error(cell_status(fit, val, detections = det, min_confidence = 2),
               "min_confidence")
})

test_that("cell_status() counts detections within the `by` cells", {
  fit <- structure(list(), sheepdog_levels = list(site = "A", species = "sp"))
  local_mocked_bindings(predict_tp = function(modelo, dados) dados$confidence)
  val <- tibble::tibble(site = factor("A"), species = factor("sp"),
                        confidence = c(0.95, 0.96), tp = 1L,
                        bin = factor(c("low", "low")))
  det <- tibble::tibble(site = "A", species_code = "sp",
                        confidence = c(0.95, 0.96, 0.5),
                        bin = c("low", "low", "high"))
  st <- cell_status(fit, val, p_min = 0.9, min_n = 15, by = "bin",
                    detections = det)
  # only the bins seen in the validations form cells
  expect_identical(as.character(st$bin), "low")
  expect_identical(st$n_detected, 2L)
  expect_identical(st$status, "reliable")
  expect_error(cell_status(fit, val, by = "bin", detections = det[, 1:3]),
               "bin")
})
