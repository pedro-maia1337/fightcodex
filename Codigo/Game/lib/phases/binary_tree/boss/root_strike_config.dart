// Constantes de tempo, dano, câmera e cores do Golpe da Raiz.

library;

import 'dart:ui' show Color;

import '../binary_tree_assets.dart';

const String bossPunchAssetPath = '${binaryTreeAssetRoot}boss/punch.png';
const double bossPunchCellWidth = 412;
const double bossPunchCellHeight = 345;
const int bossPunchColumns = 4;
const int bossPunchFrameCount = 15;

const double bossPunchDensityRatio = 2;

const List<double> bossPunchStepTimes = [
  0.12, 0.10, 0.10, 0.12, 0.14,
  0.42,
  0.05,
  0.10, 0.08, 0.08, 0.10,
  0.12, 0.12, 0.12, 0.16,
];

const int bossPunchReleaseFrame = 7;

const int bossPunchHoldFrame = 5;

const double bossHoldTremble = 1.6;

const double rootStrikeCooldown = 5.0;

const double rootStrikeFirstDelay = 3.0;

const double rootStrikeGazeDuration = 0.45;

const double rootTelegraphRevealDuration = 0.95;

const double rootStrikeReleaseFrameDelay = 0.35;

const double rootStrikeOutroDelay = 0.8;

const double rootStrikeFrameMarginTop = 30;
const double rootStrikeFrameMarginBottom = 40;
const double rootStrikeFrameMarginSide = 90;

const double rootStrikeMinZoom = 0.42;

const double rootStrikeMaxVisibleHeight = 900;

const String rootStrikeTitle = 'GOLPE DA RAIZ';
const String rootStrikeCaptionPrefix = 'busca binária: ';

const double cinematicLetterboxFraction = 0.05;
const double cinematicLetterboxStiffness = 6;

const double rootStrikeDimAmount = 0.42;
const double rootStrikeDimStiffness = 4;

const double rootReleaseHitStop = 0.07;
const double rootReleaseShakeAmplitude = 7;
const double rootReleaseShakeDuration = 0.35;
const double rootReleaseZoomKick = 0.05;
const double rootReleaseFlashAlpha = 0.22;

const double rootNodeShakeAmplitude = 3;
const double rootNodeShakeDuration = 0.16;

const double rootImpactHitStop = 0.11;
const double rootImpactSlowMoDuration = 0.4;
const double rootImpactSlowMoScale = 0.3;
const double rootImpactShakeAmplitude = 15;
const double rootImpactShakeDuration = 0.7;
const double rootImpactZoomKick = 0.12;
const double rootImpactZoomKickDuration = 0.45;
const double rootImpactFlashAlpha = 0.55;
const double rootImpactFlashDuration = 0.3;

const double rootTelegraphFadeDuration = 0.45;

const Color rootStrikeViolet = Color(0xFFB04DFF);
const Color rootStrikeVioletHot = Color(0xFFE6B8FF);
const Color rootStrikeDanger = Color(0xFFFF3D7F);
const Color rootStrikeCore = Color(0xFFFFF2FF);

const int rootStrikeDamage = 1;

const int rootSlamDamage = 1;
const double rootSlamRadiusX = 125;
const double rootSlamReachUp = 110;
const double rootSlamReachDown = 30;
const double rootSlamKnockbackX = 560;
const double rootSlamKnockbackY = 430;
const double rootSlamControlLock = 0.6;
const double rootSlamWaveDuration = 0.45;

const double rootGuardDelay = 0.15;
const int rootGuardPunchFrame = bossPunchReleaseFrame - 1;

const double rootGuardEdgeMargin = 6;

const double rootFireballHitRadius = 15;

const double rootExplosionHitRadiusX = 100;
const double rootExplosionHitRadiusY = 115;
const double rootExplosionHitWindow = 0.35;

const double rootStrikePlayerBodyWidth = 24;
const double rootStrikePlayerBodyHeight = 52;
