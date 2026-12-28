# Item 2 do plano de 11/12/2026: o v1 identifica psi quando a verificacao so
# existe acima de um limiar? A rodada aleatoria do FrogNet e random_detections
# com limiar 0,5: so ha minutos verificados com score >= 0,5. Desenho no PLANO,
# "Verificacao so acima do limiar: desenho" (fixado antes de rodar).
#
# Banco de teste: a estrutura e os geradores calibrados do Curiango
# (sim_psi_core.R, simpsi_inputs.rds), cenarios ind e pers0. O "limiar" e o
# limite da faixa de cima (0,4); abaixo dele esta 47% da massa de f1, entao o
# teste e duro.
#   A (faixas): verificacao estratificada nas 5 faixas, como o ct12 (n12),
#     pesos N_b / n_b; emissoes por faixa (emis_bins). E a referencia.
#   B (truncado): verificacao so na faixa de cima, n_top minutos ao acaso
#     (pi = n_top / N_top); as faixas de baixo viram uma categoria so, com
#     f1 ~ 0: o modelo passa a descrever o canto detectavel acima do limiar
#     (theta' = theta x recall), e psi continua sendo a ocupacao.
#   C (faixas do FrogNet, 20/12/2026; PLANO-rodada-faixas-frognet.md,
#     "Dimensionamento"): o B (os mesmos 65 minutos da faixa de cima) mais n
#     minutos ao acaso em cada faixa abaixo do limiar (0,1-0,2, 0,2-0,3,
#     0,3-0,4) e m minutos ao acaso entre todos, que estimam a faixa censurada
#     (< 0,1). Emissoes nas 5 faixas (emis_bins), pesos N_b / n_b por faixa; a
#     censurada usa so os minutos ao acaso que caem nela (sem eles, so a
#     pseudo-contagem, como na regra do criterio 3). O limiar fica em 0,4: o
#     gerador so conhece faixas, e nao ha corte em 0,5.
#   C, desenhos novos (21/12/2026, decididos pelo Diogo em 20/12): n por
#     faixa vira um vetor de 3 (0,1-0,2; 0,2-0,3; 0,3-0,4). (i) n maior so em
#     0,1-0,2 (80 ou 160; 40 nas outras); (i') o orcamento do desenho n = 40
#     (120 minutos) repartido proporcional a N_b x sqrt(prec_b), com prec_b a
#     precisao verdadeira da faixa no gerador (no FrogNet ela e desconhecida e
#     viria de um piloto).
# Sem bootstrap do estagio 1: a pergunta e de vies (identificacao). Cada
# tarefa grava OUT_DIR/task_<id>.rds; uma rodada parada retoma.
#   Rscript dev/fase2/sim_trunc.R OUT_DIR [N_WORKERS] [N_SETS] [IDS] [ARMS] [M] [N] [D]
#     ARMS: "A,B" (padrao, a rodada de 12/12) ou "C"; M e N: vetores em R,
#     p. ex. "c(100)" e "c(10, 20, 40)" (alocacao igual). D: codigos de
#     desenho (posicao em `designs`), p. ex. "c(4, 5)"; se dado, substitui N.
#     Os ids de A e B sao os de 12/12; os do C saem do cenario, de m, do
#     desenho e do conjunto (sempre os mesmos).
#   Rscript dev/fase2/sim_trunc.R summary OUT_DIR      (tabela por cenario x braco x desenho x m)
if (commandArgs(TRUE)[1] == "summary") {
  fs <- Sys.glob(file.path(commandArgs(TRUE)[2], "task_*.rds"))
  r <- lapply(fs, readRDS)
  # tarefas de 20/12 nao tem d nem n_band: alocacao igual, d = posicao de n em c(10, 20, 40)
  n_band_of <- \(x) if (!is.null(x$task$n_band)) x$task$n_band else
    if (is.null(x$task$n) || is.na(x$task$n)) NA else paste(rep(x$task$n, 3), collapse = "/")
  d_of <- \(x) if (!is.null(x$task$d)) x$task$d else
    if (is.null(x$task$n) || is.na(x$task$n)) NA else match(x$task$n, c(10, 20, 40))
  tab <- do.call(rbind, lapply(r, \(x) data.frame(
    type = x$task$type, arm = x$task$arm, r = x$task$r, error = !is.na(x$error),
    d = d_of(x), n = n_band_of(x), m = if (is.null(x$task$m)) NA else x$task$m,
    f1_hat2 = if (is.null(x$truth$f1_hat)) NA else x$truth$f1_hat[2],
    f1_true2 = if (is.null(x$truth$f1_true)) NA else x$truth$f1_true[2],
    truth = x$truth$psi_bar, med = if (is.null(x$psi_bar)) NA else median(x$psi_bar),
    lo = if (is.null(x$psi_bar)) NA else quantile(x$psi_bar, .05),
    hi = if (is.null(x$psi_bar)) NA else quantile(x$psi_bar, .95),
    rhat = if (is.null(x$rhat)) NA else x$rhat, div = if (is.null(x$div)) NA else x$div,
    ess = if (is.null(x$ess)) NA else x$ess,
    recall_top = x$truth$recall_top)))
  tab$bias <- tab$med - tab$truth
  tab$cover <- tab$lo <= tab$truth & tab$hi >= tab$truth
  # convergiu: R-hat <= 1,01, ESS bulk >= 200 e nenhuma divergencia (a regra do criterio 3)
  tab$conv <- !tab$error & tab$rhat <= 1.01 & tab$ess >= 200 & tab$div == 0
  key <- paste(tab$type, tab$arm, tab$d, tab$m)
  s <- do.call(rbind, lapply(split(tab, key), \(d) data.frame(
    type = d$type[1], arm = d$arm[1], d = d$d[1], n_band = d$n[1], m = d$m[1],
    fits = nrow(d), errors = sum(d$error), conv = sum(d$conv, na.rm = TRUE),
    psi = round(mean(d$truth), 3), bias = round(mean(d$bias, na.rm = TRUE), 3),
    se = round(sd(d$bias, na.rm = TRUE) / sqrt(sum(!is.na(d$bias))), 3),
    bias_conv = round(mean(d$bias[d$conv %in% TRUE]), 3),
    cover90 = round(mean(d$cover, na.rm = TRUE), 2), width = round(mean(d$hi - d$lo, na.rm = TRUE), 3),
    rhat_max = round(max(d$rhat, na.rm = TRUE), 3), ess_min = round(min(d$ess, na.rm = TRUE)),
    rhat_gt = sum(d$rhat > 1.01, na.rm = TRUE), div = sum(d$div > 0, na.rm = TRUE),
    # f1 da faixa 0,1-0,2: media estimada (emis_bins) e a realizada nos conjuntos
    # (a "verdadeira"; so gravada nas tarefas de 21/12 em diante)
    f1_hat2 = round(mean(d$f1_hat2), 3), f1_true2 = round(mean(d$f1_true2), 3),
    recall_top = round(mean(d$recall_top), 2))))
  s <- s[order(s$arm, s$type, s$m, s$d), ]
  print(s, row.names = FALSE)
  if (any(s$arm == "B")) cat("criterio (|vies| <= 0,05) no braco B:",
                             all(abs(s$bias[s$arm == "B"]) <= 0.05), "\n")
  # C: o desenho (d, m) passa se |vies| <= 0,05 nos dois cenarios; minutos =
  # verificados abaixo do limiar (soma de n_b) mais m (os 65 de cima sao comuns)
  sc <- s[s$arm == "C", ]
  if (nrow(sc)) {
    ok <- do.call(rbind, lapply(split(sc, paste(sc$m, sc$d)), \(d) data.frame(
      d = d$d[1], n_band = paste(unique(d$n_band), collapse = " | "), m = d$m[1],
      minutos = max(vapply(strsplit(d$n_band, "/"), \(v) sum(as.integer(v)), 0)) + d$m[1],
      cenarios = paste(d$type, collapse = ","), vies = paste(d$bias, collapse = ", "),
      passa = nrow(d) == 2 && all(abs(d$bias) <= 0.05))))
    ok <- ok[order(ok$minutos, ok$d), ]
    cat("criterio do braco C (|vies| <= 0,05 em ind e pers0):\n"); print(ok, row.names = FALSE)
    if (any(ok$passa)) cat("menor desenho que passa: d =", ok$d[ok$passa][1], "m =", ok$m[ok$passa][1],
                           "(", ok$minutos[ok$passa][1], "minutos )\n") else cat("nenhum desenho passa\n")
  }
  quit(save = "no")
}
suppressPackageStartupMessages({library(parallel); library(cmdstanr)})
source("dev/fase2/emissions_bins_curiango.R")   # emis_bins
source("dev/fase2/sim_psi_core.R")

# ⚙️ Settings ----
# ==============================================================
a <- commandArgs(TRUE)
out <- a[1]
workers <- if (length(a) > 1) as.integer(a[2]) else 4L
n_sets <- if (length(a) > 2) as.integer(a[3]) else 20L
n_top <- 65L        # minutos verificados por especie na rodada do FrogNet (1.033 / 16)
a0 <- 0.5           # pseudo-contagem por categoria, como em emis_bins
scen <- c("ind", "pers0")
arms <- if (length(a) > 4) strsplit(a[5], ",")[[1]] else c("A", "B")
# braco C: niveis da grade (fixos, porque os ids saem da posicao neles) e o
# subconjunto a rodar
n_levels <- c(10L, 20L, 40L)     # minutos por faixa abaixo do limiar (alocacao igual, 20/12)
m_levels <- c(0L, 100L, 300L)    # minutos ao acaso para a faixa censurada
# desenhos do C: minutos nas faixas 0,1-0,2, 0,2-0,3 e 0,3-0,4. O codigo (a
# posicao aqui) entra no id, entao a lista so cresce no fim. 1-3: a grade de
# 20/12; 4-5: (i) de 21/12; 6: (i'), alocacao calculada em alloc_prop()
designs <- list(c(10L, 10L, 10L), c(20L, 20L, 20L), c(40L, 40L, 40L),
                c(80L, 40L, 40L), c(160L, 40L, 40L), "prop")
prop_budget <- 120L   # (i'): o orcamento do desenho 3 (3 x 40)
prop_min <- 10L       # (i'): minimo por faixa
prop_sets <- 20L      # (i'): conjuntos que dao N_b e prec_b medios por cenario (fixo, nao n_sets)
m_run <- if (length(a) > 5) eval(parse(text = a[6])) else m_levels
n_run <- if (length(a) > 6) eval(parse(text = a[7])) else n_levels
d_run <- if (length(a) > 7) eval(parse(text = a[8])) else match(n_run, n_levels)
stopifnot(all(m_run %in% m_levels), all(n_run %in% n_levels), all(d_run %in% seq_along(designs)))
S <- readRDS("dev/fase2/inputs/simpsi_inputs.rds")
st <- S$st
dir.create(out, recursive = TRUE, showWarnings = FALSE)
mod <- cmdstan_model("dev/fase2/model_v1_2stage.stan", dir = out, quiet = TRUE)

# A e B: a mesma grade (e os mesmos ids, que sao as sementes do Stan) de 12/12
grid <- expand.grid(arm = c("A", "B"), r = seq_len(n_sets), type = scen, stringsAsFactors = FALSE)
grid$id <- seq_len(nrow(grid)); grid$n <- NA_integer_; grid$m <- NA_integer_
grid <- grid[grid$arm %in% arms, ]

# 1. Conjunto: canto e faixas com as sementes do gerador (o mesmo conjunto
#    para os dois bracos), rotulos sorteados a parte
make_set <- function(type, r) withr::with_seed(5026 + 1000 * S$ids[[type]] + r, {
  par <- S$par[[type]]
  s <- simpsi_w(S, par); b <- simpsi_b(S, s$w, type, par)
  Nb <- tabulate(b, S$nb)
  # A: estratificado por faixa, como o ct12
  labA <- logical(S$N); wt <- rep(1, S$N)
  for (bb in seq_len(S$nb)) {
    cand <- which(b == bb)
    k <- cand[sample.int(length(cand), min(S$n12[bb], length(cand)))]
    labA[k] <- TRUE; wt[k] <- Nb[bb] / length(k)
  }
  # B: so a faixa de cima, ao acaso
  top <- which(b == S$nb)
  labB <- logical(S$N); labB[top[sample.int(length(top), min(n_top, length(top)))]] <- TRUE
  list(w = s$w, z = s$z, b = b, labA = labA, wt = wt, labB = labB, par = par)
})

# 1b. Sorteios do braco C, com semente propria por conjunto (A e B nao mudam).
#     Uma permutacao por faixa e uma dos minutos todos: os n_b e m primeiros,
#     entao os desenhos menores estao dentro dos maiores, faixa a faixa. n:
#     minutos nas faixas 0,1-0,2, 0,2-0,3 e 0,3-0,4 (um numero vale para as
#     tres); a sequencia de sorteios nao depende de n, entao as tarefas de
#     20/12 se repetem.
draws_C <- function(x, type, r, n, m) withr::with_seed(9026 + 1000 * S$ids[[type]] + r, {
  n <- rep_len(n, S$nb - 2L)
  Nb <- tabulate(x$b, S$nb)
  labC <- x$labB; lab_em <- x$labB; wt <- rep(1, S$N)
  top <- which(x$labB); wt[top] <- Nb[S$nb] / length(top)
  for (bb in 2:(S$nb - 1L)) {
    cand <- which(x$b == bb); cand <- cand[sample.int(length(cand))]
    k <- cand[seq_len(min(n[bb - 1L], length(cand)))]
    labC[k] <- TRUE; lab_em[k] <- TRUE; wt[k] <- Nb[bb] / length(k)
  }
  rnd <- sample.int(S$N)[seq_len(m)]
  labC[rnd] <- TRUE
  # a faixa censurada so tem os minutos ao acaso; os que caem em outras faixas
  # entram como verificados no estagio 2, mas nao nas emissoes (pesos de dois
  # quadros ficam fora desta simulacao)
  k1 <- rnd[x$b[rnd] == 1L]
  lab_em[k1] <- TRUE; wt[k1] <- Nb[1] / max(length(k1), 1L)
  list(labC = labC, lab_em = lab_em, wt = wt, n_cens = length(k1))
})

# 1c. Alocacao (i'): prop_budget minutos nas tres faixas de 0,1 a 0,4,
#     proporcional a N_b x sqrt(prec_b). N_b e prec_b (fracao de minutos com
#     canto na faixa, a precisao verdadeira) sao medias nos prop_sets
#     conjuntos do cenario, entao a alocacao e uma por cenario, fixa antes de
#     qualquer ajuste. Faixas abaixo de prop_min sobem para prop_min e o resto
#     e repartido de novo; arredondamento pelos maiores restos, somando prop_budget.
alloc_prop <- function(type) {
  bb <- 2:(S$nb - 1L)
  v <- vapply(seq_len(prop_sets), \(r) {
    x <- make_set(type, r)
    Nb <- tabulate(x$b, S$nb)[bb]
    c(Nb, tabulate(x$b[x$w == 1L], S$nb)[bb] / Nb)
  }, numeric(2 * length(bb)))
  Nb <- rowMeans(v[seq_along(bb), , drop = FALSE])
  prec <- rowMeans(v[length(bb) + seq_along(bb), , drop = FALSE])
  wgt <- Nb * sqrt(prec)
  fixed <- rep(FALSE, length(bb))
  repeat {
    raw <- ifelse(fixed, prop_min, (prop_budget - prop_min * sum(fixed)) * wgt / sum(wgt[!fixed]))
    if (!any(raw < prop_min & !fixed)) break
    fixed <- fixed | raw < prop_min
  }
  n <- floor(raw); left <- prop_budget - sum(n)
  up <- order(raw - n, decreasing = TRUE)[seq_len(left)]
  n[up] <- n[up] + 1
  list(n = as.integer(n), Nb = Nb, prec = prec, raw = raw)
}

# 1d. Grade do C: id = 1e5 + 1e4 x cenario + 1e3 x m + 100 x desenho + conjunto
#     (desenhos 1-3 sao os ids de 20/12; os novos nao colidem com eles)
if ("C" %in% arms) {
  gc <- expand.grid(arm = "C", r = seq_len(n_sets), d = d_run, m = m_run, type = scen,
                    stringsAsFactors = FALSE)
  gc$id <- 100000L + 10000L * match(gc$type, scen) + 1000L * match(gc$m, m_levels) +
    100L * gc$d + gc$r
  n_of <- list()
  for (ty in scen) for (dd in unique(gc$d)) n_of[[paste(ty, dd)]] <- if (identical(designs[[dd]], "prop")) {
    al <- alloc_prop(ty)
    cat(format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z", tz = "America/Campo_Grande"),
        "📐 alocacao (i')", ty, ": N_b =", round(al$Nb), " prec_b =", signif(al$prec, 3),
        " bruta =", round(al$raw, 2), " n_b =", al$n, "\n")
    al$n
  } else designs[[dd]]
  gc$n_band <- vapply(paste(gc$type, gc$d), \(k) paste(n_of[[k]], collapse = "/"), "")
  gc$n <- vapply(paste(gc$type, gc$d), \(k) n_of[[k]][1], 0L)
  grid$d <- rep(NA_integer_, nrow(grid)); grid$n_band <- rep(NA_character_, nrow(grid))
  grid <- rbind(grid, gc[names(grid)])
}
if (length(a) > 3 && a[4] != "all") grid <- grid[grid$id %in% eval(parse(text = a[4])), ]

# 2. Emissoes do braco B: duas categorias (abaixo / acima do limiar)
emis_trunc <- function(b, lab, w, nb) {
  hi <- b == nb
  prec <- mean(w[lab & hi])               # pi constante dentro da faixa
  n1 <- c(0, prec * sum(hi)); n0 <- c(sum(!hi), (1 - prec) * sum(hi))
  f1 <- (n1 + a0) / sum(n1 + a0); f0 <- (n0 + a0) / sum(n0 + a0)
  cat2 <- ifelse(hi, 2L, 1L)
  list(e0 = log(f0[cat2]), e1 = log(f1[cat2]), prec = prec)
}

run_task <- function(g) {
  file <- file.path(out, sprintf("task_%05d.rds", g$id))
  if (file.exists(file)) return(invisible(NULL))
  t0 <- Sys.time()
  x <- make_set(g$type, g$r)
  dat <- st[c("N_site", "N_occ", "first", "last", "P_psi", "X", "P_theta", "D", "adj")]
  if (g$arm == "A") {
    y <- rep(NA_integer_, S$N); y[x$labA] <- x$w[x$labA]
    rb <- emis_bins(x$b, x$labA, y, x$wt)
    dat$e0 <- log(rb$f0[x$b]); dat$e1 <- log(rb$f1[x$b]); lab <- x$labA
  } else if (g$arm == "B") {
    rb <- emis_trunc(x$b, x$labB, x$w, S$nb)
    dat$e0 <- rb$e0; dat$e1 <- rb$e1; lab <- x$labB
  } else {
    xc <- draws_C(x, g$type, g$r, as.integer(strsplit(g$n_band, "/")[[1]]), g$m)
    y <- rep(NA_integer_, S$N); y[xc$lab_em] <- x$w[xc$lab_em]
    rb <- emis_bins(x$b, xc$lab_em, y, xc$wt)
    dat$e0 <- log(rb$f0[x$b]); dat$e1 <- log(rb$f1[x$b]); lab <- xc$labC
  }
  dat$v <- ifelse(lab, x$w, -1L)
  dat$markov <- 1L; dat$night_re <- 0L; dat$N_night <- S$N_night; dat$night <- S$night
  wd <- tempfile("fit"); dir.create(wd); on.exit(unlink(wd, recursive = TRUE))
  r <- tryCatch({
    fit <- suppressWarnings(mod$sample(
      data = dat, chains = 2, parallel_chains = 1, iter_warmup = 500, iter_sampling = 500,
      adapt_delta = 0.95, seed = g$id, refresh = 0, output_dir = wd,
      show_messages = FALSE, show_exceptions = FALSE,
      init = \(chain_id) list(beta = rep(0, dat$P_psi), alpha = rep(0, dat$P_theta), rho = rep(0, 1),
                              sigma_night = numeric(0), u_night = numeric(0))))
    dr <- posterior::as_draws_matrix(fit$draws(c("beta", "theta_bar")))
    B <- dr[, grep("^beta\\[", colnames(dr)), drop = FALSE]
    sm <- as.data.frame(fit$summary(c("beta", "alpha", "rho", "psi_c", "theta_bar")))
    list(psi_bar = colMeans(plogis(st$X %*% t(B))), theta_bar = as.numeric(dr[, "theta_bar"]),
         rhat = max(sm$rhat, na.rm = TRUE), ess = min(sm$ess_bulk, na.rm = TRUE),
         div = sum(fit$diagnostic_summary(quiet = TRUE)$num_divergent), error = NA_character_)
  }, error = \(e) list(error = conditionMessage(e)))
  r$task <- g
  r$truth <- list(psi_bar = mean(plogis(S$lpsi0 + x$par[["dpsi"]])), z_bar = mean(x$z),
                  prev = mean(x$w), recall_top = mean(x$b[x$w == 1L] == S$nb),
                  n_lab = sum(lab), prec_top = if (g$arm == "B") rb$prec else NA_real_,
                  n_cens = if (g$arm == "C") xc$n_cens else NA_integer_,
                  f1_hat = if (g$arm == "C") rb$f1 else NULL,
                  # f1 realizada no conjunto (fracao do canto em cada faixa)
                  f1_true = if (g$arm == "C") tabulate(x$b[x$w == 1L], S$nb) / sum(x$w) else NULL)
  r$seconds <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  # escrita atomica: um arquivo parcial nunca passa por tarefa feita
  tmp <- paste0(file, ".tmp"); saveRDS(r, tmp); file.rename(tmp, file)
  cat(format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z", tz = "America/Campo_Grande"),
      if (is.na(r$error)) "✔️" else "❌", "tarefa", g$id, g$type, g$arm,
      if (g$arm == "C") g$n_band else "", g$m, "r", g$r,
      round(r$seconds / 60, 1), "min\n")
}

tasks <- split(grid, grid$id)
cat(format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z", tz = "America/Campo_Grande"),
    "🚀 tarefas:", length(tasks), " workers:", workers, "\n")
done <- mclapply(tasks, run_task, mc.cores = workers, mc.preschedule = FALSE)
bad <- vapply(done, inherits, logical(1), "try-error")
cat(format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z", tz = "America/Campo_Grande"),
    "✅ tarefas:", length(tasks), " falhas:", sum(bad), "\n")
if (any(bad)) print(unique(unlist(lapply(done[bad], as.character))))
