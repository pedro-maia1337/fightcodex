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
| I · VÉRTICES E ARESTAS | Onda em Largura | BFS | fila | Mancha de Grau, Corte de Aresta |
| II · MÃO ÚNICA | Mergulho em Profundidade | DFS | pilha | vento (grafo direcionado), Antecipe a pilha, cometas, Corte de Aresta |
| III · O PESO DO CAMINHO | Onda de Custo (+ Tempestade Final) | Dijkstra | heap | tempestades (pesos), raios, ilhas isoladas cedem |

Cada rodada:

1. **Deriva** — as ilhas orbitam e o Cartógrafo, sobre a ilha principal,
   atira gotas de tinta (1 de dano; a espada as destrói).
2. **Golpe** — ele "fixa o mapa" (as órbitas param) e lança o golpe do ato
   (`boss/cartographer_strikes.dart`). Quem sobrevive ganha uma janela
   curta (2,8 s) com ele exposto no chão — o "núcleo exposto".
3. **Mapeamento** — ele teleporta para uma ilha longe do player e roda a
   busca do ato **a partir da ilha do player** até achar a dele, um
   vértice por vez. Uma faixa explica a estrutura no começo ("FILA: o
   primeiro que entra e o primeiro que sai"…), uma luz corre por cada
   aresta descoberta e o HUD rotula as pontas da estrutura (`SAI`,
   `<ENTRA`, `TOPO`, `MENOR`). Mover-se durante a busca é livre.
4. **Perseguição** — "VÁ! 2 SALTOS ATÉ J". O orçamento é o menor número de
   saltos (Atos I e II) ou o menor custo (Ato III), **a partir de onde o
   player está quando a perseguição começa**. As guias:
   - **farol** (coluna de luz, seta e letra) na ilha do Cartógrafo e uma
     **seta na borda da tela** quando ela está fora de vista;
   - a câmera puxa para o meio do caminho entre o player e o alvo;
   - em cada vizinho da ilha do player, quanto falta indo por ali
     (`faltam 1`, ou `custo 4` no Ato III), em verde quando o salto mantém
     o caminho mínimo — é a tabela de distâncias que a BFS/Dijkstra
     calcula;
   - no Ato I, o caminho dourado e um arco tracejado no próximo pulo;
   - bolinhas (ou `2 / 5`) acima da cabeça do player com os saltos gastos.

   Um salto que **não aproxima** falha na hora ("ESSE SALTO NAO APROXIMA")
   e o caminho certo a partir dali pisca em dourado ("de C o melhor era:
   C > E > J") antes de ele fugir. Estourar o tempo faz o mesmo.
   **Corte de Aresta** (Atos I e II): com 30% da perseguição passado ele
   avisa ("ELE VAI CORTAR B-J!"), a aresta pisca e é cortada (some do grafo
   até a rodada acabar). Só corta se sobrar outro caminho; o caminho, o
   orçamento e as guias são refeitos (+3 s).
5. **Exposto** — encontrado, ele perde o escudo de bússola e fica tonto.
   **Rota perfeita**: com pelo menos metade do tempo sobrando, +2 s de
   janela e o primeiro golpe **crítico** (dano ×2, hit-stop, respingo).

A cada rodada as órbitas ficam mais rápidas e a perseguição mais curta; a
distância até o alvo cresce com o ato e as rodadas (de 2 até 4 saltos).

### Golpes (`boss/cartographer_strikes.dart`)

Mesmo molde do Golpe da Raiz da Árvore: **telegrafia** (faixa com o nome do
golpe e a regra, o mapa inteiro em quadro, cada ilha marcada com quando o
golpe chega nela), **liberação** (ele lança: anel de choque, hit-stop,
tremor), **percurso** (o golpe anda pelo grafo na ordem do algoritmo) e
**desfecho** (ele fica exposto). Cada ilha atingida vira `ok` (segura de
novo).

- **Onda em Largura** (Ato I) — BFS a partir da ilha do player: as ilhas
  `d0`, depois `d1`, `d2`… explodem em gêiseres de tinta a cada 0,85 s. A
  primeira é a do player: é preciso sair durante a telegrafia e voltar para
  uma camada que já passou.
- **Mergulho em Profundidade** (Ato II) — ele mesmo percorre a volta da DFS
  a partir da ilha principal: desce de vizinho em vizinho (`#1`, `#2`…) e,
  sem saída, volta pela pilha. Encostar nele ou estar na ilha em que ele
  pousa machuca. A árvore do mergulho fica acesa em laranja. No fim, ele
  fica tonto na última ilha.
- **Onda de Custo** (Ato III) — três tempestades novas (peso 3) e um
  Dijkstra a partir do player: o raio cai em cada ilha no instante do seu
  custo (`c0`, `c1`… × 0,45 s). Fica seguro quem foge para onde já caiu.
- **Tempestade Final** (Ato III, uma vez, com a vida em 6 ou menos) —
  cartão grande, ele teleporta para uma ilha a até 4 saltos e só o caminho
  mínimo até ela fica dourado; todas as outras ilhas levam raios a cada
  1,3 s. Chegar até ele dá 7 s de janela e golpe crítico; se o tempo (14 s)
  acabar, ele foge.

### Mecânicas por ato

- **Mancha de Grau** (Ato I, `hazards/degree_stain.dart`): no começo de cada
  deriva ele marca a ilha de **maior grau** (empate: a mais perto do player),
  mostra `g4` no vértice e `grau(C) = 4` no HUD; depois de 1,6 s cai uma
  chuva de tinta nela por 1,3 s.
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
| `world/archipelago.dart` | Órbitas, vento, cortes, grafo do quadro atual, carregar o player |
| `world/graph_island.dart` | Uma ilha (arte + colisor do chão; treme e cede) |
| `world/graph_overlay.dart` | Arestas (setas, tempestades, pesos, cortes, pulsos, arco do pulo) e vértices (marcas dos golpes, "faltam N") |
| `world/chase_guides.dart` | Farol do alvo e contador acima do player |
| `boss/cartographer_acts.dart` | Os três atos e os números das mecânicas e dos golpes |
| `boss/cartographer_strikes.dart` | Os quatro golpes (telegrafia → liberação → percurso → desfecho) |
| `boss/cartographer_config.dart` | Vida, dano da espada, tempos da rodada, tinta |
| `boss/cartographer_boss.dart` | O Cartógrafo (idle/ataque/derrota + poses por código, glow do escudo e do crítico) |
| `boss/ink_orb.dart` | Gota de tinta (reta) e cometa (rota pelas ilhas) |
| `hazards/*.dart` | Mancha de Grau, raio de aresta, riscos de vento |
| `fx/grafos_clips.dart` | Clipes de efeito (gêiser, respingo, anel de choque, pilar de raio) |
| `hud/grafos_hud.dart` | `BossHud` + fila/pilha/heap rotulada + contador + adjacência + seta do alvo |
| `audio/grafos_audio*.dart` | Trilha e efeitos (um método por acontecimento) |
| `grafos_debug_keys.dart` | Legenda das teclas de debug |

## Efeitos

Gerados por `tools/grafos/gen_fx.py` (pixel art, uma linha de frames por
folha, desenhados com filtro "nearest"):

| Folha | Frames | Uso |
|---|---|---|
| `effects/ink_geyser.png` | 8 × 48×128 | erupções da Onda em Largura e do Mergulho |
| `effects/ink_splash.png` | 6 × 64×64 | respingos (mergulho, corte, crítico, vitória) |
| `effects/shock_ring.png` | 6 × 128×48 | anel de choque no chão (liberação, atos, exposto) |
| `effects/lightning_pillar.png` | 6 × 40×160 | Onda de Custo e Tempestade Final |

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
  raio, ilha cedendo, carga e liberação dos golpes, gêiser, mergulho,
  corte de aresta, o "vá!" da perseguição e o vento de fundo em loop (mais
  forte no Ato II).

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
- `G` — Ato III: a próxima fixação lança a Tempestade Final.
- `K` — Mancha de Grau agora.
- `P` — tira 3 de vida do Cartógrafo (respeitando o piso do ato).
- `M` — mostra o grau de todos os vértices.

## Executar só esta fase

```
flutter run -t lib/phases/grafos/run_grafos.dart
```
