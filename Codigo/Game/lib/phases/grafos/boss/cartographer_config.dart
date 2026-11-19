// Números da luta contra o Cartógrafo Perdido.

library;

import '../../../shared/player/attack_controller.dart';

const String cartographerName = 'O CARTOGRAFO PERDIDO';

const int cartographerMaxHp = 30;

/// Dano da espada: golpe normal e o segundo golpe do combo.
const int cartographerSwingDamage = 1;
const int cartographerFinisherDamage = 2;

/// Duração da apresentação antes da primeira rodada.
const double cartographerIntroDuration = 3.0;

/// Deriva: as ilhas orbitam e o Cartógrafo atira tinta.
const double cartographerDriftDuration = 4.5;

/// Tempo para as órbitas pararem (ou voltarem) ao fixar o mapa.
const double cartographerFreezeEase = 0.7;

/// Um passo da busca na tela (um vértice saindo da fila/pilha).
const double cartographerSearchStep = 0.42;

/// Pausa com o caminho encontrado na tela antes da perseguição.
const double cartographerPathHold = 1.4;

/// Tempo da perseguição: uma folga fixa mais um tempo por salto da rota.
/// O tempo por salto cai a cada rodada, com piso.
const double cartographerChaseLead = 4;
const double cartographerChasePerHop = 2.6;
const double cartographerChasePerHopStep = 0.12;
const double cartographerChasePerHopMin = 1.7;

/// Sair da rota: ela é refeita a partir da ilha nova, e isso custa tempo.
const double cartographerDetourPenalty = 1.5;

/// Distância (em saltos) que o Cartógrafo procura deixar entre ele e o
/// player: começa em 2 e cresce a cada duas rodadas até o máximo.
const int cartographerMinTargetDistance = 2;
const int cartographerMaxTargetDistance = 4;

/// Janela em que o Cartógrafo fica exposto depois de encontrado.
const double cartographerExposedDuration = 5.0;

/// Pausa depois de uma falha (ele foge) e depois da janela exposta.
const double cartographerRecoverDuration = 1.6;

/// Velocidade das órbitas: multiplicador por rodada, com teto.
const double cartographerOrbitSpeedStep = 0.15;
const double cartographerOrbitSpeedMax = 1.6;

/// Altura em que ele flutua acima do chão de uma ilha.
const double cartographerHoverHeight = 70;

/// Tinta: intervalo entre disparos na deriva, velocidade e vida.
const double inkOrbInterval = 1.7;
const double inkOrbSpeed = 280;
const double inkOrbLifetime = 3.5;
const double inkOrbRadius = 9;
const int inkOrbDamage = 1;

/// Rajada ao fugir de uma perseguição falha.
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
