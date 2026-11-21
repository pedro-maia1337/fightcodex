library;

import 'dart:ui';

const int grafosPrioritySky = -100;
const int grafosPriorityFarIslands = -90;
const int grafosPriorityCloudsFar = -85;
const int grafosPriorityCloudsNear = -80;

/// Escurece o céu a cada ato (por cima das nuvens, atrás das ilhas).
const int grafosPriorityMood = -79;

/// Correntes de vento do Ato II, entre o céu e as arestas.
const int grafosPriorityWind = -30;
const int grafosPriorityEdges = -20;
const int grafosPriorityIslands = -10;
const int grafosPriorityVertices = -5;
const int grafosPriorityBossShadow = -4;
const int grafosPriorityBoss = -2;
const int grafosPriorityHazards = 5;
const int grafosPriorityBeacon = 3;
const int grafosPriorityProjectiles = 10;
const int grafosPriorityDim = 20;
const int grafosPriorityHud = 100;
const int grafosPriorityVignette = 90;
const int grafosPriorityCinematic = 110;
const int grafosPriorityDebug = 120;

/// Vinheta da tela: cantos azul-escuros, como o céu no alto.
const double grafosVignetteBaseDarken = 0;
const double grafosVignetteOpacity = 0.85;

/// Céu por ato: quanto escurece (0..1 do máximo do `ArenaDim`).
const List<double> grafosMoodByAct = [0, 0.35, 0.9];

/// Sombra do Cartógrafo no chão da ilha sobre a qual ele flutua.
const double grafosBossShadowWidth = 80;
const double grafosBossShadowOpacity = 0.45;

/// Tamanho do mundo visível pela câmera (px de mundo).
const double grafosVisibleWidth = 960;
const double grafosVisibleHeight = 540;

/// Zoom da câmera enquanto o Cartógrafo mapeia (o arquipélago quase
/// inteiro, só por um instante: o começo de um golpe, a busca de uma rota,
/// a marca de onde a caçada começa) e durante a ação (a caçada, a corrida
/// da rota, os golpes). A ação fica perto: o player e o boss precisam ter
/// peso na tela; o que fica fora dela tem a seta na borda.
const double grafosSearchZoom = 0.6;
const double grafosChaseZoom = 0.85;

const double grafosVerticalLookahead = 60;

const double grafosPlayerDisplayScale = 0.5;

const double grafosParallaxSky = 0.05;
const double grafosParallaxFarIslands = 0.12;
const double grafosParallaxCloudsFar = 0.15;
const double grafosParallaxCloudsNear = 0.3;

const double grafosParallaxMarginSafety = 1.1;

/// Ilhas distantes: cópias pequenas e esmaecidas de `islands/ilha.png`
/// no fundo, para dar profundidade ao céu. (x, y relativos ao centro do
/// mundo, escala.)
const List<(double, double, double)> grafosFarIslands = [
  (-520, -260, 0.32),
  (430, -330, 0.26),
  (-150, -380, 0.2),
  (620, 40, 0.3),
  (-700, 90, 0.24),
];
const double grafosFarIslandsOpacity = 0.4;

/// Espessura do colisor no topo de cada ilha.
const double grafosIslandColliderThickness = 12;

/// Medalhão do vértice e o tamanho das letras do grafo (px de mundo; com
/// o zoom da ação, ~1,1 px de tela por px de mundo).
const double grafosVertexRadius = 15;
const double grafosVertexFont = 13;
const double grafosTagFont = 11;
const double grafosWeightFont = 11;
const double grafosStormWeightFont = 13;

// Cores do grafo.
const Color grafosEdgeIdle = Color(0xFFBFE6FF);
const Color grafosEdgeBfs = Color(0xFF5FE3FF);
const Color grafosEdgeDfs = Color(0xFFFF9F45);
const Color grafosEdgeDijkstra = Color(0xFFC08CFF);
const Color grafosWind = Color(0xFFE8FBFF);
const Color grafosStorm = Color(0xFF2A2440);
const Color grafosLightning = Color(0xFFFFF3A8);
const Color grafosInk = Color(0xFF1A0F2E);
const Color grafosInkGlow = Color(0xFFB08CFF);
const Color grafosEdgePath = Color(0xFFFFE066);
const Color grafosEdgeTrail = Color(0xFF7CFF8A);
const Color grafosVertexFill = Color(0xFF14213A);
const Color grafosVertexText = Color(0xFFF2F6FF);
const Color grafosVertexTarget = Color(0xFFFF5A6E);
const Color grafosVertexPlayer = Color(0xFF7CFF8A);
const Color grafosVertexFrontier = Color(0xFFFFE066);

// Paleta do HUD.
const Color grafosHudText = Color(0xFFEAF4FF);
const Color grafosHudLife = Color(0xFF7CFF8A);
const Color grafosHudDim = Color(0xFF3B4A66);
const Color grafosHudBoss = Color(0xFF5FE3FF);
const Color grafosHudDanger = Color(0xFFFF5A6E);

// Cinemáticas (faixas, flash e cartão de ato) na paleta do céu.
const Color grafosCinematicAccent = Color(0xFF5FE3FF);
const Color grafosCinematicAccentHot = Color(0xFFDDF8FF);
const Color grafosCinematicCaption = Color(0xFFF2F6FF);
