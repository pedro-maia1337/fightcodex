# Fase Grafos — O Cartógrafo Perdido

Bioma: um céu aberto com ilhas de pedra flutuantes. Cada ilha é um **vértice**
e existe **aresta** entre duas ilhas quando o player consegue pular de uma para
a outra. As ilhas orbitam a ilha principal, então o grafo muda o tempo todo.

Boss: **O Cartógrafo Perdido** — só é alcançável descobrindo caminhos curtos
pelo arquipélago dinâmico, alternando BFS e DFS. Ensina navegação em grafos e
caminho mínimo.

## Arquipélago

- **Ilha principal** (`islands/ilha_principal.png`, vértice `A`): fixa no
  centro; é onde o player começa.
- **Ilhas em órbita** (`islands/ilha.png`): dois anéis elípticos em volta da
  ilha principal, girando em sentidos opostos (5 no anel de dentro, 9 no de
  fora; vértices `B`…`O`).
- **Arestas**: recalculadas a cada quadro pela posição das ilhas
  (`ReachRule`): vão horizontal entre as bordas do chão ≤ `reach.maxGap` e
  desnível ≤ `reach.maxRise`. A regra é simétrica, então o grafo é não
  direcionado e sem pesos. As arestas aparecem/somem com fade.
- Quem está de pé numa ilha em órbita é carregado por ela (`Archipelago`).

Tudo isso vem de `assets/phases/grafos/level/grafos_config.json` (`center`,
`orbitCenter`, `rings`, `reach`). Com os valores atuais o grafo fica conexo
~98% do tempo e a distância típica a partir de `A` é 2–3 saltos.

## A luta (`boss/cartographer_director.dart`)

Cada rodada tem quatro etapas:

1. **Deriva** — as ilhas orbitam e o Cartógrafo, sobre a ilha principal,
   atira gotas de tinta no player (1 de dano; dá para destruí-las com a
   espada).
2. **Mapeamento** — ele "fixa o mapa" (as órbitas param, o grafo fica
   constante), teleporta para uma ilha longe do player e roda uma busca *a
   partir dela* até achar o player, um vértice por vez:
   - rodadas ímpares: **BFS** — visita por camadas usando uma **fila**; cada
     vértice ganha a distância `d0`, `d1`, …
   - rodadas pares: **DFS** — mergulha fundo usando uma **pilha**; cada
     vértice ganha a ordem de visita `#1`, `#2`, …

   O HUD mostra a fila/pilha (o próximo a sair em destaque) e a ordem dos
   visitados; as arestas da árvore da busca acendem (ciano na BFS, laranja na
   DFS). No fim, o caminho encontrado fica dourado.
3. **Perseguição** — o player tem de chegar à ilha do Cartógrafo em **no
   máximo `d` saltos**, onde `d` é a distância mínima (BFS) até ele. Na BFS o
   caminho dourado *é* um caminho mínimo. Na DFS o caminho mostrado costuma
   ser mais longo (o alvo é escolhido para isso quando possível) e o player
   precisa descobrir um mais curto. Os saltos contam desde que o mapa é
   fixado (já durante a animação da busca). Um salto conta quando o player pousa numa
   ilha diferente da atual; cair e renascer na mesma ilha não conta.
   Estourar os saltos ou o tempo faz ele fugir com uma rajada de tinta.
4. **Exposto** — encontrado, ele perde o escudo de bússola e fica tonto por
   alguns segundos: é a hora de bater. Fora dessa janela a espada é
   defletida.

A cada rodada as órbitas ficam mais rápidas, a perseguição mais curta e a
distância até o alvo cresce (de 2 até 4 saltos). Os números ficam em
`boss/cartographer_config.dart`.

- Derrota (vida do player zerada): o mapa recomeça da rodada 1.
- Vitória (`isCompleted`): a vida do Cartógrafo chega a zero.

## Arquivos

| Arquivo | O quê |
|---|---|
| `graph/archipelago_graph.dart` | Grafo puro: vértices, regra de alcance, distâncias |
| `graph/graph_search.dart` | BFS/DFS gravadas passo a passo (fronteira, ordem, árvore) |
| `world/archipelago.dart` | Órbitas, grafo do quadro atual, carregar o player |
| `world/graph_island.dart` | Uma ilha (arte + colisor do chão) |
| `world/graph_overlay.dart` | Arestas e vértices desenhados sobre as ilhas |
| `boss/cartographer_boss.dart` | O Cartógrafo (idle de `boss/idle.png` + poses por código) |
| `boss/ink_orb.dart` | Gota de tinta |
| `hud/grafos_hud.dart` | `BossHud` + fila/pilha + contador de saltos |

## Cena

| Camada | Asset | Parallax | Prioridade |
|---|---|---|---|
| Céu | `background/sky.jpg` | 0.05 | -100 |
| Ilhas distantes (40% de opacidade) | `islands/ilha.png` | 0.12 | -90 |
| Nuvens distantes | `background/clouds_far.png` | 0.15 | -85 |
| Nuvens próximas | `background/clouds_near.png` | 0.3 | -80 |
| Arestas | — | 1 | -20 |
| Ilhas jogáveis | `islands/*.png` | 1 | -10 |
| Vértices | — | 1 | -5 |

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

- `R` — força a queda (respawn na última ilha pisada).

## Executar só esta fase

```
flutter run -t lib/phases/grafos/run_grafos.dart
```
