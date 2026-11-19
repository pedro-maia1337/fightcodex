# Fase Grafos — O Cartógrafo Perdido

Bioma: um céu aberto com ilhas de pedra flutuantes. Cada ilha é um **vértice**
e existe **aresta** entre duas ilhas quando o player consegue pular de uma para
a outra. As ilhas orbitam a ilha principal, então o grafo muda o tempo todo.

Boss: **O Cartógrafo Perdido** — só é alcançável descobrindo caminhos pelo
arquipélago dinâmico. A luta tem **três atos**, cada um com um pedaço da aula
de grafos do Silvio: vértices/arestas/grau e BFS (Ato I), grafo direcionado e
DFS (Ato II), grafo ponderado e Dijkstra (Ato III).

## Arquipélago

- **Ilha principal** (`islands/ilha_principal.png`, vértice `A`): fixa no
  centro; é onde o player começa.
- **Ilhas em órbita** (`islands/ilha.png`): dois anéis elípticos em volta da
  ilha principal, girando em sentidos opostos (5 no anel de dentro, 9 no de
  fora; vértices `B`…`O`).
- **Arestas**: recalculadas a cada quadro pela posição das ilhas
  (`ReachRule`): vão horizontal entre as bordas do chão ≤ `reach.maxGap` e
  desnível ≤ `reach.maxRise`. As arestas aparecem/somem com fade.
- **Vento (Ato II)**: com uma `WindRule`, o vento gira em volta do
  arquipélago (horário ou anti-horário, alternando por rodada). Uma aresta
  que corre junto com o vento (cosseno ≥ 0,35 com a tangente) vira **mão
  única** a favor dele e ganha uma seta; as radiais (entre os anéis) seguem
  de mão dupla. `neighbors(v)` passa a ser a lista de saída e a BFS/DFS
  respeita a direção.
- **Pesos (Ato III)**: no mapa fixado, as arestas de um caminho de menos
  saltos (e mais duas ao acaso) ganham uma **tempestade** e pesam
  `stormWeight` (3); as outras pesam 1. Com o mapa fixado os pesos aparecem
  no meio de cada aresta.
- Quem está de pé numa ilha em órbita é carregado por ela (`Archipelago`).

Tudo isso vem de `assets/phases/grafos/level/grafos_config.json` (`center`,
`orbitCenter`, `rings`, `reach`). Com os valores atuais o grafo fica conexo
~98% do tempo e a distância típica a partir de `A` é 2–3 saltos.

## A luta (`boss/cartographer_director.dart`)

Os atos ficam em `boss/cartographer_acts.dart` (`CartographerAct`, no mesmo
molde do `FuryAct` da Árvore). A vida do Cartógrafo (30) tem um **piso por
ato** (20, 10, 0) — as marcas da barra de vida. Ao chegar no piso a espada
para de ferir, o mapa "se redesenha" e, depois da fuga, começa o próximo ato
com cinemática (faixas, cartão com o nome do ato, flash, anel de choque,
zoom, stinger e troca de trilha) e 1 de vida devolvida ao player. O céu
escurece a cada ato. A luta abre com um cartão do nome do boss antes do
cartão do Ato I.

| Ato | Golpe | Busca | Estrutura | Regras novas |
|---|---|---|---|---|
| I · VÉRTICES E ARESTAS | Leque em Largura | BFS | fila | Mancha de Grau, cometas na rota |
| II · MÃO ÚNICA | Mergulho em Profundidade | DFS | pilha | vento (grafo direcionado), Antecipe a pilha, cometas na rota |
| III · O PESO DO CAMINHO | Bombardeio de Custo (+ Mergulho Final) | Dijkstra | heap | tempestades (pesos), raios, ilhas isoladas cedem |

Cada rodada:

1. **Deriva** — as ilhas orbitam e o Cartógrafo, sobre a ilha principal,
   atira gotas de tinta (1 de dano; a espada as destrói).
2. **Golpe** — ele "fixa o mapa" (as órbitas param) e lança o golpe do ato
   (`boss/cartographer_strikes.dart`). No fim do golpe ele **mergulha** e
   fica exposto um pouco (3,2 s); quem passou pelo golpe **sem levar dano**,
   ou **aparou o mergulho**, ganha o primeiro golpe crítico.
3. **Mapeamento** — ele teleporta para uma ilha longe do player e roda a
   busca do ato **a partir da ilha do player** até achar a dele, um
   vértice por vez. Uma faixa explica a estrutura no começo ("FILA: o
   primeiro que entra e o primeiro que sai"…), uma luz corre por cada
   aresta descoberta e o HUD rotula as pontas da estrutura (`SAI`,
   `<ENTRA`, `TOPO`, `MENOR`). Mover-se durante a busca é livre.
4. **Perseguição** — "VÁ! SIGA A ROTA ATÉ J". A busca vira uma **rota**
   da ilha em que o player está até a dele, com o algoritmo do ato: a de
   menos saltos (BFS), a que a pilha achou, só a favor do vento (DFS) ou a
   mais barata (Dijkstra). Uma regra só nos três atos — **siga a rota**:
   - cada ilha da rota mostra o **número do salto** (`PULE 1` grande e
     pulando na próxima, `2`, `3`… nas outras), as arestas da rota ficam
     douradas com **setas andando** no sentido do alvo e um **arco
     tracejado** liga a ilha do player à próxima;
   - acima da cabeça do player, um **ponteiro** com a letra da próxima
     ilha, uma seta apontando para ela e um anel com o tempo que resta;
   - no HUD, a rota como texto (`ROTA A > [C] > F > J  9s`, verde o que
     já foi, dourado o próximo; no Ato III com `custo 5`);
   - **farol** na ilha do Cartógrafo e **seta na borda da tela** quando ela
     está fora de vista; a câmera puxa para o meio do caminho.

   Pular para uma ilha **fora da rota** não falha: a busca **refaz a rota**
   a partir dali na hora (luz correndo pela rota nova, "FORA DA ROTA · BFS
   REFEZ A ROTA -1.5s") e custa 1,5 s. Pular direto para uma ilha mais à
   frente na rota conta como atalho. Só **acabar o tempo** faz ele fugir
   (a rota que faltava pisca: "de C faltava: C > E > J"). No Ato II, se do
   lugar novo o vento não leva até ele, ele foge. O tempo é 4 s + 2,6 s
   por salto da rota (o tempo por salto cai a cada rodada, até 1,7 s).
   Nos Atos I e II, **cometas de tinta** saem da ilha dele e correm pela
   rota, de encontro ao player (a espada os estoura).
5. **Exposto** — encontrado, ele perde o escudo de bússola e fica tonto.
   **Rota perfeita**: sem sair da rota e com pelo menos 30% do tempo
   sobrando, +2 s de janela e o primeiro golpe **crítico** (dano ×2,
   hit-stop, respingo).

A cada rodada as órbitas ficam mais rápidas e a perseguição mais curta; a
distância até o alvo cresce com o ato e as rodadas (de 2 até 4 saltos).

### Golpes (`boss/cartographer_strikes.dart`)

Cada golpe é **projétil correndo pelo grafo** na ordem de um algoritmo, e
todos terminam com o **mergulho** dele. Mesmo molde do Golpe da Raiz da
Árvore: **telegrafia**, **liberação** (anel de choque, hit-stop, tremor),
**percurso** e **desfecho** (ele mergulha e fica exposto; sem dano no golpe,
crítico).

- **Ritmo:** golpe nas rodadas pares de cada ato; nas ímpares, o mapa fixa
  e vai direto para a busca. O Mergulho Final não segue o ritmo.
- **Telegrafia:** na primeira vez de cada golpe, faixa com o nome e a regra
  (2,2 s); depois só o nome no HUD (1,3 s). O mapa inteiro aparece só no
  primeiro segundo; depois a câmera **segue o player** (zoom 0,8), puxando
  para o boss.
- **O mergulho** (o motor dos quatro golpes): ele **agacha mirando** a ilha
  alvo (marca vermelha fechando no chão dela, 0,35 s), **salta num arco**
  (0,55 s) com um **rastro** de cópias violetas e **pousa** com meias-luas
  de tinta (`effects/dive_impact.png`). Encostar nele no ar machuca; o
  pouso machuca quem está perto e solta **estilhaços rasantes** para os
  dois lados (pule por cima). Logo depois do pouso vem uma brecha de
  0,45 s: **a espada apara o mergulho** — faísca, hit-stop, e ele fica
  tonto ali mesmo (4,5 s) com golpe crítico.

- **Leque em Largura** (Ato I) — ele salta para uma ilha a 2–3 saltos do
  player e lança **três rajadas** (0,4 s, 2,4 s e 4,2 s). Cada rajada
  sai como um **estilhaço por aresta da árvore da BFS**; ao chegar numa
  ilha, o estilhaço **se divide** pelos filhos dela. Assim o leque se
  espalha **camada por camada** (0,6 s por camada), com um ping mais agudo
  a cada uma. Toda ilha mostra a camada (`d2`), vermelha quando um
  estilhaço vem aí. A espada estoura os estilhaços. No fim ele mergulha
  **a um salto do player** (o vizinho dele na camada anterior). Ensina que
  a BFS visita por camadas.
- **Mergulho em Profundidade** (Ato II) — ele mesmo percorre a volta da DFS
  a partir da ilha dele, **pelas arestas a favor do vento**, mergulhando
  de ilha em ilha; sem saída, volta pela pilha. Só a próxima ilha fica
  marcada (`#3`, ou `VOLTA`). Cada pouso solta estilhaços. Ensina a ler a
  ordem da DFS para estar onde ele vai pousar e apará-lo.
- **Bombardeio de Custo** (Ato III) — três tempestades novas (peso 3) e um
  Dijkstra a partir da ilha dele: ele lança uma **bomba de tempestade**
  (`effects/storm_bomb.png`) em cada ilha, num arco alto, para **cair no
  instante do custo mínimo dela** (1 s + custo × 0,5 s). A ilha mostra o
  custo (`c4`) e uma marca vermelha durante a queda; a bomba cai como um
  pilar de raio. As tempestades atrasam as bombas; ilhas já atingidas
  ficam seguras. A espada **estoura a bomba no ar** e aquela ilha é
  poupada. No fim ele **mergulha na ilha do player** — apare. Ensina que
  o Dijkstra mede custo, não saltos.
- **Mergulho Final** (Ato III, uma vez, com a vida em 6 ou menos) — cartão
  grande e **cinco mergulhos teleguiados**: cada um mira a ilha em que o
  player está quando ele agacha (0,55 s de mira, o farol vermelho marca a
  ilha). **Aparar um pouso** dá 7 s de janela e crítico; sem aparar os
  cinco, ele cai exausto por pouco tempo.

### Mecânicas por ato

- **Mancha de Grau** (Ato I, `hazards/degree_stain.dart`): no começo de cada
  deriva ele marca a ilha de **maior grau** (empate: a mais perto do player),
  mostra `g4` no vértice e `grau(C) = 4` no HUD; depois de 1,6 s a tinta cai
  nela (0,6 s) e ela dispara **um estilhaço por aresta** até cada ilha
  vizinha — `g4` são quatro estilhaços. A espada os estoura.
- **Vento** (Ato II): pular contra a seta de uma aresta faz uma rajada
  empurrar o player de volta. Riscos de vento giram em volta do arquipélago.
- **Antecipe a pilha** (Ato II): durante a busca, até duas vezes, o topo da
  pilha vira `?` e o player tem 4 s para pular para quem sai primeiro.
  Acertar soma +1 s à janela exposta.
- **Cometas de tinta** (Ato II): na perseguição, gotas que correm de ilha em
  ilha pela árvore da busca.
- **Raios** (Ato III, `hazards/storm_bolt.dart`): na perseguição, uma das
  tempestades mais perto do player pisca e cai um raio ao longo da aresta.
- **Ilhas isoladas** (Ato III): 1,2 s numa ilha de grau 0 e ela cede.
- **Lista de adjacência** no HUD em toda rodada (`ADJ F : B E G`,
  `ADJ F -> B E`, `ADJ F : B(1) E(3)`).

- Derrota (vida do player zerada): cinemática de derrota e o mapa recomeça
  do Ato I.
- Vitória (`isCompleted`): a vida chega a zero no Ato III. Câmera lenta,
  rolagem de câmera e as ilhas acendem em ondas a partir da ilha dele (uma
  BFS de luz), com anéis e respingos.

## Arquivos

| Arquivo | O quê |
|---|---|
| `graph/archipelago_graph.dart` | Grafo puro: vértices, regra de alcance, vento, arestas cortadas, grau, distâncias, caminho mínimo, conversão para o `WeightedGraph` compartilhado |
| `graph/graph_search.dart` | BFS/DFS/Dijkstra gravados passo a passo (fronteira, ordem, árvore, custos) |
| `world/archipelago.dart` | Órbitas, vento, grafo do quadro atual, carregar o player |
| `world/graph_island.dart` | Uma ilha (arte + colisor do chão; treme e cede) |
| `world/graph_overlay.dart` | Arestas (setas do vento, tempestades, pesos, rota com setas andando, pulsos, arco do pulo) e vértices (marcas dos golpes, número de cada salto da rota) |
| `world/chase_guides.dart` | Farol do alvo e ponteiro para a próxima ilha acima do player |
| `boss/cartographer_acts.dart` | Os três atos e os números das mecânicas e dos golpes |
| `boss/cartographer_strikes.dart` | Os quatro golpes (telegrafia → liberação → percurso → desfecho) |
| `boss/cartographer_config.dart` | Vida, dano da espada, tempos da rodada e da perseguição, tinta |
| `boss/cartographer_boss.dart` | O Cartógrafo (idle/ataque/mergulho com rastro/derrota + poses por código, glow do escudo e do crítico) |
| `boss/ink_orb.dart` | Gota de tinta (reta) e cometa (rota pelas ilhas) |
| `hazards/*.dart` | Mancha de Grau, projéteis (estilhaço, bomba) e marca de pouso, raio de aresta, riscos de vento |
| `fx/grafos_clips.dart` | Clipes de efeito (gêiser, respingo, anel de choque, pilar de raio, faísca, estilhaço, bomba, pouso) |
| `hud/grafos_hud.dart` | `BossHud` + fila/pilha/heap rotulada + rota e tempo + adjacência + seta do alvo |
| `audio/grafos_audio*.dart` | Trilha e efeitos (um método por acontecimento) |
| `grafos_debug_keys.dart` | Legenda das teclas de debug |

## Efeitos

Gerados por `tools/grafos/gen_fx.py` (pixel art, uma linha de frames por
folha, desenhados com filtro "nearest"):

| Folha | Frames | Uso |
|---|---|---|
| `effects/ink_geyser.png` | 8 × 48×128 | explosão da Mancha de Grau |
| `effects/ink_splash.png` | 6 × 64×64 | respingos (estilhaço chegando ou estourado, crítico, vitória) |
| `effects/shock_ring.png` | 6 × 128×48 | anel de choque no chão (liberação, rajadas, pousos, bombas, atos) |
| `effects/lightning_pillar.png` | 6 × 40×160 | bomba de tempestade caindo |
| `effects/parry_spark.png` | 6 × 72×72 | mergulho aparado |
| `effects/ink_shard.png` | 4 × 32×32 | estilhaço de tinta girando (loop) |
| `effects/storm_bomb.png` | 4 × 40×40 | bomba de tempestade crepitando (loop) |
| `effects/dive_impact.png` | 6 × 160×64 | pouso do mergulho: meias-luas de tinta e poeira |

O rastro dos projéteis, a marca de pouso (`LandingMark`), o rastro do
mergulho e a tinta correndo pelas arestas são desenhados em código.

## Cena

| Camada | Asset | Parallax | Prioridade |
|---|---|---|---|
| Céu | `background/sky.jpg` | 0.05 | -100 |
| Ilhas distantes (40% de opacidade) | `islands/ilha.png` | 0.12 | -90 |
| Nuvens distantes | `background/clouds_far.png` | 0.15 | -85 |
| Nuvens próximas | `background/clouds_near.png` | 0.3 | -80 |
| Escurecer do céu por ato (`ArenaDim`) | — | — | -79 |
| Riscos de vento | — | 1 | -30 |
| Arestas | — | 1 | -20 |
| Ilhas jogáveis | `islands/*.png` | 1 | -10 |
| Farol do alvo, contador do player | — | 1 | 3–4 |
| Vértices | — | 1 | -5 |
| Sombra do Cartógrafo (`ContactShadow`) | `shared/effects/contact-shadow.png` | 1 | -4 |
| Perigos (mancha, raio) | — | 1 | 5 |
| Escurecer das cinemáticas | — | — | 20 |
| Vinheta (tela) | `vignette/vignette.png` | — | 90 |
| HUD | — | — | 100 |
| Cinemáticas (`CinematicOverlay`) | — | — | 110 |

O jogo roda com `CinematicTime` (hit-stop e câmera lenta nas cinemáticas e
no golpe crítico). A vinheta é gerada por `tools/grafos/gen_vignette.py`.

## Áudio

Tudo gerado por `tools/grafos/gen_audio.py` (determinístico; precisa do
`ffmpeg`):

- `audio/music/act1_vertices.mp3`, `act2_mao_unica.mp3`, `act3_peso.mp3` —
  um loop por ato, mesma harmonia (mi menor) e tema, 92 → 108 → 124 BPM,
  com mais camadas a cada ato (o arpejo "visita" as notas do acorde como uma
  busca). Crossfade na troca de ato.
- `audio/music/stinger_{act,victory,defeat}.mp3`.
- `audio/sfx/*.wav` — player (pulo, pouso, dash, espada), tinta, mapa
  fixando, um ping por passo da busca (mais agudo quanto mais fundo),
  encontrado, crítico, mancha, rajada de vento, antecipação certa/errada,
  raio, ilha cedendo, carga e liberação dos golpes, gêiser, mergulho, o "vá!" da perseguição e o vento de fundo em loop (mais
  forte no Ato II).
- Dos golpes novos (`shard_fire`, `bomb_whistle`, `route_step`,
  `recalc`): cada um com semente própria, e dá para gerar só eles sem o
  `ffmpeg`: `python -I tools/grafos/gen_audio.py shard_fire bomb_whistle
  route_step recalc`.

## Arte

Os originais em alta resolução (2752×1536) ficam em `source/`, fora do
`pubspec.yaml`, com fundo magenta (`ilha.jpg`, `ilhaBoss.jpg`) ou verde
(`cloud1.jpg`, `cloud2.jpg`). As PNGs de `islands/` são esses arquivos com o
fundo removido por chroma key, recortados e reduzidos a 1/4; as de nuvens
(`clouds_far.png`, `clouds_near.png`) mantêm a resolução cheia e o
enquadramento original. O céu (`background/sky.jpg`) é opaco. Para trocar a arte, gere de novo
com o mesmo fundo, refaça a remoção e ajuste `islandSprites.scale` e as linhas
de `ground` no JSON.

O Cartógrafo tem duas animações, cada uma com 4 frames de 81×92 numa linha,
virados para a direita, 1 px de arte = 1 px de mundo:

- `boss/idle.png` — parado, em loop (0,3 s por frame).
- `boss/ataque.png` — lançar a tinta (0,12 s por frame, sem loop): puxa o
  braço, gira sobre a cabeça, estica para cima e lança para a frente. A gota
  nasce na ponta da mão no 4º frame (`cartographerHandX/YNative`), mirando
  onde o player está naquele instante. Toca a cada gota da deriva e da
  perseguição, e antes da rajada de fuga (ele só some depois de lançar).

As duas folhas foram geradas de `source/boss_idle.jpg` e
`source/boss_ataque.jpg` (fundo branco): cada frame foi separado, teve o
fundo removido, foi reduzido pela grade da pixel art (1 pixel = 11 px do
original) e encaixado no **mesmo quadro**, com os olhos no centro, para que
trocar de animação ou espelhar não desloque o boss. Para uma animação nova,
gere com a mesma caixa (430 px para cada lado dos olhos, 450 acima, 540
abaixo, em px do original).

- `boss/mergulho.png` — 4 frames de **268×102**, virados para a direita,
  olhos no centro horizontal: agachado, saltando, investida esticada e
  pouso com respingo — o mergulho de todos os golpes. A linha 94
  (`cartographerDiveFeetRow`) é a dos pés: ela fica no chão. Gerada de `source/boss_mergulho.png` (fundo branco,
  pixel art reamostrada em blocos de ~6,8 px) por
  `tools/grafos/process_dive.py`, que lê o centro de cada bloco e amplia
  1,7× para casar com a densidade de pixel do idle (nessa arte os olhos
  ficam a 3 pixels um do outro; no idle, a 5).
- `boss/derrotado.png` — 4 frames de **113×87** (0,22 s por frame, sem
  loop): ele perde a força, cai e vira uma pilha de capa, que fica na tela.
  Gerada de `source/boss_derrotado.jpg`, que tem outra resolução (1 pixel =
  10,4 px do original): o cinto/bolsa dourados ficam no centro horizontal e
  a base de todos os frames é a linha de baixo. A linha 81 do frame (a
  borda de baixo da capa na pilha, `cartographerDefeatGroundRow`) encosta
  no chão da ilha onde ele foi derrotado; bolsa, cinto e pingente ficam
  abaixo dela, sobre a frente da pedra. Ele acompanha a ilha quando as
  órbitas voltam a girar e não vira mais para o player.

A flutuação vem do código, não da arte. Sobre as animações, o código faz:
flutuar, exposto (idle 1,5× mais rápido, balança tonto, "?" girando), dano
(pisca branco), teleporte (fade) e o escudo de bússola. Ele espelha para
olhar o player.
`boss/sprite.png` (frame único antigo) não é mais usado.

## Teclas de debug

`H` mostra/esconde a legenda (`DebugHelpOverlay`).

- `R` — força a queda (respawn na última ilha pisada).
- `N` — leva a vida ao piso do ato (o próximo ato começa depois da fuga).
- `B` — fixa o mapa agora (golpe do ato e depois a busca).
- `G` — Ato III: a próxima fixação lança o Mergulho Final.
- `K` — Mancha de Grau agora.
- `P` — tira 3 de vida do Cartógrafo (respeitando o piso do ato).
- `M` — mostra o grau de todos os vértices.

## Executar só esta fase

```
flutter run -t lib/phases/grafos/run_grafos.dart
```
