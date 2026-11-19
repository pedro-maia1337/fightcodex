import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

import '../grafos_assets.dart';
import '../graph/archipelago_graph.dart';

const String grafosLayoutConfigAssetPath = grafosLevelConfigPath;

class CanvasLayout {
  final double width;
  final double height;

  const CanvasLayout({required this.width, required this.height});

  factory CanvasLayout.fromJson(Map<String, dynamic> json) {
    return CanvasLayout(
      width: (json['width'] as num).toDouble(),
      height: (json['height'] as num).toDouble(),
    );
  }
}

/// Linha do chão de uma ilha, em px nativos e relativa à imagem dela.
class IslandGroundLayout {
  final double y;
  final double left;
  final double right;

  const IslandGroundLayout({
    required this.y,
    required this.left,
    required this.right,
  });

  double get centerX => (left + right) / 2;

  factory IslandGroundLayout.fromJson(Map<String, dynamic> json) {
    return IslandGroundLayout(
      y: (json['y'] as num).toDouble(),
      left: (json['left'] as num).toDouble(),
      right: (json['right'] as num).toDouble(),
    );
  }
}

/// A arte de uma ilha e o seu chão.
class IslandSpriteLayout {
  final String id;
  final String assetPath;
  final IslandGroundLayout ground;

  /// Linha (px nativos, a partir do topo da imagem) onde o vértice é
  /// desenhado. Sem ela, [grafosDefaultVertexBadgeDrop] abaixo do chão.
  final double? badgeY;

  const IslandSpriteLayout({
    required this.id,
    required this.assetPath,
    required this.ground,
    this.badgeY,
  });

  /// Distância (px nativos) entre o chão e o vértice.
  double get badgeDrop =>
      badgeY == null ? grafosDefaultVertexBadgeDrop : badgeY! - ground.y;

  factory IslandSpriteLayout.fromJson(Map<String, dynamic> json) {
    return IslandSpriteLayout(
      id: json['id'] as String,
      assetPath: json['assetPath'] as String,
      ground: IslandGroundLayout.fromJson(
        json['ground'] as Map<String, dynamic>,
      ),
      badgeY: (json['badgeY'] as num?)?.toDouble(),
    );
  }
}

/// Distância padrão (px nativos) entre o chão e o centro do corpo de pedra,
/// para artes sem `badgeY` (a ilha principal).
const double grafosDefaultVertexBadgeDrop = 58;

class IslandSpritesLayout {
  final double scale;
  final Map<String, IslandSpriteLayout> islands;

  const IslandSpritesLayout({required this.scale, required this.islands});

  factory IslandSpritesLayout.fromJson(Map<String, dynamic> json) {
    final islands = (json['islands'] as List).map(
      (e) => IslandSpriteLayout.fromJson(e as Map<String, dynamic>),
    );
    return IslandSpritesLayout(
      scale: (json['scale'] as num).toDouble(),
      islands: {for (final island in islands) island.id: island},
    );
  }
}

/// A ilha principal, fixa: [x] é o centro do chão e [groundY] a altura em
/// que o player pisa.
class CenterIslandLayout {
  final String sprite;
  final double x;
  final double groundY;

  const CenterIslandLayout({
    required this.sprite,
    required this.x,
    required this.groundY,
  });

  factory CenterIslandLayout.fromJson(Map<String, dynamic> json) {
    return CenterIslandLayout(
      sprite: json['sprite'] as String,
      x: (json['x'] as num).toDouble(),
      groundY: (json['groundY'] as num).toDouble(),
    );
  }
}

/// Um anel de ilhas em órbita elíptica em volta de `orbitCenter`.
/// [angularSpeed] em rad/s (positivo = sentido horário na tela) e [phase]
/// o ângulo da primeira ilha; as demais ficam igualmente espaçadas.
class OrbitRingLayout {
  final String sprite;
  final int count;
  final double radiusX;
  final double radiusY;
  final double angularSpeed;
  final double phase;

  const OrbitRingLayout({
    required this.sprite,
    required this.count,
    required this.radiusX,
    required this.radiusY,
    required this.angularSpeed,
    required this.phase,
  });

  factory OrbitRingLayout.fromJson(Map<String, dynamic> json) {
    return OrbitRingLayout(
      sprite: json['sprite'] as String,
      count: json['count'] as int,
      radiusX: (json['radiusX'] as num).toDouble(),
      radiusY: (json['radiusY'] as num).toDouble(),
      angularSpeed: (json['angularSpeed'] as num).toDouble(),
      phase: (json['phase'] as num).toDouble(),
    );
  }
}

class PointLayout {
  final double x;
  final double y;

  const PointLayout({required this.x, required this.y});

  factory PointLayout.fromJson(Map<String, dynamic> json) {
    return PointLayout(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
    );
  }
}

class DeathZoneLayout {
  final double y;

  const DeathZoneLayout({required this.y});

  factory DeathZoneLayout.fromJson(Map<String, dynamic> json) {
    return DeathZoneLayout(y: (json['y'] as num).toDouble());
  }
}

/// Uma ilha do arquipélago já resolvida: índice do vértice, arte e órbita
/// (null na ilha principal).
class IslandSpec {
  final int index;
  final String label;
  final IslandSpriteLayout sprite;
  final OrbitRingLayout? ring;
  final int slot;

  const IslandSpec({
    required this.index,
    required this.label,
    required this.sprite,
    required this.ring,
    required this.slot,
  });

  bool get isCenter => ring == null;
}

class GrafosLayoutConfig {
  final CanvasLayout canvas;
  final IslandSpritesLayout sprites;
  final CenterIslandLayout center;
  final PointLayout orbitCenter;
  final List<OrbitRingLayout> rings;
  final ReachRule reach;
  final DeathZoneLayout deathZone;

  /// Vértice 0 é a ilha principal; depois vêm os anéis, de dentro para
  /// fora.
  late final List<IslandSpec> islands = _resolveIslands();

  GrafosLayoutConfig({
    required this.canvas,
    required this.sprites,
    required this.center,
    required this.orbitCenter,
    required this.rings,
    required this.reach,
    required this.deathZone,
  });

  List<IslandSpec> _resolveIslands() {
    final result = <IslandSpec>[
      IslandSpec(
        index: 0,
        label: vertexLabel(0),
        sprite: sprites.islands[center.sprite]!,
        ring: null,
        slot: 0,
      ),
    ];
    for (final ring in rings) {
      for (var slot = 0; slot < ring.count; slot++) {
        final index = result.length;
        result.add(
          IslandSpec(
            index: index,
            label: vertexLabel(index),
            sprite: sprites.islands[ring.sprite]!,
            ring: ring,
            slot: slot,
          ),
        );
      }
    }
    return result;
  }

  /// Nome do vértice na tela: A, B, C...
  static String vertexLabel(int index) => String.fromCharCode(65 + index);

  /// Metade da largura do chão de [island] em px de mundo.
  double halfWidthOf(IslandSpec island) {
    final ground = island.sprite.ground;
    return (ground.right - ground.left) * sprites.scale / 2;
  }

  /// Centro do chão de [island] quando o relógio das órbitas marca
  /// [orbitTime] segundos.
  (double, double) groundCenterAt(IslandSpec island, double orbitTime) {
    final ring = island.ring;
    if (ring == null) return (center.x, center.groundY);
    final angle =
        ring.phase +
        island.slot * 2 * math.pi / ring.count +
        ring.angularSpeed * orbitTime;
    return (
      orbitCenter.x + ring.radiusX * math.cos(angle),
      orbitCenter.y + ring.radiusY * math.sin(angle),
    );
  }

  /// Geometria de todas as ilhas em [orbitTime], na ordem dos vértices.
  List<VertexGeometry> geometryAt(double orbitTime) => [
    for (final island in islands)
      () {
        final (x, y) = groundCenterAt(island, orbitTime);
        return VertexGeometry(x: x, groundY: y, halfWidth: halfWidthOf(island));
      }(),
  ];

  ArchipelagoGraph graphAt(double orbitTime) =>
      ArchipelagoGraph.fromGeometry(geometryAt(orbitTime), reach);

  factory GrafosLayoutConfig.fromJson(Map<String, dynamic> json) {
    final reach = json['reach'] as Map<String, dynamic>;
    return GrafosLayoutConfig(
      canvas: CanvasLayout.fromJson(json['canvas'] as Map<String, dynamic>),
      sprites: IslandSpritesLayout.fromJson(
        json['islandSprites'] as Map<String, dynamic>,
      ),
      center: CenterIslandLayout.fromJson(
        json['center'] as Map<String, dynamic>,
      ),
      orbitCenter: PointLayout.fromJson(
        json['orbitCenter'] as Map<String, dynamic>,
      ),
      rings: (json['rings'] as List)
          .map((e) => OrbitRingLayout.fromJson(e as Map<String, dynamic>))
          .toList(),
      reach: ReachRule(
        maxGap: (reach['maxGap'] as num).toDouble(),
        maxRise: (reach['maxRise'] as num).toDouble(),
      ),
      deathZone: DeathZoneLayout.fromJson(
        json['deathZone'] as Map<String, dynamic>,
      ),
    );
  }

  static Future<GrafosLayoutConfig> load() async {
    final raw = await rootBundle.loadString(grafosLayoutConfigAssetPath);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return GrafosLayoutConfig.fromJson(json);
  }
}
