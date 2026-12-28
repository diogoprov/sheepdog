# Rodada `score_bands` abaixo de 0,5 no FrogNet: plano

Escrito em 19/12/2026, antes de qualquer sorteio ou simulação desta rodada.
Os dados do FrogNet são privados: o script do sorteio, o manifesto e os
resultados ficam em `frognetUFMS/analysis`. Aqui entram só o desenho, as
regras e os vereditos de passa ou não passa.

## Por que esta rodada

A rodada aleatória do FrogNet que está com o Massao é `random_detections`
com limiar 0,5. Ela só verifica ocasiões com score ≥ 0,5. Em `sim_trunc.R`
(12/12/2026), verificar só a faixa de cima enviesou o ψ̄ do v1 em −0,15 no
cenário `ind`, com cobertura 0. A verificação por faixas não teve viés.
Por isso, com a rodada atual o critério 3 testa só:

- o encanamento;
- a convergência;
- a PPC;
- o critério 1 restrito.

O ψ do FrogNet fica lido como ocupação com canto detectável acima de 0,5.
Esta rodada existe para testar ψ como ocupação. Para isso, o estágio 1
precisa ver o canto também abaixo de 0,5, com probabilidade de inclusão
conhecida.

## O que a rodada precisa observar

O estágio 1 do v1 estima as emissões por faixa: P(faixa | canto) e
P(faixa | sem canto). A faixa é a do **maior score da espécie na
ocasião**. Para estimar essas emissões abaixo de 0,5, cada ocasião sorteada
precisa de:

1. a faixa da ocasião (pelo maior score), conhecida antes do sorteio;
2. o estado da ocasião: se a espécie cantou ou não no minuto. Esse é o w
   do modelo, e não o veredito de uma janela de 3 s;
3. a probabilidade de inclusão da ocasião.

Uma janela negativa não prova que a espécie não cantou no minuto. Por isso
a revisão é do **minuto inteiro**, como nos minutos verificados do
Curiango.

## Desenho proposto

| Item | Proposta |
|---|---|
| Ocasião | gravação de 1 min, das 16 h às 6 h, como na regra do critério 3 |
| Faixa da ocasião | maior score da espécie na ocasião, em `scores` do export |
| Faixas sorteadas | 0,1–0,3 e 0,3–0,5. Elas podem ser juntadas depois na faixa 0,1–0,5 da regra do critério 3, porque π é conhecido por subfaixa |
| Estrato | sítio × espécie × faixa (7 × 16 × 2 = até 224 estratos) |
| Número por estrato | `n_top` a definir pela simulação de dimensionamento (abaixo) |
| Faixa censurada (< 0,1, ocasião sem predição) | sorteio à parte: minutos ao acaso entre todos os gravados (16 h–6 h), uma fração por sítio, **anotados para as 16 espécies**. Cobre a faixa censurada de todas as espécies num só sorteio e serve também ao teto de recall (`recall_ceiling()`, sinal 1) |
| Revisão | minuto inteiro, às cegas: o nome do arquivo não leva o score, a faixa nem o estrato, e as ocasiões vão misturadas entre espécies e faixas. Veredito por ocasião: presente, ausente ou incerto. Incerto conta como não verificado, e o número fica registrado |
| Semente e registro | semente fixa. O manifesto guarda `inclusion_prob`, `n_candidates`, `n_drawn` e a faixa de cada ocasião |
| Sobreposição com a rodada atual | as faixas abaixo de 0,5 não se sobrepõem às ocasiões ≥ 0,5 da rodada do Massao. Os minutos ao acaso da faixa censurada podem cair em qualquer faixa, e os pesos dos dois quadros entram onde eles se sobrepõem (ver "Pendências") |

## Ferramenta

O `select_clips(sampling_mode = "score_bands")` sorteia **predições** de
3 s dentro de cada faixa, não ocasiões pelo maior score. Há dois caminhos:

- **(a) Para esta rodada, no script do FrogNet:**
  - reduzir as predições a uma linha por ocasião × espécie, com
    `confidence` = maior score e `clip_start`/`clip_end` cobrindo o minuto;
  - passar essa tabela ao `select_clips()` com `"score_bands"`;
  - o `inclusion_prob` sai por ocasião: sorteadas / candidatas do estrato
    × faixa;
  - conferir π reconstruindo as contagens à mão, como no `curiango_pi1_exato.R`.
- **(b) Depois, se for reusado:** uma opção no `select_clips()` para
  sortear ocasiões pela faixa do maior score e cortar a ocasião inteira.
  É um PR do sheepdog, com testes.

Proposta: usar (a) nesta rodada, para não depender de uma mudança no
pacote, e decidir (b) depois.

## Dimensionamento: simulação antes do sorteio (critério fixado agora)

Ela estende o `sim_trunc.R` com um braço C, o desenho do FrogNet:

- verificação acima do limiar como no braço B (65 minutos);
- `n` minutos sorteados em cada faixa abaixo do limiar;
- `m` minutos ao acaso para a faixa censurada.

Mesmos geradores calibrados do Curiango (`sim_psi_core.R`), cenários `ind`
e `pers0`, 20 conjuntos por combinação, sem bootstrap do estágio 1 (a
pergunta é de viés), 2 cadeias de 500 + 500.

- **Grade:** `n` ∈ {10, 20, 40} por faixa e `m` ∈ {0, 100, 300}. Se o
  custo pesar, começar com `m` fixo em 100.
- **Critério:** o menor desenho com |viés da mediana de ψ̄| ≤ 0,05 nos dois
  cenários, a mesma tolerância dos critérios 2 e B.
- **Se nenhum passar:** a rodada como desenhada não testa ψ. Antes de
  qualquer escuta, rever as faixas ou aumentar `m`.
- **Antes de rodar, conferir:**
  - se o gerador tem a faixa censurada como faixa própria, como na regra
    do critério 3;
  - se o "limiar" do braço B (0,4, o limite da faixa de cima do Curiango)
    deve virar 0,5 para imitar o FrogNet.
- **Limitação:** o gerador é de uma espécie, o Curiango. As espécies do
  FrogNet cantam em coro e se confundem. O dimensionamento dá uma ordem de
  grandeza, não uma garantia por espécie.
- **Onde rodar:** no Mac. São cerca de 2 cenários × 9 desenhos × 20
  conjuntos = 360 ajustes de ~7,5 min, ou ~4,5 h com 10 workers. Com `m`
  fixo, são ~1,5 h.

### Conferências e decisões antes de rodar (20/12/2026, tarefa agendada)

Resolvidas antes de qualquer ajuste do braço C.

- **(a) Faixa censurada no gerador.** O gerador (`simpsi_inputs.rds`,
  quebras −1; 0,1; 0,2; 0,3; 0,4; 2) já tem a faixa < 0,1 como faixa
  própria (faixa 1 de 5), como na regra do critério 3. Mas a f₁ calibrada
  do Curiango põe só 0,00015 da massa do canto nela (f₀: 0,42). No
  conjunto 1, isso dá 1 minuto com canto na faixa censurada no `ind` e 0
  no `pers0`, entre ~39.000 minutos dessa faixa. **O que fiz:** mantive o
  gerador como está, sem recalibrar. Os `m` minutos ao acaso estimam a
  faixa censurada só com os que caem nela (pesos N₁ / k₁). Os que caem em
  outras faixas entram como verificados no estágio 2, mas não nas
  emissões, porque os pesos de dois quadros ficam fora desta simulação.
  Com `m` = 0, a faixa censurada fica só com a pseudo-contagem, como na
  regra do critério 3. **Consequência:** neste gerador, `m` quase não pode
  mudar o viés, porque o canto quase não cai abaixo de 0,1. A simulação
  não diz quanto `m` é preciso no FrogNet, onde o recall abaixo de 0,1
  pode não ser desprezível.
- **(b) Limiar.** Fica em **0,4** no braço C. O gerador só conhece as
  5 faixas do Curiango e não tem corte em 0,5, então imitar 0,5 pediria
  recalibrar f₀ e f₁ com outras quebras, o que muda o gerador. Os braços
  A e B não mudam (os mesmos ids, sementes e sorteios de 12/12). As faixas
  abaixo do limiar no C são as do gerador (0,1–0,2, 0,2–0,3 e 0,3–0,4),
  com `n` minutos em cada; no FrogNet serão duas (0,1–0,3 e 0,3–0,5), e
  o modelo do critério 3b junta 0,1–0,5 numa faixa só. A simulação usa,
  portanto, 3`n` minutos abaixo do limiar e emissões em 3 faixas finas, o
  que dá ao modelo mais informação que o FrogNet terá.
- **Braço C, como implementado** (`sim_trunc.R`): os mesmos 65 minutos da
  faixa de cima do B; `n` minutos ao acaso em cada faixa de 0,1 a 0,4,
  pesos N_b / n_b; `m` minutos ao acaso entre todos. Emissões nas 5 faixas
  com `emis_bins`. Semente própria por conjunto (9026 + 1000 × id do
  cenário + r), com uma permutação por faixa, então os desenhos menores
  ficam dentro dos maiores. Semente do Stan = id da tarefa.
- **Convergência**, para contar ajustes: R-hat ≤ 1,01, ESS bulk ≥ 200 e
  nenhuma divergência, como na regra do critério 3.
- **Tempo:** a rodada de 12/12 levou 1 h 48 min para 80 ajustes com
  10 workers, ou ~13,5 min por ajuste, não 7,5. A grade inteira
  (360 ajustes) levaria ~8 h, acima do teto de ~5 h. **Começo com `m`
  fixo em 100**, como este plano permite: 2 cenários × 3 `n` × 20
  conjuntos = 120 ajustes, ~2,7 h. Pela conferência (a), `m` = 0 e 300 não
  devem mudar o resultado neste gerador; ficam para depois, se o Diogo
  quiser confirmar.

### Conferência de A e B contra 12/12 (20/12/2026)

`Rscript dev/fase2/sim_trunc.R dev/fase2/results/sim_trunc_check 4 20
"c(1,2,41,42)" "A,B"`, o conjunto 1 de cada cenário. Os quatro ajustes
reproduzem os de 12/12 bit a bit (draws de ψ̄ idênticos, `identical()`
verdadeiro):

| Tarefa | Cenário | Braço | Mediana de ψ̄ (12/12) | Mediana de ψ̄ (20/12) | R-hat | ESS bulk mín. | Div. |
|---|---|---|---|---|---|---|---|
| 1 | `ind` | A | 0,5435 | 0,5435 | 1,009 | 473 | 0 |
| 2 | `ind` | B | 0,4110 | 0,4110 | 1,007 | 682 | 0 |
| 41 | `pers0` | A | 0,4384 | 0,4384 | 1,002 | 635 | 0 |
| 42 | `pers0` | B | 0,4110 | 0,4110 | 1,007 | 546 | 0 |

Os resultados de 12/12 (`dev/fase2/results/sim_trunc`) e a entrada
`dev/fase2/inputs/simpsi_inputs.rds` ficam fora do git, assim como as saídas
das grades abaixo.

### Grade do braço C: estado

Lançada em 20/12/2026 às 01:12 (America/Campo_Grande), destacada, com
`caffeinate`: PID **19560** (`run_grid.sh`), 120 ajustes (`m` = 100,
`n` ∈ {10, 20, 40}, 20 conjuntos, `ind` e `pers0`), 10 workers.

- Log: `dev/fase2/results/sim_trunc_faixas/run.log` (uma linha por ajuste;
  termina com `FIM`).
- Retomar, se parar: `perl -MPOSIX -e 'exit if fork; POSIX::setsid(); exit
  if fork; exec @ARGV' /bin/bash dev/fase2/results/sim_trunc_faixas/run_grid.sh`
  (pula os `task_*.rds` já gravados).
- Resumo: `Rscript dev/fase2/sim_trunc.R summary dev/fase2/results/sim_trunc_faixas`.
- Para `m` = 0 e 300 depois: o mesmo comando do `run_grid.sh` com
  `"c(0, 300)"` no lugar de `"c(100)"`.

Terminou às 03:54 (2 h 43 min): 120 ajustes, nenhum erro.

### Grade do braço C: resultados (20/12/2026, `m` = 100)

`Rscript dev/fase2/sim_trunc.R summary dev/fase2/results/sim_trunc_faixas`.
Viés = média, nos 20 conjuntos, da mediana posterior de ψ̄ menos o ψ̄
verdadeiro (EP entre conjuntos). Convergiu = R-hat ≤ 1,01, ESS bulk ≥ 200
e nenhuma divergência.

| Cenário | `n` por faixa | `m` | ψ̄ verdadeiro | Viés (EP) | Cob. 90% | Convergiram | R-hat máx. | ESS bulk mín. | Div. |
|---|---|---|---|---|---|---|---|---|---|
| `ind` | 10 | 100 | 0,560 | −0,101 (0,009) | 0,05 | 19/20 | 1,011 | 482 | 0 |
| `ind` | 20 | 100 | 0,560 | −0,072 (0,015) | 0,20 | 18/20 | 1,017 | 328 | 0 |
| `ind` | 40 | 100 | 0,560 | −0,059 (0,014) | 0,25 | 17/20 | 1,011 | 369 | 0 |
| `pers0` | 10 | 100 | 0,441 | −0,004 (0,005) | 0,70 | 18/20 | 1,018 | 468 | 0 |
| `pers0` | 20 | 100 | 0,441 | −0,008 (0,006) | 0,70 | 17/20 | 1,016 | 505 | 0 |
| `pers0` | 40 | 100 | 0,441 | −0,007 (0,005) | 0,70 | 18/20 | 1,015 | 487 | 0 |

- **Convergência:** nenhuma divergência; ESS bulk ≥ 328 em todos os
  ajustes. Os 15 ajustes que não "convergiram" falham só no R-hat (máx.
  1,018, com 2 cadeias de 500). Só com os que convergiram, o viés quase
  não muda: `ind` −0,104, −0,073 e −0,059; `pers0` −0,005, −0,008 e
  −0,009 (n = 10, 20, 40).
- **Critério:** **nenhum desenho passa.** O `pers0` passa nos três `n`,
  mas o `ind` passa da tolerância de 0,05 em todos. A cobertura é só
  informativa, como em 12/12, porque não há bootstrap do estágio 1.
- **Pela regra fixada:** a rodada como desenhada (até 40 minutos por
  faixa, `m` = 100) não testa ψ. Antes de qualquer escuta, é preciso rever
  as faixas ou o tamanho.
- **De onde vem o viés** (diagnóstico das saídas, não testado à parte): o
  viés do `ind` cai com `n` (−0,10, −0,07, −0,06), e a f₁ estimada na faixa
  0,1–0,2 também converge para a verdadeira (média nos conjuntos: 0,036,
  0,129 e 0,119 com n = 10, 20, 40, contra 0,207 verdadeira). Essa faixa tem
  ~51.600 minutos e precisão de ~1,2%: com 10 minutos sorteados, a maioria
  dos conjuntos não vê nenhum canto nela, e o modelo põe ali quase nenhum
  canto, que fica faltando em ψ. Nas faixas 0,2–0,3 e 0,3–0,4 a f₁ sai
  perto da verdadeira já com n = 10. No `pers0`, como no braço B, o
  desbaste preserva os surtos e o viés some mesmo sem essa faixa.
- **Sobre `m`:** neste gerador o canto quase não cai abaixo de 0,1
  (conferência a). Os ~40 minutos ao acaso que caem na faixa censurada
  dão f₁ ≈ 0,0002 nela, como a verdadeira. A alavanca aqui não é `m`, e
  sim o número de minutos com canto na faixa de baixo de precisão muito
  baixa. Interpretação minha: o que importa é o número esperado de canto
  sorteado na faixa (n × precisão), não `n` em si; isso sugere alocar
  mais minutos à faixa de baixo (por exemplo, proporcional ao tamanho
  dela ou a N_b × √(prec_b)) ou usar `n` bem maior nela. Não testei isso
  aqui.
- **Para o FrogNet:** se a faixa 0,1–0,3 do FrogNet também tiver precisão
  da ordem de 1%, 2 a 40 ocasiões por estrato não bastam para estimar as
  emissões dela. Decisões para o Diogo: (i) rodar uma segunda grade com
  alocação desigual (mais minutos na faixa de precisão baixa) ou `n` maior
  (80, 160) só nela; (ii) rodar `m` = 0 e 300 para confirmar que `m` não
  pesa neste gerador; (iii) medir a precisão das faixas abaixo de 0,5 no
  FrogNet (por exemplo, num piloto pequeno) antes de fixar o tamanho.

### Segunda grade do braço C: (i), (i′) e (ii′) (21/12/2026, tarefa agendada)

Decididas pelo Diogo em 20/12, depois dos resultados acima. Todas com
20 conjuntos, `ind` e `pers0`, 2 cadeias de 500 + 500, sem bootstrap do
estágio 1, limiar 0,4 e o mesmo gerador da grade de 20/12.

- **(i)** `n` maior só na faixa 0,1–0,2 (80 ou 160), 40 nas faixas
  0,2–0,3 e 0,3–0,4, `m` = 100. 80 ajustes.
- **(i′)** o orçamento do desenho `n` = 40 (120 minutos abaixo do limiar)
  repartido proporcional a N_b × √prec_b, com no mínimo 10 por faixa,
  `m` = 100. 40 ajustes.
- **(ii′)** `n` = 40 em cada faixa, `m` ∈ {0, 300}. 80 ajustes.

**Implementação** (`sim_trunc.R`):

- O braço C aceita `n` por faixa (vetor de 3). Os desenhos ficam numa
  lista `designs`, e o código do desenho (a posição nela) entra no id:
  id = 100000 + 10000 × cenário + 1000 × posição de `m` + 100 × desenho +
  conjunto. Os desenhos 1–3 são os `n` = 10, 20, 40 de 20/12, com os mesmos
  ids. Os novos são 4 (80/40/40), 5 (160/40/40) e 6 (alocação de (i′)).
  Os ids de (ii′) são os que o script já gerava (`m` = 0: 1x1301–1x1320;
  `m` = 300: 1x3301–1x3320).
- Os sorteios do C não mudaram: a mesma semente por conjunto, uma
  permutação por faixa e uma dos minutos todos. Cada faixa toma os seus
  `n_b` primeiros, então os desenhos menores continuam dentro dos maiores,
  faixa a faixa. Os braços A e B não mudaram.
- Alocação de (i′) (`alloc_prop()`): N_b e prec_b são médias nos
  20 conjuntos de cada cenário. prec_b é a fração de minutos com canto na
  faixa, a precisão verdadeira do gerador. Faixas abaixo de 10 sobem para
  10 e o resto é repartido de novo; o arredondamento é pelos maiores
  restos, somando 120. A alocação é uma por cenário, fixada antes de
  qualquer ajuste:

  | Cenário | N_b (0,1–0,2 / 0,2–0,3 / 0,3–0,4) | prec_b | Alocação bruta | `n_b` |
  |---|---|---|---|---|
  | `ind` | 51.299 / 3.968 / 853 | 0,0123 / 0,146 / 0,272 | 86,87 / 23,13 / 10 | **87 / 23 / 10** |
  | `pers0` | 51.652 / 4.291 / 868 | 0,0121 / 0,133 / 0,272 | 86,19 / 23,81 / 10 | **86 / 24 / 10** |

  A faixa 0,3–0,4 cai no mínimo nos dois cenários (bruta ≈ 7).
  **No FrogNet, prec_b é desconhecida:** essa alocação usaria uma
  estimativa da precisão de cada faixa vinda de um piloto. Aqui ela usa a
  verdadeira, então (i′) mostra o melhor caso dessa regra.
- As tarefas novas também gravam a f₁ realizada de cada faixa
  (`truth$f1_true`). O `summary` mostra o desenho (`n` por faixa e `m`), o
  viés só com os ajustes que convergiram, a f₁ média estimada e a
  realizada na faixa 0,1–0,2, e aplica o critério a cada desenho (d, `m`),
  ordenado por minutos verificados (soma de `n_b` mais `m`).

**Conferência de reprodução** (`results/sim_trunc_check2/`, script
`run_check.sh`), com o `sim_trunc.R` estendido. As três tarefas reproduzem
as gravadas bit a bit (`identical()` verdadeiro nos draws de ψ̄; no 112101,
também na f₁ estimada):

| Tarefa | Cenário | Braço | Comparada com | Mediana de ψ̄ | R-hat | ESS bulk mín. | Div. |
|---|---|---|---|---|---|---|---|
| 1 | `ind` | A | 12/12 | 0,5435 | 1,009 | 473 | 0 |
| 2 | `ind` | B | 12/12 | 0,4110 | 1,007 | 682 | 0 |
| 112101 | `ind` | C (10/10/10, `m` = 100) | 20/12 | 0,5150 | 1,011 | 702 | 0 |

**Memória e workers.** Medida na conferência (`/usr/bin/time -l` no
ajuste 112101 e amostras de RSS a cada 5 s em `rss.log`): pico de 585 MB
no processo R e 94 MB no executável do Stan, ou ~0,7 GB por ajuste. Com
16 workers, ~11 GB mais o processo mestre, bem abaixo do teto de ~36 GB.
**Usei 16 workers**, como o Diogo pediu. Os ajustes da conferência levaram
11,3–14,1 min.

### Segunda grade do braço C: estado

Lançada em 21/12/2026 às 01:17 (America/Campo_Grande), destacada, com
`caffeinate` e `nice -n 5`: PID **14301**
(`results/sim_trunc_faixas_i/run_grid.sh`), 16 workers. As três rodadas
rodam em ordem, cada uma na sua pasta:

- (i): `results/sim_trunc_faixas_i/` (desenhos 4 e 5);
- (i′): `results/sim_trunc_faixas_i2/` (desenho 6);
- (ii′): `results/sim_trunc_faixas_m/` (desenho 3 com `m` = 0 e 300).

Acompanhar:

- `run.log` de cada pasta: uma linha por ajuste.
- `results/sim_trunc_faixas_i/run_grid.log`: início e fim de cada rodada,
  e `FIM` no final.
- Retomar, se parar: `perl -MPOSIX -e 'exit if fork; POSIX::setsid(); exit
  if fork; exec @ARGV' /bin/bash dev/fase2/results/sim_trunc_faixas_i/run_grid.sh`
  (pula os `task_*.rds` já gravados).
- Resumo: `Rscript dev/fase2/sim_trunc.R summary <pasta>`.

A rodada (i) terminou às 03:11 (80 ajustes, nenhum erro). Logo depois o
`run_grid.sh` (PID 14301) parou sem escrever a linha de fim de (i) e sem
começar (i′); a causa não ficou registrada. Relancei às 03:13 com o mesmo
comando de retomada: PID **24654**. Ele pulou os 80 ajustes de (i) e seguiu
para (i′) e (ii′). (i′) terminou às 04:01 (40 ajustes) e (ii′) às 05:35
(80 ajustes), nenhum erro. O `run_grid.sh` de novo parou depois do último
Rscript, sem escrever `fim sim_trunc_faixas_m` nem `FIM`; os 200 `task_*.rds`
estão gravados e os `run.log` terminam com `✅ ... falhas: 0`. A causa
dessas paradas do script ao fim de um Rscript não foi investigada.

### Segunda grade do braço C: resultados (21/12/2026)

`Rscript dev/fase2/sim_trunc.R summary <pasta>` nas três pastas; a linha
`n` = 40, `m` = 100 é a de 20/12 (`sim_trunc_faixas/`), para comparação.
Viés = média, nos 20 conjuntos, da mediana posterior de ψ̄ menos o ψ̄
verdadeiro (EP entre conjuntos). Convergiu = R-hat ≤ 1,01, ESS bulk ≥ 200 e
nenhuma divergência. f₁ (0,1–0,2) = média nos conjuntos da f₁ estimada
(`emis_bins`) nessa faixa; a realizada nos conjuntos é 0,207 no `ind` e
0,204 no `pers0`. Minutos = verificados abaixo do limiar (soma de `n_b`)
mais `m`; os 65 de cima são comuns a todos.

| Cenário | Desenho | `n` por faixa | `m` | Minutos | ψ̄ verd. | Viés (EP) | Viés só conv. | Cob. 90% | Convergiram | R-hat máx. | ESS mín. | Div. | f₁ (0,1–0,2) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `ind` | 20/12 | 40/40/40 | 100 | 220 | 0,560 | −0,059 (0,014) | −0,059 | 0,25 | 17/20 | 1,011 | 369 | 0 | 0,119 |
| `ind` | (i) | 80/40/40 | 100 | 260 | 0,560 | −0,039 (0,014) | −0,036 | 0,50 | 17/20 | 1,013 | 332 | 0 | 0,131 |
| `ind` | (i) | 160/40/40 | 100 | 340 | 0,560 | −0,017 (0,012) | −0,018 | 0,65 | 18/20 | 1,011 | 349 | 0 | 0,161 |
| `ind` | (i′) | 87/23/10 | 100 | 220 | 0,560 | −0,036 (0,016) | −0,036 | 0,55 | 19/20 | 1,011 | 354 | 0 | 0,130 |
| `ind` | (ii′) | 40/40/40 | 0 | 120 | 0,560 | −0,059 (0,014) | −0,066 | 0,30 | 17/20 | 1,021 | 338 | 0 | 0,119 |
| `ind` | (ii′) | 40/40/40 | 300 | 420 | 0,560 | −0,059 (0,014) | −0,058 | 0,30 | 16/20 | 1,013 | 344 | 0 | 0,119 |
| `pers0` | 20/12 | 40/40/40 | 100 | 220 | 0,441 | −0,007 (0,005) | −0,009 | 0,70 | 18/20 | 1,015 | 487 | 0 | 0,206 |
| `pers0` | (i) | 80/40/40 | 100 | 260 | 0,441 | −0,005 (0,005) | −0,008 | 0,65 | 18/20 | 1,014 | 462 | 0 | 0,219 |
| `pers0` | (i) | 160/40/40 | 100 | 340 | 0,441 | −0,003 (0,005) | −0,004 | 0,60 | 19/20 | 1,018 | 523 | 0 | 0,234 |
| `pers0` | (i′) | 86/24/10 | 100 | 220 | 0,441 | −0,003 (0,005) | −0,002 | 0,65 | 18/20 | 1,013 | 506 | 0 | 0,222 |
| `pers0` | (ii′) | 40/40/40 | 0 | 120 | 0,441 | −0,007 (0,005) | −0,007 | 0,70 | 19/20 | 1,010 | 504 | 0 | 0,206 |
| `pers0` | (ii′) | 40/40/40 | 300 | 420 | 0,441 | −0,007 (0,005) | −0,006 | 0,65 | 18/20 | 1,016 | 439 | 0 | 0,206 |

- **Convergência:** nenhuma divergência e ESS bulk ≥ 332 em todos os
  200 ajustes. Os 21 que não "convergiram" falham só no R-hat (máx. 1,021,
  com 2 cadeias de 500). Só com os que convergiram, o viés muda no máximo
  0,007 (`ind`, `m` = 0), e nenhum veredito muda.
- **Critério:** passam (|viés| ≤ 0,05 nos dois cenários) o (i′)
  87/23/10 | 86/24/10 (`ind` −0,036, `pers0` −0,003), o (i) 80/40/40
  (−0,039; −0,005) e o (i) 160/40/40 (−0,017; −0,003). Não passam os
  dois de (ii′) (`ind` −0,059 com `m` = 0 e com `m` = 300).
- **Veredito pela regra fixada:** o menor desenho que passa, em minutos
  verificados, é o **(i′)**: 120 minutos abaixo do limiar, alocados
  87/23/10 (`ind`) e 86/24/10 (`pers0`), mais `m` = 100, ou 220 minutos
  ao todo. O mesmo total, em alocação igual (40/40/40), não passa. Com
  alocação igual de n, o menor que passa é 80/40/40 (260 minutos).
  **Ressalva:** o (i′) usou a precisão verdadeira de cada faixa; no
  FrogNet a alocação viria de uma precisão estimada num piloto, e o
  desempenho com prec_b estimada não foi simulado.
- **(ii′), efeito de `m`:** nenhum. O viés com `m` = 0 e 300 é igual ao de
  `m` = 100 (20/12) até a terceira casa nos dois cenários; conjunto a
  conjunto, a mediana de ψ̄ difere da de `m` = 100 no máximo 0,004 (`ind`)
  e 0,002 (`pers0`). A f₁ estimada da faixa censurada é a mesma nos três
  `m` (0,00018 `ind`, 0,00016 `pers0`): os ~41 (`m` = 100) e ~122
  (`m` = 300) minutos ao acaso que caem nela não têm canto, e a f₁ fica na
  pseudo-contagem, como com `m` = 0. Isso confirma a conferência (a): neste
  gerador, `m` não pode informar a faixa censurada, e a simulação não diz
  quanto `m` é preciso no FrogNet.
- **f₁ da faixa 0,1–0,2 no `ind`:** sobe com `n` nessa faixa (0,119 com
  40, 0,130–0,131 com 80–87, 0,161 com 160), mas fica abaixo da realizada
  (0,207) mesmo com 160 minutos; o viés de ψ̄ acompanha. No `pers0`, a f₁
  estimada fica perto da realizada (0,206–0,234) em todos os desenhos.
- **Interpretação minha:** o viés do `ind` diminui com o número de minutos
  com canto sorteados na faixa de precisão ~1,2% (n × prec: ~0,5 com 40,
  ~1 com 80–87, ~2 com 160), como sugerido em 20/12. A margem do (i′) e do
  80/40/40 no `ind` é pequena (−0,036 e −0,039, EP 0,014–0,016, contra a
  tolerância de 0,05). Com a precisão dessa faixa estimada num piloto, a
  alocação pode errar para menos, e a vantagem do (i′) sobre o 80/40/40
  (40 minutos a menos) pode não se manter. Para o FrogNet, isso pesa a
  favor de medir a precisão das faixas abaixo de 0,5 num piloto antes de
  fixar o tamanho, decisão (iii) de 20/12.

## Custo de escuta (a recalcular depois do dimensionamento)

- **Faixas:** 7 sítios × 16 espécies × 2 faixas × `n_top` ocasiões, menos
  os estratos com menos candidatas que `n_top`.
- **Faixa censurada:** `m` minutos, cada um anotado para as 16 espécies.
- **Exemplo, só para ordem de grandeza:** com `n_top` = 2, são até 448
  minutos nas faixas, mais `m` = 100 minutos com as 16 espécies.
- **Tempo:** o tempo por minuto do Massao não está registrado. Medir na
  rodada atual, ou num piloto de 20 minutos, antes de fixar `n_top` e `m`.

## Critério 3b: ψ como ocupação (fixado antes dos dados)

Esta regra se soma à regra do critério 3 (seção "Critério 3 no FrogNet:
regra" em `PLANO-v1-markov.md`), sem substituí-la.

- **Dados:** a rodada atual (≥ 0,5) mais esta (faixas abaixo de 0,5 e
  minutos ao acaso), com os pesos por desenho. As emissões são estimadas
  nas 5 faixas da regra do critério 3, agora todas verificadas.
- **Modelo:** o mesmo do critério 3 (ψ ~ sítio, θ ~ 1, Markov, 10
  réplicas do estágio 1, 2 cadeias de 1.000 + 1.000).
- **Teste:** em cada faixa abaixo de 0,5, a fração de ocasiões com canto
  pela estimativa de Hájek (bootstrap por sítio-noite) e a mesma fração
  nas réplicas preditivas do modelo têm intervalos de 90% que se
  sobrepõem. É o critério 1 estendido às faixas de baixo.
- **Relatado, sem decidir:**
  - a mudança em ψ̄ entre o ajuste com emissões só acima de 0,5 e o
    ajuste com todas as faixas. Ela mostra quanto do ψ do critério 3 era
    ocupação com canto detectável;
  - o teto de recall de cada espécie (`recall_ceiling()`).
- **Passa** se convergência, PPC e o teste acima passarem na espécie
  piloto e em pelo menos 3/4 das outras espécies elegíveis.

## Ordem

1. **Agora:** rodar a simulação de dimensionamento e escrever o script do
   sorteio (caminho a). Nada disso depende dos vereditos do Massao.
2. **Agora:** sortear com a semente fixa e guardar o manifesto. O sorteio
   não depende dos vereditos.
3. **Depois que o Massao devolver a rodada atual:** rodar o critério 3
   como está. Ele decide a ida do `fp_occu_score()` ao crywolf como
   experimental.
4. **Em seguida:** a escuta desta rodada, sem misturar com a atual. Depois,
   o export e o critério 3b.

## Pendências e decisões do Diogo

- **Tamanho:** `n_top` e `m`, depois da simulação e da medida do tempo de
  escuta.
- **Faixas:** duas (0,1–0,3 e 0,3–0,5) ou uma (0,1–0,5).
- **Faixa censurada:** se o sorteio entra, e se a anotação das 16 espécies
  por minuto é viável para o Massao. Sem esse sorteio, a faixa censurada
  fica só com a pseudo-contagem, como na regra atual.
- **Revisor:** o Massao também, ou outra pessoa. Um segundo revisor
  permitiria medir a concordância (`cohen_kappa()`).
- **Ordem:** se o `fp_occu_score()` vai ao crywolf depois do critério 3
  (ψ de canto detectável) ou só depois do 3b (ψ como ocupação).
- **Pesos de dois quadros:** conferir se o `combine_rounds()` com pesos de
  dois quadros (sheepdog#195) serve a desenhos por ocasião ou só a clipes.
  Se não servir, os pesos dos minutos ao acaso que caem numa faixa
  sorteada são montados no script.
