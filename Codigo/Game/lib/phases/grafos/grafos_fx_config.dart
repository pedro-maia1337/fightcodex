library;

import 'dart:ui';

const int grafosPrioritySky = -100;
const int grafosPriorityFarIslands = -90;
const int grafosPriorityCloudsFar = -85;
const int grafosPriorityCloudsNear = -80;
const int grafosPriorityEdges = -20;
const int grafosPriorityIslands = -10;
const int grafosPriorityVertices = -5;
const int grafosPriorityBoss = -2;
const int grafosPriorityProjectiles = 10;
const int grafosPriorityHud = 100;

/// Tamanho do mundo visível pela câmera (px de mundo).
const double grafosVisibleWidth = 960;
const double grafosVisibleHeight = 540;

/// Zoom da câmera enquanto o Cartógrafo mapeia (mostra o arquipélago
/// inteiro) e durante a perseguição (um pouco mais aberto que o normal).
const double grafosSearchZoom = 0.55;
const double grafosChaseZoom = 0.7;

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

/// Distância (px nativos da arte) entre o chão e o centro do corpo de
/// pedra, onde o vértice é desenhado.
const double grafosVertexBadgeDrop = 58;

const double grafosVertexRadius = 12;

// Cores do grafo.
const Color grafosEdgeIdle = Color(0xFFBFE6FF);
const Color grafosEdgeBfs = Color(0xFF5FE3FF);
const Color grafosEdgeDfs = Color(0xFFFF9F45);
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
