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
