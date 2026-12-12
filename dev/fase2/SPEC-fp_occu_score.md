# Especificação do `fp_occu_score()` para o crywolf

Rascunho de 12/12/2026, item 3 do plano de 11/12/2026. Descreve o que o
crywolf recebe quando o v1 de dois estágios cumprir os três critérios
(`PLANO-v1-markov.md`, "Critério para levar o v1 de dois estágios ao
crywolf"). Até lá, nada vai ao `~/GitHub/crywolf`: este documento é a
proposta que a sessão do crywolf vai ler, discutir e adaptar às
convenções do pacote. Os nomes de argumentos são sugestões.

## O que o modelo faz

Ocupação com falsos positivos que usa o **score** de cada ocasião em vez de
um limiar. O alvo é ψ, a ocupação por sítio-noite, como em `fp_occu()`,
`fp_occu_ms()` e `fp_occu_dyn()` (decisão de 21/11/2026). Não é um modelo
da prevalência de minutos com canto: ela sai cerca de 1,4 vez a referência
por desenho no Curiango, porque as emissões não são independentes dado o
estado de canto. A simulação mostrou que isso não enviesa ψ.

Para cada sítio-noite i e ocasião t (um minuto ou um arquivo):

* z_i ~ Bernoulli(ψ_i), com logit(ψ_i) = X_i β;
* w_it | z_i = 1 ~ Bernoulli(θ_it), com logit(θ_it) = D_it α + ρ w_i,t−1
  quando a ocasião anterior é o passo imediatamente antes (Markov de
  primeira ordem); w_it = 0 quando z_i = 0;
* o score s_it tem densidade f₁ quando w_it = 1 e f₀ quando w_it = 0;
* ocasiões verificadas fixam w_it (positivo → 1, negativo → 0).

A verossimilhança de cada sítio-noite soma sobre a cadeia de w pelo
algoritmo forward (`model_v1_2stage.stan`, `site_lik_markov()`).

## Dois estágios

**Estágio 1, emissões.** f₀ e f₁ são constantes por faixa de score (no
Curiango, < 0,1 censurado, 0,1–0,2, 0,2–0,3, 0,3–0,4, ≥ 0,4;
`emissions_bins_curiango.R`). Em cada faixa b:

* a precisão é a fração ponderada (Hájek, pesos 1/π) de positivos entre as
  ocasiões verificadas da faixa;
* o canto da faixa é a precisão vezes o número de ocasiões da faixa no
  censo; f₁(b) vem dele, f₀(b) do resto, cada um com 0,5 de pseudo-contagem.

Só a razão f₁/f₀ por faixa importa no estágio 2 (a largura da faixa se
cancela). A incerteza do estágio 1 vem de um bootstrap por sítio-noite
(sorteio com reposição dos sítio-noites do censo, emissões refeitas em cada
réplica, pesos fixos).

**Estágio 2, ocupação.** Com as emissões de cada réplica fixas, o modelo
Stan estima β, α e ρ. Os draws das réplicas são agrupados. Na cobertura de
ψ (critério 2), o bootstrap respondeu por um quarto a metade da variância
de ψ̄; sem ele o intervalo fica estreito demais.

## Entradas, a partir do export do sheepdog

O esquema 1.4 ou mais novo já tem tudo, lido por `fp_read_sheepdog()`:

| Tabela | Uso |
|---|---|
| `occasions` | o censo: todas as ocasiões de cada sítio, com `night`, `start` e `duration` para ordenar e marcar a adjacência |
| `scores` | `max_score` por ocasião e espécie; ocasião sem linha = abaixo de `min_confidence`, a faixa censurada |
| `validation` | `verdict`, `sampling_mode`, `inclusion_prob`, `review_scope`; só desenhos com π conhecido (`random_detections`, `random_recordings`, `score_bands`); `top` fica de fora |
| `schema.json` | `classifier`, `min_confidence`, `validation_design` (limiar e estratos), espécies |

Uma espécie por ajuste.

## API proposta

```r
em <- fp_emissions(x, species = "boa_ran",
                   breaks = c(0.1, 0.2, 0.3, 0.4),
                   n_boot = 20, seed = 2026)
fit <- fp_occu_score(x, emissions = em, species = "boa_ran",
                     occ = ~ habitat, call = ~ hour,
                     markov = "start", random_night = FALSE,
                     chains = 2, iter_warmup = 1000, iter_sampling = 1000)
```

* `fp_emissions()`: estágio 1. Devolve f₀, f₁, a precisão e o n efetivo por
  faixa e as réplicas do bootstrap. Para com erro quando uma faixa não tem
  ocasião verificada com π > 0: a razão f₁/f₀ dessa faixa não é
  identificada pelo desenho (ver "Limites", item 1).
* `fp_occu_score()`: estágio 2, um ajuste por réplica, draws agrupados.
  `occ` para ψ, `call` para θ, `markov` com a coluna que ordena as
  ocasiões, `random_night` para o efeito aleatório da noite do calendário
  em θ (já existe no Stan, `night_re`).
* Métodos: `print()`, `summary()`, `as_draws_df()`, `fp_sites()` (ψ e
  P(z = 1) por sítio-noite) e `fp_ppc()` (as PPCs do Curiango: número de
  ocasiões por faixa, noites com alguma ocasião alta, ocasiões altas
  vizinhas de outras).
* Experimental, como `fp_state_draws()` e `fp_occu_ms_dyn()`.

## Limites conhecidos

1. **A verificação precisa cobrir as faixas de score usadas.** Uma faixa
   sem ocasião verificada com π > 0 não tem a razão f₁/f₀ identificada. A
   simulação de 12/12/2026 (`sim_trunc.R`, PLANO, "Verificação só acima do
   limiar") mede o que acontece quando a verificação só existe acima de um
   limiar e as faixas de baixo viram uma categoria só: o viés de ψ̄ foi de
   −0,15 num cenário e −0,01 no outro, conforme o score se repita ou não
   dentro de um surto de canto. Por isso `fp_emissions()` deve parar
   quando uma faixa usada não tiver verificação, em vez de supor precisão
   zero, e a documentação deve pedir verificação em toda a faixa de
   scores (`score_bands` ou `random_detections` com limiar baixo).
2. **θ heterogêneo entre sítio-noites enviesa ψ** (−0,16 na simulação
   `hett`). `random_night` cobre só a variação entre noites do calendário.
3. **As emissões são do classificador e da versão que pontuaram.** Trocar
   de classificador, de modelo base (BirdNET 2.4 para 3.0, que pontua
   diferente) ou de retreino pede emissões novas e verificação nova.
4. **O desenho `top` não serve:** a inclusão depende do score sem π
   conhecido. PPS com π conhecido serve (decisão de 13/11/2026).
5. **Uma espécie por vez.** Confusão entre espécies não é modelada, como
   em `fp_occu_ms()`.

## Evidência de validação

| Critério | Situação |
|---|---|
| 1. Concordância com a referência por desenho (Curiango) | passa no limite (21/11/2026) |
| 2. Cobertura de ψ̄ com o bootstrap do estágio 1 | cumprido (22/11/2026): cobertura de 90% de 0,88 a 0,94, \|viés\| ≤ 0,01 |
| 3. Segundo conjunto (FrogNet) | pendente; a rodada aleatória só verifica scores ≥ 0,5, então testa o encanamento, a PPC e o critério 1 restrito, não o viés de ψ (PLANO, 12/12/2026) |

Arquivos de referência: `model_v1_2stage.stan`, `emissions_bins_curiango.R`,
`emissions_bins_boot.R`, `pool_2stage_boot.R`, `run_simpsi_boot.R`,
`sim_psi_core.R`.
