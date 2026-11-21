# Fase Grafos — O Cartógrafo Perdido

Bioma: um céu aberto com ilhas de pedra flutuantes. Cada ilha é um **vértice**
e existe **aresta** entre duas ilhas quando o player consegue pular de uma para
a outra. As ilhas orbitam a ilha principal, então o grafo muda o tempo todo.

Boss: **O Cartógrafo Perdido** — ele se teleporta de ilha em ilha, rápido,
**na ordem de uma busca**. A fila, a pilha ou o heap no HUD dizem para onde
ele vai: quem lê a estrutura chega antes e o embosca. A luta tem **três
atos**, cada um com um pedaço da aula de grafos do Silvio:
vértices/arestas/grau e BFS (Ato I), grafo direcionado e DFS (Ato II), grafo
ponderado e Dijkstra (Ato III).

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
  saltos entre o Cartógrafo e o player (e mais duas ao acaso) ganham uma
  **tempestade** e pesam `stormWeight` (3); as outras pesam 1. Com o mapa
  fixado os pesos aparecem no meio de cada aresta.
- Quem está de pé numa ilha em órbita é carregado por ela (`Archipelago`).

Tudo isso vem de `assets/phases/grafos/level/grafos_config.json` (`center`,
`orbitCenter`, `rings`, `reach`). Com os valores atuais o grafo fica conexo
~98% do tempo e a distância típica a partir de `A` é 2–3 saltos.

## A luta (`boss/cartographer_director.dart`)

Os atos ficam em `boss/cartographer_acts.dart` (`CartographerAct`, no mesmo
molde do `FuryAct` da Árvore). A vida do Cartógrafo é **36**, com um
**piso por ato** (24, 12, 0) — as marcas da barra de vida —, igual aos
bosses da Lista Encadeada e da Árvore (e o mesmo dano da espada: 1 no
golpe, 2 no finalizador). Cada atordoamento aceita **no máximo 3 golpes**
(o combo inteiro): no terceiro ele se recompõe em 0,35 s, por mais tempo
que restasse na janela. Ao chegar no piso a espada
para de ferir, o mapa "se redesenha" e, depois da fuga, começa o próximo ato
com cinemática (faixas, cartão com o nome do ato, flash, anel de choque,
zoom, stinger e troca de trilha) e 1 de vida devolvida ao player. O céu
escurece a cada ato e, no cartão de cada ato, o Cartógrafo toma a **forma
gigante** (cresce 35% com uma aura na cor da busca do ato). A luta abre com
um cartão do nome do boss antes do cartão do Ato I.

**Uma ideia por ato.** Cada ato só tem golpes da busca dele — no mesmo
espírito da Lista Encadeada, que cortou o repertório para dois ataques. O
Dijkstra não aparece antes do Ato III; o topo escondido da pilha (`hideTop`)
e as ilhas que cedem (`crumble`) continuam no código, desligados em todos os
atos.

| Ato | Golpes (antes da caçada) | Caçada | Regras novas |
|---|---|---|---|
| I · VÉRTICES E ARESTAS | Traçado em Largura | BFS (fila) | — |
| II · MÃO ÚNICA | Traçado em Profundidade, Rota em Profundidade, Mergulho | DFS (pilha) | vento (grafo direcionado) |
| III · O PESO DO CAMINHO | Traçado do Menor Custo ×2, Rota do Menor Custo ×2, Mergulho (por volta do sorteio) | Dijkstra (heap) | tempestades (pesos) |

Se ele termina a caçada sem ser emboscado, lança a rajada de tinta e some.

Os golpes de cada ato saem **sorteados sem repetir**: todos aparecem antes de
algum voltar.

Cada rodada:

1. **Deriva** (2,5 s) — as ilhas orbitam e o Cartógrafo, sobre a ilha
   principal, atira gotas de tinta (1 de dano; a espada as destrói). É
   curta: só o mapa se redesenhando entre um golpe e outro.
2. **Golpe** — ele fixa o mapa (as órbitas param) e lança um golpe do ato
   (abaixo). Alcançado, aparado ou exausto, ele fica
   exposto; depois da janela, com o mapa ainda fixado, vem a caçada. Se a
   rota falha, ele lança a rajada e a caçada começa logo.
3. **Caçada** (`boss/cartographer_hunt.dart`) — ele fixa o mapa (as
   órbitas param), some na tinta e começa numa ilha a 2–3 saltos do player
   (marcada com `!`). Na primeira caçada de cada busca, uma faixa explica a
   estrutura ("FILA: ele salta na ordem em que as ilhas entraram"…), por
   2 s; nas outras, só o nome no HUD e 1 s de marca. Daí ele **salta de ilha em ilha na
   ordem da busca do ato a partir dali** — a BFS, a DFS (só a favor do
   vento) ou o Dijkstra (com as tempestades): 5 saltos, mais um por rodada
   do ato e por ato (até 9). Em cada ilha:
   - **reaparece** saindo da tinta (`boss/teleporte.png` ao contrário). A
     busca anda um passo: a ilha ganha a marca da busca (`d2`, `#3`,
     `c4`), a aresta da árvore acende e o HUD mostra a fila/pilha/heap
     depois de expandi-la (`SAI`, `TOPO`, `MENOR`) — **quem sai primeiro
     é para onde ele vai**;
   - **emboscada**: nos primeiros 0,6 s depois de reaparecer, a espada o
     pega. Ele fica tonto (`boss/atordoado.png`) 5 s, com o primeiro golpe
     **crítico**; sem ter levado dano na caçada, +2 s ("EMBOSCADA
     PERFEITA");
   - passada a janela, se o player está na ilha dele, ele **corta com o
     compasso** (`boss/golpe.png`: o 1º frame segura 0,34 s como aviso; o
     corte pega quem está na frente dele, na altura do chão — pule por
     cima). Senão, numa ilha sim, noutra não, ele **conjura**
     (`boss/conjurar.png`) uma gota de tinta mirando o player;
   - **some** na tinta e a próxima ilha fica marcada (`!`, a marca no chão,
     o farol, a seta na borda da tela e a seta acima do player com o tempo
     que falta). O tempo sumido cai a cada rodada (0,5 s → 0,22 s); no
     Ato III cresce com o custo a mais (0,4 s por ponto): **as tempestades
     o atrasam**.

   A marca só aparece ~0,8 s antes de ele chegar — pouco para reagir de
   longe. Para emboscá-lo é preciso **ler a estrutura e estar 1–2 saltos à
   frente**.
   Se ele termina os saltos sem ser pego, lança a rajada de tinta e some.
4. **Exposto** — sem o escudo de bússola, ele apanha da espada (até 3
   golpes). Depois ele some e a próxima rodada começa.

A cada rodada as órbitas ficam mais rápidas, a caçada mais longa e os saltos
mais rápidos; nas rotas, o alvo fica mais longe e o tempo por salto cai.

### Golpes de rota (`boss/cartographer_route.dart`) — o centro da fase

Feitos a partir da perseguição antiga, em que o caminho aparece. Os dois
seguem o mesmo roteiro:

1. **Ele vai para uma ilha longe** (2 saltos, crescendo até 4), escolhida
   para o algoritmo fazer diferença: na DFS, uma ilha em que a rota da
   pilha é **mais longa que a mínima**; no Dijkstra, uma em que a rota
   mais barata **não é a de menos saltos**.
2. **A busca roda passo a passo a partir da ilha do player**, com a pilha
   ou o heap rotulados no HUD (`TOPO`, `MENOR`), a marca de cada ilha
   (`#3`, `c4`) e a árvore acendendo. Na primeira rota de cada busca, uma
   faixa explica a estrutura e a busca anda 0,42 s por vértice; nas
   outras, sem faixa, 0,26 s por vértice. Mover-se durante a busca é
   livre.
3. **A rota aparece** numerada (1,6 s na primeira vez, 1 s depois), com a
   comparação: "DFS achou 5
   saltos... o menor tem 3" / "custo 4 em 4 saltos · o de 2 saltos custa
   6".
4. **Corrida**: `PULE 1` grande e pulando na próxima ilha, os números das
   outras, setas douradas andando pela rota, arco tracejado do pulo,
   ponteiro acima do player, farol na ilha dele e a rota como texto no HUD
   (`ROTA A > [C] > F  9s`). Tempo: 4 s + 2,6 s por salto (cai a cada
   rodada, até 1,7 s). Chegar na ilha dele o expõe (5 s); **rota perfeita**
   (sem sair dela e com 30% do tempo sobrando): +2 s e golpe crítico.
   Acabou o tempo: a rota que faltava pisca ("de C faltava: C > E > J"),
   ele lança a rajada e a caçada começa.

- **Rota em Profundidade (DFS)** — ensina que a DFS acha **um** caminho, não
  o menor, e como a pilha decide a ordem.
  - **"Qual sai da pilha?"**: até duas vezes na busca, se o próximo a sair
    e pelo menos mais um vértice da pilha estão a um salto do player, a
    busca para, o topo vira `?` e o player tem 4 s para pular para quem sai
    primeiro. Acertar soma +1 s à janela exposta.
  - Na corrida, **cometas de tinta** descem a rota da ilha dele até o
    player (a espada os estoura).
  - **Sair da rota** faz a DFS refazer a rota a partir da ilha nova (luz
    correndo por ela, "FORA DA ROTA · DFS REFEZ A ROTA -1.5s"): custa
    1,5 s. No Ato II a rota só vai a favor do vento.
- **Rota do Menor Custo (Dijkstra)** — ensina que o Dijkstra mede **custo**,
  não saltos.
  - Antes da busca, **tempestades** (peso 3) caem em todas as arestas do
    caminho de menos saltos até ele e em mais duas ao acaso; os pesos
    aparecem nas arestas e na lista de adjacência.
  - Na corrida o player tem um **orçamento de custo**: o custo da rota mais
    barata + 1 (`custo 2/6 · falta 3` no HUD). **Cada salto gasta o peso
    da aresta**: atravessar uma tempestade gasta 3 ("TEMPESTADE: +3 DE
    CUSTO"). Se o que já foi gasto mais o caminho mais barato dali não
    cabe, ele escapa ("NAO CABE: gasto 4 + falta 3 > 6"). Cortar caminho
    pelo atalho de menos saltos estoura o orçamento: só a rota do Dijkstra
    chega.
  - Sair da rota (sem estourar) faz o Dijkstra refazer a rota mais barata
    dali, sem perder tempo: o custo já é o castigo.

### Traçado e Mergulho (`boss/cartographer_strikes.dart`)

Mesmo molde do Golpe da Raiz da Árvore: **telegrafia** (na primeira vez,
faixa com o nome e a regra, 2,2 s; depois só o nome, 1,3 s; o mapa inteiro
aparece no primeiro segundo e depois a câmera segue o player), **liberação**
(ele conjura com o mapa; anel de choque, hit-stop, tremor), **percurso** e
**desfecho** (ele cai exausto e fica exposto 3,6 s; sem dano no golpe,
crítico). Nenhum feitiço termina mais com mergulho.

- **Traçado** (todos os atos) — **o golpe-assinatura**, no molde do Golpe
  da Raiz da Árvore (a bola de fogo percorrendo o caminho da busca
  binária). Na telegrafia ele sobe sobre a ilha dele e toma a **forma
  gigante** (cresce 45%, com aura e raios na cor da busca — tudo por
  código, sem arte nova); a ilha dele fica marcada com `!`. Na liberação a
  ilha dele leva o **baque** (quem ficou nela leva dano e é jogado longe) e
  um **rio de tinta** sai dela e percorre a árvore da busca do ato. Cada
  trecho do rio corre por uma aresta (0,75 s no mínimo: é o aviso — a ilha
  de destino fica vermelha e ganha a marca de pouso) e, quando chega, a
  ilha **explode** (gêiser e anel grandes, ping cada vez mais agudo,
  tremor) e machuca quem está nela; as que já explodiram ficam seguras
  (`ok`). Cada ilha mostra a marca da busca (`d2`, `#3`, `c4`). A hora de
  cada ilha é `1,2 s + (chave − 1) × unidade`:
  - **BFS (Ato I)** — chave = camada, 1 s por camada: o rio se espalha em
    **ondas**, todas as ilhas de uma camada juntas;
  - **DFS (Ato II)** — chave = ordem de visita, 0,7 s por ilha: o rio
    **desce fundo** antes de voltar, uma ilha de cada vez, só a favor do
    vento;
  - **Dijkstra (Ato III)** — chave = custo acumulado, 0,55 s por ponto:
    tempestades caem em 4 arestas ao acaso e o rio **demora** nelas (e cai
    um raio na ilha).

  Ilhas que explodiriam depois de 8,2 s ficam de fora. No fim ele perde a
  forma gigante e cai exausto na ilha dele (3,6 s exposto; sem dano no
  golpe, crítico). Ensina, vendo, a ordem em que cada busca visita o grafo.
- **Mergulho** (Atos II e III) — o teste de reação. São 3 + o ato
  mergulhos (4 no Ato II, 5 no III). Antes de cada um, uma **pausa
  sorteada** (0,15–0,9 s); então ele **agacha mirando** a ilha do player
  (60%) ou **uma vizinha dela**, com o **tempo de mira sorteado** (0,25–0,7
  s; no Ato III, 0,2–0,5 s) — a marca vermelha fecha no chão e o farol
  marca a ilha. Ele **salta num arco** (0,55 s) com um rastro de cópias
  violetas e **pousa** com meias-luas de tinta (`effects/dive_impact.png`):
  encostar nele no ar machuca, o pouso machuca quem está perto e solta
  **estilhaços rasantes** para os dois lados (pule por cima). Logo depois do
  pouso vem uma brecha de 0,45 s: **a espada apara o mergulho** — faísca,
  hit-stop, e ele fica tonto ali mesmo (4,5 s) com golpe crítico. Sem
  aparar nenhum, ele cai exausto onde pousou por último.

### Mecânicas por ato

- **Vento** (Ato II): pular contra a seta de uma aresta faz uma rajada
  empurrar o player de volta. Riscos de vento giram em volta do arquipélago.
- **Tempestades** (Ato III): arestas com peso 3 no Traçado, na rota e na
  caçada.
- **Lista de adjacência** no HUD só com o mapa fixado (`ADJ F : B E G`,
  `ADJ F -> B E`, `ADJ F : B(1) E(3)`); com as ilhas girando ela mudaria a
  cada instante.

### Câmera, escala e leitura

- O Cartógrafo é desenhado em **1,15×** (~105 px, quase 2× o player; a
  1,75× e a 1,4× ele cobria demais a tela). Alcances que
  dependem do tamanho dele (corte do compasso, contato e pouso do
  mergulho, sombra) foram ajustados junto.
- A câmera fica **perto da ação** (zoom 0,85 na caçada, na corrida e nos
  golpes); o mapa quase inteiro (0,6) só aparece por um instante — o
  começo de um golpe, a busca de uma rota, a marca de onde a caçada
  começa. O Traçado abre para 0,68, para o rio aparecer.
- Arestas mais grossas, medalhão do vértice maior e letras do grafo de
  11–13 px de mundo (antes 7–10).
- Faixas explicativas só na primeira vez de cada golpe/busca; depois, só o
  nome no aviso do HUD.

- Queda: cair do arquipélago custa 1 vida (`cartographerFallDamage`, como
  na Lista Encadeada) e o player renasce na última ilha pisada.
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
| `world/graph_overlay.dart` | Arestas (setas do vento, tempestades, pesos, árvore da busca, pulsos) e vértices (marca da busca, `!` de onde ele vai reaparecer, marcas dos feitiços) |
| `world/chase_guides.dart` | Farol da ilha dele (ou da próxima) e ponteiro acima do player com o tempo até ele reaparecer |
| `boss/cartographer_acts.dart` | Os três atos e os números da caçada, das mecânicas e dos feitiços |
| `boss/cartographer_hunt.dart` | A caçada: saltos na ordem da busca, emboscada, corte do compasso, feitiços curtos |
| `boss/cartographer_route.dart` | Os golpes de rota: Rota em Profundidade (DFS) e Rota do Menor Custo (Dijkstra) — busca a partir do player, rota numerada, corrida, "qual sai da pilha?", cometas, orçamento de custo |
| `boss/cartographer_strikes.dart` | Traçado (o rio de tinta na ordem da busca do ato) e Mergulho (telegrafia → liberação → percurso → desfecho) |
| `boss/cartographer_config.dart` | Vida, dano da espada, tempos da rodada, tinta |
| `boss/cartographer_boss.dart` | O Cartógrafo (idle/ataque/conjurar/golpe/teleporte/mergulho com rastro/tonto/derrota + flutuar e piscar por código, glow do escudo e do crítico) |
| `boss/ink_orb.dart` | Gota de tinta |
| `hazards/*.dart` | Projéteis (estilhaço, bomba) e marca de pouso, riscos de vento |
| `fx/grafos_clips.dart` | Clipes de efeito (gêiser, respingo, anel de choque, pilar de raio, faísca, estilhaço, bomba, pouso) |
| `hud/grafos_hud.dart` | `BossHud` + fila/pilha/heap rotulada + visitados + adjacência + seta do alvo |
| `audio/grafos_audio*.dart` | Trilha e efeitos (um método por acontecimento) |
| `grafos_debug_keys.dart` | Legenda das teclas de debug |

## Efeitos

Gerados por `tools/grafos/gen_fx.py` (pixel art, uma linha de frames por
folha, desenhados com filtro "nearest"):

| Folha | Frames | Uso |
|---|---|---|
| `effects/ink_geyser.png` | 8 × 48×128 | ilhas explodindo no Traçado (em 2,4×) |
| `effects/ink_splash.png` | 6 × 64×64 | respingos (estilhaço chegando ou estourado, crítico, vitória) |
| `effects/shock_ring.png` | 6 × 128×48 | anel de choque no chão (liberação, rajadas, pousos, bombas, atos) |
| `effects/lightning_pillar.png` | 6 × 40×160 | raio na ilha quando o rio do Traçado chega por uma tempestade |
| `effects/parry_spark.png` | 6 × 72×72 | mergulho aparado |
| `effects/ink_shard.png` | 4 × 32×32 | estilhaço de tinta girando (loop) |
| `effects/storm_bomb.png` | 4 × 40×40 | bomba de tempestade crepitando (sem uso desde que o Bombardeio de Custo saiu) |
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
| Perigos (marcas de pouso) | — | 1 | 5 |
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
  um loop por ato (32 compassos: 83, 71 e 62 s, como as trilhas da Árvore
  e da Lista), mesma harmonia (mi menor) e tema, 92 → 108 → 124 BPM, com
  mais camadas a cada ato (o arpejo "visita" as notas do acorde como uma
  busca). Parte A (Em C G D, o tema) e parte B (C D Em Em Am C D D, um tema
  próprio), com virada de tons antes de cada parte nos Atos II e III.
  Crossfade na troca de ato.
- `audio/music/stinger_{act,victory,defeat}.mp3` — 6 / 9 / 6,5 s: o
  acorde, a cabeça do tema na flauta (na vitória, o tema em mi maior) e
  uma cauda longa.
- Os efeitos são gerados antes da trilha com a mesma semente, então mudar a
  trilha não muda nenhum efeito.
- `audio/sfx/*.wav` — player (pulo, pouso, dash, espada), tinta, mapa
  fixando, um ping por passo da busca (mais agudo quanto mais fundo),
  encontrado, crítico, mancha, rajada de vento, antecipação certa/errada,
  raio, ilha cedendo, carga e liberação dos golpes, gêiser, mergulho e o
  vento de fundo em loop (mais forte no Ato II). A caçada reaproveita
  esses sons (teleporte em cada salto, `dive_dash` no corte do compasso,
  `parry` na emboscada); `go`, `route_step`,
  `recalc` e os de antecipação eram da perseguição antiga e não tocam
  mais.
- Dos golpes novos (`shard_fire`, `bomb_whistle`, `route_step`,
  `recalc`): cada um com semente própria, e dá para gerar só eles sem o
  `ffmpeg`: `python -I tools/grafos/gen_audio.py shard_fire bomb_whistle
  route_step recalc`.

## Arte

Os originais em alta resolução ficam em `source/`, fora do
`pubspec.yaml`, com fundo magenta (`ilha_laje.png`, `ilhaBoss.jpg`) ou verde
(`cloud1.jpg`, `cloud2.jpg`). `islands/ilha_principal.png` é o
`ilhaBoss.jpg` com o fundo removido por chroma key, recortado e reduzido a
1/4. `islands/ilha.png` (a ilha em órbita) é uma **laje rasa** — 180×39,
chão no topo e corpo de ~38 px — para que a pedra de uma ilha não cubra o
chão das ilhas logo abaixo nem esconda o pulo, as setas e os números da
rota (com a ilha funda antiga, 99% dos quadros tinham algum chão coberto;
com a laje, 8%). Ela é gerada de `source/ilha_laje.png` por
`tools/grafos/process_island.py` (chroma key, leitura da grade da pixel art
e ampliação "nearest" até a largura antiga, para o alcance do grafo não
mudar). O medalhão de rosa dos ventos no meio dela é onde o vértice é
desenhado (`badgeY` no JSON; sem `badgeY`, 58 px abaixo do chão). As de nuvens
(`clouds_far.png`, `clouds_near.png`) mantêm a resolução cheia e o
enquadramento original. O céu (`background/sky.jpg`) é opaco. Para trocar a arte, gere de novo
com o mesmo fundo, refaça a remoção e ajuste `islandSprites.scale` e as linhas
de `ground` (e `badgeY`) no JSON — o `process_island.py` imprime os valores.

O Cartógrafo tem duas animações, cada uma com 4 frames de 81×92 numa linha,
virados para a direita, desenhadas em 1,15× (1 px de arte = 1,15 px de mundo):

- `boss/idle.png` — parado, em loop (0,3 s por frame).
- `boss/ataque.png` — lançar a tinta (0,12 s por frame, sem loop): puxa o
  braço, gira sobre a cabeça, estica para cima e lança para a frente. A gota
  nasce na ponta da mão no 4º frame (`cartographerHandX/YNative`), mirando
  onde o player está naquele instante. Toca a cada gota da deriva e antes
  da rajada de fuga (ele só some depois de lançar). Na caçada, as gotas
  saem da animação de conjurar.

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

Na caçada ele ganhou quatro folhas, geradas de `source/boss_teleporte.png`,
`boss_golpe.png`, `boss_conjurar.png` e `boss_atordoado.jpeg` (fundo branco)
por `tools/grafos/process_boss_sheets.py`. Essas artes não têm grade de
pixel regular, então o script reduz por média de área (o corpo de pé com a
altura do idle; o golpe pela distância entre os olhos, porque a arte dele é
desenhada menor) e alinha cada frame pelos olhos — o par de manchas
amarelas com o escuro do capuz entre elas. 4 frames cada, virados para a
direita, olhos no centro horizontal; a "linha da base" de cada folha fica na
altura da base do idle (linha 88):

| Folha | Frame | Base | Uso |
|---|---|---|---|
| `boss/teleporte.png` | 107×91 | 86 | some na tinta (0,07 s/frame); ao contrário, reaparece |
| `boss/golpe.png` | 200×100 | 98 (pés) | corte com o compasso (0,34/0,08/0,16/0,26 s; machuca no 3º) |
| `boss/conjurar.png` | 180×135 | 133 | feitiços (o feitiço sai no 4º frame, da ponta do mapa) |
| `boss/atordoado.png` | 114×93 | 86 | exposto/tonto, em loop (0,22 s/frame) |

A flutuação vem do código, não da arte. Sobre as animações, o código faz:
flutuar, exposto (balança tonto, "?" girando), dano (pisca branco), o fade
quando ele some sem o teleporte e o escudo de bússola. Ele espelha para
olhar o player.
`boss/sprite.png` (frame único antigo) não é mais usado.

## Teclas de debug

`H` mostra/esconde a legenda (`DebugHelpOverlay`).

- `R` — força a queda (respawn na última ilha pisada).
- `N` — leva a vida ao piso do ato (o próximo ato começa depois da fuga).
- `B` — fixa o mapa agora (golpe do ato e caçada).
- `1`–`4` — fixa o mapa lançando a Rota em Profundidade, a Rota do Menor
  Custo, o Mergulho ou o Traçado (com a busca do ato), em qualquer ato.
- `P` — tira 3 de vida do Cartógrafo (respeitando o piso do ato).
- `M` — mostra o grau de todos os vértices.

## Executar só esta fase

```
flutter run -t lib/phases/grafos/run_grafos.dart
```

### Artes geradas (efeitos e poses novas)

As artes geradas ficam em `source/` e são convertidas por dois scripts
(rodar a partir de `Codigo/Game`):

- `tools/grafos/process_fx_sheets.py` — `source/fx_*.png` (fundo preto)
  viram as folhas de `effects/`: acha os quadros pelos vales do perfil de
  colunas, cola cada um numa célula comum (base no chão para gêiser, raio
  e pouso; centro para o resto), tira o preto (alfa = canal mais forte) e
  reduz por média de área até o dobro do tamanho de exibição
  (`GrafosClip.density = 2`). A cabeça do rio sai com 3 linhas, uma por
  busca (matiz girado para ciano, laranja e roxo). Também gera a faixa de
  luz das arestas (`effects/edge_bridge.png`, repetida e correndo ao longo
  de cada aresta comum). A moldura de primeiro plano gerada foi tirada:
  cobria os cantos da tela e a vida do player.
- `tools/grafos/process_boss_sheets.py` — além das folhas da caçada, gera
  `boss/tracado.png` (o Traçado: ergue o mapa, ele arde e no 4º frame
  despeja o rio; fica nesse frame até o rio acabar), `boss/furia.png`
  (abertura de cada ato) e `boss/dano.png` (recua a cada golpe da espada).

As duas ilhas geradas como variação não entram no jogo: são lajes bem mais
finas que a `ilha.png` (o medalhão do vértice não cabe) e de outra pedra.

