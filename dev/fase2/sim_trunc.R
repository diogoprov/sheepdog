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
# Sem bootstrap do estagio 1: a pergunta e de vies (identificacao). Cada
# tarefa grava OUT_DIR/task_<id>.rds; uma rodada parada retoma.
#   Rscript dev/fase2/sim_trunc.R OUT_DIR [N_WORKERS] [N_SETS] [IDS]
#   Rscript dev/fase2/sim_trunc.R summary OUT_DIR      (tabela por cenario x braco)
if (commandArgs(TRUE)[1] == "summary") {
  fs <- Sys.glob(file.path(commandArgs(TRUE)[2], "task_*.rds"))
  r <- lapply(fs, readRDS)
  tab <- do.call(rbind, lapply(r, \(x) data.frame(
    type = x$task$type, arm = x$task$arm, r = x$task$r, error = !is.na(x$error),
    truth = x$truth$psi_bar, med = if (is.null(x$psi_bar)) NA else median(x$psi_bar),
    lo = if (is.null(x$psi_bar)) NA else quantile(x$psi_bar, .05),
    hi = if (is.null(x$psi_bar)) NA else quantile(x$psi_bar, .95),
    rhat = if (is.null(x$rhat)) NA else x$rhat, div = if (is.null(x$div)) NA else x$div,
    recall_top = x$truth$recall_top)))
  tab$bias <- tab$med - tab$truth
  tab$cover <- tab$lo <= tab$truth & tab$hi >= tab$truth
  s <- do.call(rbind, lapply(split(tab, list(tab$type, tab$arm)), \(d) data.frame(
    type = d$type[1], arm = d$arm[1], n = nrow(d), errors = sum(d$error),
    psi = round(mean(d$truth), 3), bias = round(mean(d$bias, na.rm = TRUE), 3),
    se = round(sd(d$bias, na.rm = TRUE) / sqrt(sum(!is.na(d$bias))), 3),
    cover90 = round(mean(d$cover, na.rm = TRUE), 2), width = round(mean(d$hi - d$lo, na.rm = TRUE), 3),
    rhat_gt = sum(d$rhat > 1.01, na.rm = TRUE), div = sum(d$div > 0, na.rm = TRUE),
    recall_top = round(mean(d$recall_top), 2))))
  print(s, row.names = FALSE)
  cat("criterio (|vies| <= 0,05) no braco B:",
      all(abs(s$bias[s$arm == "B"]) <= 0.05), "\n")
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
arms <- c("A", "B")
S <- readRDS("dev/fase2/inputs/simpsi_inputs.rds")
st <- S$st
dir.create(out, recursive = TRUE, showWarnings = FALSE)
mod <- cmdstan_model("dev/fase2/model_v1_2stage.stan", dir = out, quiet = TRUE)

grid <- expand.grid(arm = arms, r = seq_len(n_sets), type = scen, stringsAsFactors = FALSE)
grid$id <- seq_len(nrow(grid))
if (length(a) > 3) grid <- grid[grid$id %in% eval(parse(text = a[4])), ]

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
  } else {
    rb <- emis_trunc(x$b, x$labB, x$w, S$nb)
    dat$e0 <- rb$e0; dat$e1 <- rb$e1; lab <- x$labB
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
                  n_lab = sum(lab), prec_top = if (g$arm == "B") rb$prec else NA_real_)
  r$seconds <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  saveRDS(r, file)
}

tasks <- split(grid, grid$id)
cat(format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z", tz = "America/Campo_Grande"),
    "🚀 tarefas:", length(tasks), " workers:", workers, "\n")
done <- mclapply(tasks, run_task, mc.cores = workers, mc.preschedule = FALSE)
bad <- vapply(done, inherits, logical(1), "try-error")
cat(format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z", tz = "America/Campo_Grande"),
    "✅ tarefas:", length(tasks), " falhas:", sum(bad), "\n")
if (any(bad)) print(unique(unlist(lapply(done[bad], as.character))))
