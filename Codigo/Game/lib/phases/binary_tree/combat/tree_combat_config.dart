// Números do combate contra o boss da Árvore.

library;

import '../../../shared/player/attack_controller.dart';

const String treeBossName = 'O GUARDIAO DA RAIZ';

/// Fase 3 — Árvore Binária: 72 HP (24 por ato), escalando com as espadas da loja.
const int treeBossMaxHp = 72;

const List<int> treeBossActFloors = [48, 24];

const int treeSwingDamage = 1;
const int treeFinisherDamage = 2;

const int treeWispChipDamage = 1;

const double treeBossExposedDuration = 5.5;

const double treeBossRecoverDelay = 1.4;

const double treeDeflectRecoil = 12;

const double treeDeflectHintCooldown = 4;

const double treeBossBodyLeftNative = 60;
const double treeBossBodyTopNative = 150;
const double treeBossBodyWidthNative = 410;
const double treeBossBodyHeightNative = 470;

const double treeBossCoreXNative = 257;
const double treeBossCoreYNative = 341;

const SwordTuning treeSwordTuning = SwordTuning(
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
