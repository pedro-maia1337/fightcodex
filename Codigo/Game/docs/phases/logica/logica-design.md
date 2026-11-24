# Fase Lógica de Programação — A Sentinela do Fluxo

Bioma: um templo de pedra suspenso, com pontes que mudam de rota quando o
jogador golpeia os cristais. No centro fica a **Sentinela do Fluxo**, um
golem de pedra e bronze que **executa código**: cada golpe dela é um
programa que aparece no painel **Terminal**, com as variáveis no painel
**Memória**. Quem lê o código sabe onde ficar antes do aviso visual. A luta
tem **três atos**, um por bloco da aula de Fundamentos do Felipe Belém
(`hub/lesson/lessons.dart`): condição (`_fbIf`, `_fbOps`), repetição contada
(`_fbFor`) e `while` (`_fbWhile`, `_fbInfinite`).

## Arena

A fase abre direto na arena, com a vinheta da Sentinela (cartão do boss e
do Ato I); não há travessia nem cristal para começar. O jogador começa no
refúgio 1 (`LogicBridgeArena.spawnFor(1)`) e a arena já está fechada
(paredes em x = 640 e 1760).

- **Pontes** (`world/bridge_arena.dart`): cada banco tem uma rota alta
  (`platforms/bridge_upper.png`, runas ciano, suspensa) e uma baixa
  (`bridge_lower.png`, runas âmbar); as duas ficam firmes. Fora das paredes
  só há o abismo (as pontes da antiga travessia saíram: elas cruzavam a
  parede e pareciam um caminho bloqueado).
- **Cristal laranja** (`world/crystal_orange.png`, 4 quadros: apagado,
  aceso, golpeado, aceso calmo), no refúgio 2: é a condição do
  `while (cristal_laranja)`.
- **Queda**: custa 1 vida e o jogador renasce no **último ponto firme
  pisado** (refúgio ou chão central), como a "última ilha" dos Grafos.

## A luta (`boss/sentinel_director.dart`)

Mesmo molde do `CartographerDirector` dos Grafos. A vida da Sentinela é
**36**, com **piso por ato** (24, 12, 0), que são as marcas da barra. A
espada tira 1 no golpe e 2 no finalizador (mais o bônus da loja), e só
fere na **janela de contra-ataque** que o ataque devolve; cada janela
aceita **no máximo 3 golpes** (no terceiro ela se recompõe em 0,35 s). Fora
dela, ou com o escudo do `while`, a espada bate e recua.

Ao chegar no piso, o golpe em andamento é cancelado e, depois de 1 s, vem o
fim do ato. Cada ato abre com cinemática: cartão com o nome do ato, a pose
`act_shift` (o cristal do peito explode em luz), flash, anel de choque,
vinheta musical, troca de trilha e **+1 de vida** para o jogador. A luta abre
com o cartão da Sentinela antes do cartão do Ato I. Qualquer tecla pula os
cartões depois de 0,6 s.

| Ato | Nome | Piso | Ataques (em ciclo) | Fim |
|---|---|---|---|---|
| I | CONDIÇÃO | 24 | `if/else` | o bug do `=` |
| II | REPETIÇÃO | 12 | `for`, `for`, `if/else` | — |
| III | LAÇO | 0 | `while (cristal)`, `for`, `while (x < 3)`, `if/else`; com 6 de vida ou menos, a fúria | vitória |

### Ataques (`attacks/`)

O programa de cada ataque é sorteado em `code/code_programs.dart` (lógica
pura, testada sem o jogo). O Terminal mostra as linhas com a da vez acesa;
a Memória mostra as variáveis, e o valor pisca quando muda ("um = guarda").

- **`if/else`** (`if_else_attack.dart`): `if (ponte >= 2) { esmagar(DIREITA);
  } else { esmagar(ESQUERDA); }`, com a variável (`ponte`, `nota`, `vidas`,
  `idade`) vinda da Memória e operador variado (no começo do Ato I só os de
  ordem; depois `== !=` também). Nos primeiros **0,6 s** só o código revela o
  lado; depois o lado esmagado acende (acessibilidade) e a Sentinela vira as
  costas para ele. O martelo cai e a onda de choque sai do pé da
  Sentinela e corre até a borda da arena (1600 px/s, ~0,35 s), estourando
  `hammer_shockwave` nas pontes conforme passa. O dano vem quando a frente
  passa pelo jogador: quem estava do outro lado, ou pulou na hora, ganha
  2,4 s de contra-ataque. O tempo do código ao impacto cai a cada ato (2,6;
  2,2; 1,9 s).
- **O bug do `=`** (fim do Ato I): `if (ponte = 2)` — o `=` guarda o 2,
  é sempre verdadeiro e **os dois lados explodem** (a Memória passa a
  mostrar `ponte = 2`). Uma runa (`world/code_runes.png`) com o `=` aparece
  na frente da Sentinela: golpeada, vira `==`, o HUD mostra "UM = GUARDA,
  DOIS == COMPARAM" (a lousa do Felipe Belém), o martelo erguido perde a condição
  e a Sentinela leva o tranco; 0,9 s depois começa o Ato II. Sem a runa, o
  bug volta.
- **`for`** (`for_attack.dart`): as pontes ganham as placas 0..4
  (`platforms/bridge_numbers.png`): refúgio 1, banco 1, chão central,
  banco 2, refúgio 2. Variações: `for (i = 0; i < n; i++)` (o primeiro do
  Ato II), `i += 2` e `i <= n` (o erro de "um a mais"), com o `n` na
  Memória. Um orbe apagado (`for_orb`) paira sobre cada ponte; a cada volta
  o `i` muda na Memória e o orbe da ponte `i` **só acende 0,5 s antes de
  explodir** (`orb_pillar` ao longo da ponte inteira, nas duas rotas). Quem
  calculou os índices já está numa ponte segura. O sorteio sempre deixa
  uma ponte segura. A janela de contra-ataque (2,6 s) abre no fim do laço.
- **`while (cristal_laranja)`** (`while_attack.dart`): a Sentinela reacende
  o cristal laranja, se ajoelha com o escudo (`while_channel`) e atira
  (`while_bolt`) com mira avisada, cada vez mais rápido. Golpear o cristal
  laranja deixa a condição falsa: o escudo estilhaça (`shield_shatter`) e
  abre 2,4 s de contra-ataque.
- **`while (x < 3)` sem incremento** (`while_attack.dart`): o Terminal trava
  (laço infinito, `glitch_loop` girando sobre a Sentinela). A runa
  `x = x + 1` aparece longe do jogador; cada golpe aumenta o `x` na Memória e
  muda a runa de lugar. No terceiro, `x < 3` fica falso e o laço termina.
- **Fúria final** (`fury_attack.dart`, Ato III com 6 de vida ou menos): o
  `while (x < 3)` com o domo (`shield_dome`) e os tiros e, dentro dele, o
  martelo do if/else e os orbes do for se alternando. Só a runa acaba com o
  laço; a janela depois dela é a mais longa (3,2 s).

### Derrota e vitória

- **Derrota** (vida do jogador zerada): cartão "DERROTA" e a luta recomeça
  **do Ato I na própria fase**, sem voltar ao hub nem recarregar nada, com o
  jogador de volta ao refúgio 1.
- **Vitória**: a vida chega a zero no Ato III. As pontes se estabilizam, a
  Sentinela desmorona (`defeat`, 6 quadros) com rachaduras de luz; a fase
  registra a conclusão e a conquista **"Fluxo Encerrado"**
  (`assets/achievements/conquista_lg.png`; V36 no banco local, V24 no
  backend).

### Projéteis (`fx/projectile_fx.dart`)

- **Tiro do `while`**: a mira segue o jogador e trava nos últimos 40% do
  aviso (o anel se fecha e fica vermelho), com uma linha tracejada do
  peito até ela e a carga crescendo no peito. O tiro sai com clarão e um
  tranco na câmera, acelera nos primeiros 0,18 s, deixa um rastro que
  afina e esfria e solta brasas; estoura no jogador ou no chão de baixo (as
  pontes suspensas não seguram o tiro).
- **Orbes do `for`**: entram em sequência com um pulo de escala, flutuam
  apagados; ao acender, o canhão dispara um traçador até o orbe, que pulsa
  cada vez mais rápido com um anel de contagem até explodir. A explosão é
  um feixe até a ponte e colunas de luz ao longo dela.

## Câmera e proporção

Mesma conta das outras fases: o jogador (escala 0,8, 88 px) ocupa ~14% da
altura da tela na luta (zoom 0,94; a Lista dá 12,9% e a Árvore 15%). A
câmera segue o jogador e só puxa 30% para o centro da arena; ela abre
(zoom 0,84, 85% para o centro) só no `for` e na fúria, para as cinco
placas caberem. A Sentinela tem 195 px de pé, ~2,2× o jogador (o Vagoneiro
e o Cartógrafo ficam perto de 2×).

## Arquivos

| Arquivo | O quê |
|---|---|
| `logica_phase.dart` | `PhaseDefinition` (fase, conquista) |
| `logica_assets.dart` | Caminhos e medidas das folhas |
| `logica_game.dart` | O `PhaseGame`: cenário, jogador, pontes, Sentinela, HUD, painéis, queda, teclas |
| `logica_fx_config.dart` | Arena, câmera, prioridades e paleta |
| `logica_debug_keys.dart` | Legenda das teclas de debug |
| `run_logica.dart` | Abre só esta fase |
| `code/code_programs.dart` | Os programas (if/else, bug do `=`, for, while), sem Flame |
| `boss/sentinel_config.dart` | Vida, dano, golpes por janela, tempos dos ataques |
| `boss/sentinel_acts.dart` | Os três atos e os ataques |
| `boss/sentinel_boss.dart` | A Sentinela: animações por folha, hitbox, brilho do peito |
| `boss/sentinel_director.dart` | Atos, janelas, espada, cristais, runas, derrota/vitória |
| `boss/sentinel_sword_combat.dart` | Retorno visual da espada |
| `attacks/` | Os ataques (`sentinel_attack.dart` é a base comum) |
| `world/` | Pontes, refúgios, cristais, placas, runas, chão central, arcos |
| `hud/code_panels.dart` | Os painéis Terminal e Memória |
| `fx/logica_clips.dart`, `fx/logic_fx.dart`, `fx/projectile_fx.dart`, `fx/temple_atmosphere.dart` | Clipes das folhas, efeitos em código, peças dos projéteis e atmosfera |
| `audio/logica_audio*.dart` | Trilha e efeitos (um método por acontecimento) |

## Arte

Os originais gerados ficam em `assets/phases/logica/source/` (fora do
pubspec). Os scripts de `tools/logica/` (no molde dos dos Grafos) recortam,
tiram o fundo (magenta nos personagens e objetos, preto nos efeitos),
alinham e reduzem pela grade da pixel art:

- `process_boss_sheets.py` → `boss/` (idle, act_shift, ifelse, for_cast,
  while_channel, stunned, hurt, defeat). Todas as folhas têm o mesmo quadro
  (184×156), com os pés na linha 154 e o cristal do peito na coluna 92;
  cada folha veio numa escala, então a escala sai da altura de pé de um
  quadro de referência. As poses são alinhadas pelas pernas.
- `process_world_sheets.py` → `platforms/`, `world/`, `ui/`, `background/`
  (o céu do Ato III) e o emblema da conquista. A moldura de primeiro plano
  (`source/temple-foreground.png`) saiu do design da arena e não é
  processada.
- `process_fx_sheets.py` → `effects/` (várias artes vieram em grade, não
  em uma linha: o script diz a grade de cada uma).
- `gen_vignette.py` → `ui/vignette.png`.
- `sheet_tools.py` → funções comuns; `--grid <png>` estima a grade.

## Áudio

Gerado por `tools/logica/gen_audio.py` (usa o motor de síntese dos Grafos,
seed fixa, precisa do `ffmpeg`). Efeitos em WAV 32 kHz; trilha em MP3.

- `music/act{1,2,3}_*.mp3`: ré dórico, mesmo tema, a 92, 110 e 128 BPM.
- `music/stinger_{act,victory,defeat}.mp3`; `sfx/temple_ambience.wav` em
  loop (mais baixo durante a luta).
- O `for` sobe uma nota por volta (`for_tick_0..4`), o bug do `=` é um erro
  de compilação desafinado e o fim do laço estilhaça.

## Teclas de debug

`H` mostra/esconde a legenda. Só valem quando a tecla não está ligada a uma
ação do jogador.

- `N` — leva a vida ao piso do ato (no Ato III, vence).
- `P` — tira 3 de vida da Sentinela (respeitando o piso).
- `1`–`5` — próximo ataque: `if/else`, `for`, `while` do cristal,
  `while (x < 3)`, fúria.
- `R` — força a queda.

## Executar só esta fase

```
flutter run -t lib/phases/logica/run_logica.dart
```

Para revisar um quadro sem abrir janela:

```
flutter test test/phases/logica/scene_snapshot_tool.dart --dart-define=SNAPSHOT_OUT=<png> --dart-define=SNAPSHOT_ACT=1
```
