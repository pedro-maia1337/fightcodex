// Números visuais e de câmera da fase de Lógica.
//
// A câmera e o ataque seguem a Árvore Binária: mesmo `CameraDirector`
// compartilhado (seguimento vertical com antecipação, enquadramentos e
// kick de zoom) e o mesmo `SwordTuning`. Os valores abaixo só traduzem a
// proporção da Árvore para a escala desta arena.

library;

import 'dart:ui' show Color;

import '../../shared/player/attack_controller.dart';
import '../binary_tree/binary_tree_fx_config.dart';
import '../binary_tree/combat/tree_combat_config.dart';

// ---------------------------------------------------------------------------
// Arena
// ---------------------------------------------------------------------------

const double logicArenaWidth = 2400;
const double logicArenaHeight = 941;
const double logicSceneWidth = 1672;
const double logicFloorTop = 660;
const double logicSpawnX = 700;
const double logicBossSpawnX = 1700;

// ---------------------------------------------------------------------------
// Câmera — mesma proporção jogador/tela da Árvore Binária.
// Na Árvore o Player (escala 0.5) ocupa uma tela de 1100/3 ≈ 367 px de
// altura; aqui ele tem escala 0.8, então a tela tem 367 * 0.8 / 0.5 ≈ 587.
// ---------------------------------------------------------------------------

const double logicPlayerDisplayScale = 0.8;
const double logicCameraZoomFactor = logicArenaHeight / 587;

/// A antecipação vertical da Árvore (100 px na escala 0.5), na escala 0.8.
const double logicVerticalLookahead = 160;

const double logicParallaxMarginSafety = 1.1;

/// Converte tremores e empurrões calibrados na Árvore para esta arena: o
/// mesmo deslocamento na tela pede mais pixels de mundo aqui.
const double logicFeedbackScale =
    logicPlayerDisplayScale / binaryTreePlayerDisplayScale;

/// Zoom e peso do enquadramento enquanto o boss prepara um golpe.
const double logicAttackFrameWeight = 0.45;
const double logicAttackFrameZoom = 0.92;
const double logicWhileFrameZoom = 0.86;
const double logicCinematicZoom = 1.18;

// ---------------------------------------------------------------------------
// Ataque do jogador — o mesmo da Árvore Binária.
// ---------------------------------------------------------------------------

const SwordTuning logicSwordTuning = treeSwordTuning;

const int logicSwingDamage = 4;
const int logicFinisherDamage = 6;

// ---------------------------------------------------------------------------
// Ritmo das cinemáticas
// ---------------------------------------------------------------------------

const double logicIntroDuration = 2.8;
const double logicIntroSkipAfter = 0.6;
const double logicEnrageDuration = 1.3;
const double logicDefeatDuration = 1.6;
const double logicVictoryHold = 1.4;

// ---------------------------------------------------------------------------
// Prioridades
// ---------------------------------------------------------------------------

const int logicPrioritySky = -100;
const int logicPrioritySkyFar = -90;
const int logicPriorityCity = -80;
const int logicPriorityShafts = -70;
const int logicPriorityArches = -60;
const int logicPriorityLanterns = -55;
const int logicPriorityMotesBack = -50;
const int logicPriorityGround = -20;
const int logicPriorityGroundFx = -5;
const int logicPriorityDim = -2;
const int logicPriorityBossFx = 3;
const int logicPriorityProjectile = 4;
const int logicPriorityImpactFx = 6;
const int logicPriorityMotesFront = 12;

const int logicPriorityForegroundFrame = -14;
const int logicPriorityVignette = -10;
const int logicPriorityCinematicOverlay = 10;
const int logicPriorityHud = 20;

// ---------------------------------------------------------------------------
// Paleta: âmbar do templo, ciano do código, magma do for.
// ---------------------------------------------------------------------------

const Color logicSkyFill = Color(0xFF8D75A2);
const Color logicCyan = Color(0xFF4DF0F7);
const Color logicCyanHot = Color(0xFFC8FFFD);
const Color logicAmber = Color(0xFFFFB347);
const Color logicAmberHot = Color(0xFFFFE6A3);
const Color logicMagma = Color(0xFFFF5A1F);
const Color logicDanger = Color(0xFFFF3B4E);
const Color logicHudText = Color(0xFFF6ECFF);
const Color logicHudLife = Color(0xFFFF6B7A);
const Color logicHudDim = Color(0xFF3A2A4A);
const Color logicShadeTint = Color(0xFF1B0F2E);

const String logicBossName = 'SENTINELA DO FLUXO';
