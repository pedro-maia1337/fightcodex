// Atos, tempos, tamanhos e dano dos perigos da Fúria da Árvore.

library;

import 'dart:ui' show Color;

import '../../../shared/hud/code_panels.dart';

class FuryAct {
  const FuryAct({
    required this.numeral,
    required this.name,
    required this.tagline,
    required this.strikeCooldown,
    required this.burnEvery,
    required this.burnCount,
    this.wispEvery,
    this.wispMax = 0,
    this.eruptionEvery,
  });

  final String numeral;
  final String name;
  final String tagline;
  final double strikeCooldown;
  final double burnEvery;
  final int burnCount;
  final double? wispEvery;
  final int wispMax;
  final double? eruptionEvery;
}

const List<FuryAct> furyActs = [
  FuryAct(
    numeral: 'ATO I',
    name: 'DESPERTAR',
    tagline: 'os nós da árvore começam a arder',
    strikeCooldown: 5.0,
    burnEvery: 6.5,
    burnCount: 1,
  ),
  FuryAct(
    numeral: 'ATO II',
    name: 'FURIA',
    tagline: 'ponteiros selvagens à solta',
    strikeCooldown: 4.3,
    burnEvery: 5.5,
    burnCount: 2,
    wispEvery: 4.5,
    wispMax: 2,
  ),
  FuryAct(
    numeral: 'ATO III',
    name: 'COLAPSO',
    tagline: 'as raízes irrompem do chão',
    strikeCooldown: 3.6,
    burnEvery: 5.0,
    burnCount: 2,
    wispEvery: 4.0,
    wispMax: 3,
    eruptionEvery: 9.0,
  ),
];

const int furyHazardDamage = 1;

const double furyActCinematicDuration = 2.8;
const double furyDefeatDuration = 2.2;
const double furyCinematicZoom = 0.55;

const double furyBurnWarning = 1.3;
const double furyBurnDuration = 3.0;
const double furyBurnCooling = 0.5;
const double furyBurnHeight = 70;
const double furyFirePlumeWidth = 200;
const double furyFirePlumeHeight = 140;

const double furyWispSpeed = 250;
const double furyWispDiveSpeed = 640;
const double furyWispAimDuration = 0.6;
const double furyWispDazedDuration = 0.9;
const double furyWispHoverMin = 1.0;
const double furyWispHoverMax = 1.8;
const double furyWispContactRadius = 13;
const double furyWispHitRadius = 22;
const double furyWispWidth = 74;
const double furyWispHeight = 34;

const double furyEruptionTelegraph = 1.0;
const double furyEruptionStep = 0.16;
const double furyEruptionSpacing = 150;
const double furyEruptionHalfWidth = 48;
const double furyEruptionHeight = 95;
const double furyEruptionActive = 0.35;

const int furyPriorityAmbient = -6;
const int furyPriorityWarning = -2;
const int furyPriorityFire = 3;
const int furyPriorityEruption = 4;
const int furyPriorityWisp = 6;
const int furyPriorityHud = 5;

const Color furyEmberOrange = Color(0xFFFF8A3D);
const Color furyEmberViolet = Color(0xFFC05BFF);
const Color furyFireLight = Color(0xFFB04DFF);
const Color furyDanger = Color(0xFFFF3D7F);
const Color furyHudText = Color(0xFFF3E7FF);
const Color furyHudDim = Color(0xFF3A2A48);
const Color furyHudLife = Color(0xFFE6B8FF);

/// Os painéis Terminal e Memória nas cores da Fúria (violeta e brasa).
const CodePanelStyle binaryTreeCodeStyle = CodePanelStyle(
  accent: furyEmberViolet,
  danger: furyDanger,
  flash: furyEmberOrange,
  flashHot: Color(0xFFFFD9A8),
  keyword: furyEmberOrange,
  number: Color(0xFFE6B8FF),
  text: furyHudText,
  dim: Color(0xFF9A86B0),
  keywords: {'if', 'else', 'while', 'for'},
  literals: {'raiz', 'null'},
);
