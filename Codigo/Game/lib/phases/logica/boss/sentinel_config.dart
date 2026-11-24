// Números da luta contra a Sentinela do Fluxo.

library;

import '../logica_assets.dart';

const String sentinelName = 'SENTINELA DO FLUXO';

/// Escala da folha no mundo: a altura de pé (120 px da folha) vira 195 px,
/// ~2,2× a altura do jogador (88 px). Os outros bosses ficam perto de 2×:
/// o Vagoneiro tem 210 px para um jogador de 110, o Cartógrafo 106 para 55.
const double sentinelStandingWorldHeight = 195;
const double sentinelScale = sentinelStandingWorldHeight / sentinelStandingHeight;

/// Corpo que a espada acerta (px do mundo).
const double sentinelHurtWidth = 110;
const double sentinelHurtHeight = 185;

/// Vida padronizada com os outros bosses (Lista, Árvore, Grafos): 36, com
/// pisos de ato em 24 e 12 (`sentinelActs`), 12 de vida por ato.
const int sentinelMaxHp = 36;

/// Dano da espada: golpe normal e o segundo golpe do combo.
const int sentinelSwingDamage = 1;
const int sentinelFinisherDamage = 2;

/// Golpes que uma janela de contra-ataque aceita (um combo): no último, ela
/// se recompõe em [sentinelRecoverAfterLastHit] s.
const int sentinelMaxHitsPerWindow = 3;
const double sentinelRecoverAfterLastHit = 0.35;

/// Cair das pontes custa uma vida, como na Lista e nos Grafos.
const int sentinelFallDamage = 1;

/// Dano de cada golpe da Sentinela no jogador.
const int sentinelHitDamage = 1;

/// Empurrão quando a espada bate no escudo.
const double sentinelDeflectRecoil = 14;

/// Pausa entre um ataque e o próximo (e depois de um golpe que acertou).
const double sentinelAttackGap = 0.9;

/// Golpe de repulsão no fim do repouso: a Sentinela ergue o martelo por
/// [sentinelRepelWindup] s e bate no próprio chão, arremessando para fora
/// quem estiver na plataforma dela (sem dano). Depois, [sentinelRepelAfter]
/// s até o próximo ataque.
const double sentinelRepelWindup = 0.55;
const double sentinelRepelAfter = 0.55;

/// Altura extra do arco do arremesso para fora do chão dela: alto o
/// bastante para passar por cima das pontes e pousar no refúgio.
const double sentinelRepelRise = 200;

/// Abaixo desta vida, no Ato III, ela entra na fúria final (os três
/// ataques juntos).
const int sentinelFuryHp = 6;

// ---------------------------------------------------------------------------
// Cinemáticas
// ---------------------------------------------------------------------------

/// Cartão do boss antes do Ato I, cartão de cada ato, derrota e vitória.
const double sentinelBossCardDuration = 2.0;
const double sentinelActCardDuration = 2.8;
const double sentinelDefeatDuration = 3.0;
const double sentinelVictoryCardDuration = 4.0;

/// Qualquer tecla pula os cartões depois deste tempo na tela.
const double sentinelCardSkipAfter = 0.6;

/// Depois que a vida chega ao piso do ato, o golpe em andamento é
/// cancelado e o próximo ato começa depois desta pausa.
const double sentinelActBreakPause = 0.7;

// ---------------------------------------------------------------------------
// if/else (Ato I)
// ---------------------------------------------------------------------------

/// Nos primeiros [ifElseReadOnly] s só o código revela o lado; depois o
/// lado esmagado acende (acessibilidade).
const double ifElseReadOnly = 0.6;

/// Tempo do código ao impacto, por ato (o último vale para a fúria).
const List<double> ifElseWindupByAct = [2.6, 2.2, 1.9];
const double ifElseFuryWindup = 1.7;

/// Velocidade da frente da onda do martelo (px/s): do pé da Sentinela à
/// borda da arena leva ~0,35 s — dá para ver chegando e pular.
const double hammerWaveSpeed = 1600;

/// Contra-ataque de quem desviou do martelo.
const double ifElseCounterWindow = 2.4;

/// Altura acima do chão em que o salto escapa da onda do martelo.
const double ifElseJumpClearance = 70;

/// O bug do `=`: tempo até os dois lados explodirem; pausa antes de
/// tentar de novo quando o jogador não golpeia a runa a tempo.
const double equalsBugWindup = 4.5;
const double equalsBugRetryPause = 1.6;

/// Do golpe na runa ao fim do ato: o tempo de ler o `==` e ver o tranco.
const double equalsBugFixedPause = 0.9;

// ---------------------------------------------------------------------------
// for (Ato II)
// ---------------------------------------------------------------------------

/// Do código à primeira explosão (o tempo de calcular os índices) e o
/// intervalo entre as voltas do laço.
const double forReadLead = 2.2;
const double forFuryReadLead = 1.5;
const double forBeat = 0.6;

/// Os orbes só acendem este tempo antes de explodir.
const double forOrbLight = 0.5;

/// Contra-ataque no fim do laço.
const double forCounterWindow = 2.6;

// ---------------------------------------------------------------------------
// while (Ato III)
// ---------------------------------------------------------------------------

/// `while (cristal_laranja)`: aviso de cada tiro (cai com o tempo, com
/// piso) e intervalo entre os tiros.
const double whileCrystalWarning = 0.85;
const double whileCrystalWarningMin = 0.4;
const double whileCrystalInterval = 0.5;
const double whileCrystalIntervalMin = 0.25;

/// `while (x < 3)` sem incremento: intervalo dos tiros e quantas vezes a
/// runa `x = x + 1` precisa ser golpeada (o limite do laço).
const double whileCounterInterval = 1.15;
const double whileCounterFuryInterval = 1.4;
const int whileCounterLimit = 3;
const double whileRuneCooldown = 0.35;

/// Velocidade do disparo do `while` (px/s) e o raio que acerta o jogador.
const double whileBoltSpeed = 460;
const double whileBoltRadius = 20;

/// Pausa do `break;` antes do contra-ataque e o contra-ataque.
const double whileBreakPause = 0.45;
const double whileCounterWindow = 2.4;
