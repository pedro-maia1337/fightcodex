// Números da luta contra o Cartógrafo Perdido.

library;

import '../../../shared/player/attack_controller.dart';

const String cartographerName = 'O CARTOGRAFO PERDIDO';

/// Vida padronizada com os bosses da Lista Encadeada (`bossMaxHp`) e da
/// Árvore Binária (`treeBossMaxHp`): 36, com pisos de ato em 24 e 12
/// (`cartographerActs`), 12 de vida por ato.
const int cartographerMaxHp = 36;

/// Dano da espada: golpe normal e o segundo golpe do combo (os mesmos da
/// Lista e da Árvore).
const int cartographerSwingDamage = 1;
const int cartographerFinisherDamage = 2;

/// Cair do arquipélago custa uma vida (como nas outras fases).
const int cartographerFallDamage = 1;

/// Golpes que uma janela exposta (atordoamento) aceita: no último, ele se
/// recompõe em [cartographerRecoverAfterLastHit] s, por mais tempo que
/// ainda restasse. Com o combo (1 + 2 + 1) e o crítico, um atordoamento
/// tira de 4 a 5 de vida — cerca de 3 atordoamentos por ato.
const int cartographerMaxHitsPerStun = 3;
const double cartographerRecoverAfterLastHit = 0.35;

/// Duração da apresentação antes da primeira rodada.
const double cartographerIntroDuration = 3.0;

/// Deriva: as ilhas orbitam e o Cartógrafo atira tinta. Curta: é só o
/// mapa se redesenhando entre um golpe e outro.
const double cartographerDriftDuration = 2.5;

/// Tempo para as órbitas pararem (ou voltarem) ao fixar o mapa.
const double cartographerFreezeEase = 0.7;

/// Pausa depois de uma falha (ele foge) e depois da janela exposta.
const double cartographerRecoverDuration = 1.6;

/// Velocidade das órbitas: multiplicador por rodada, com teto.
const double cartographerOrbitSpeedStep = 0.15;
const double cartographerOrbitSpeedMax = 1.6;

/// Altura em que ele flutua acima do chão de uma ilha.
const double cartographerHoverHeight = 60;

/// Tinta: intervalo entre disparos na deriva, velocidade e vida.
const double inkOrbInterval = 1.2;
const double inkOrbSpeed = 280;
const double inkOrbLifetime = 3.5;
const double inkOrbRadius = 9;
const int inkOrbDamage = 1;

/// Rajada ao fugir sem ter sido pego.
const int inkBurstCount = 5;
const double inkBurstSpread = 0.5;

/// Tempo da tela de derrota antes de recomeçar.
const double cartographerDefeatDuration = 3;

/// Empurrão quando a espada bate no escudo.
const double cartographerDeflectRecoil = 14;

const SwordTuning cartographerSwordTuning = SwordTuning(
  speed: 1.3,
  comboWindow: 0.4,
  airAttack: true,
  inputBuffer: 0.22,
  recoveryCancel: true,
  turnDuringWindup: true,
  groundMoveFactor: 0.25,
  airMoveFactor: 0.85,
  airAttackFallDamping: 0.25,
  airAttackGravityFactor: 0.45,
  lunge: 10,
  reachFactor: 1.15,
  heightFactor: 1.4,
);
