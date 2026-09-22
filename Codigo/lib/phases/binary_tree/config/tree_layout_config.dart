import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../binary_tree_assets.dart';

const String treeLayoutConfigAssetPath = binaryTreeLevelConfigPath;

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

class RectLayout {
  final double x;
  final double y;
  final double width;
  final double height;

  const RectLayout({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory RectLayout.fromJson(Map<String, dynamic> json) {
    return RectLayout(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      width: (json['width'] as num).toDouble(),
      height: (json['height'] as num).toDouble(),
    );
  }
}

class FloorLayout {
  final String assetPath;
  final double positionX;
  final double positionY;
  final double width;
  final double height;
  final RectLayout hitbox;

  const FloorLayout({
    required this.assetPath,
    required this.positionX,
    required this.positionY,
    required this.width,
    required this.height,
    required this.hitbox,
  });

  factory FloorLayout.fromJson(Map<String, dynamic> json) {
    final position = json['position'] as Map<String, dynamic>;
    final size = json['size'] as Map<String, dynamic>;
    return FloorLayout(
      assetPath: json['assetPath'] as String,
      positionX: (position['x'] as num).toDouble(),
      positionY: (position['y'] as num).toDouble(),
      width: (size['width'] as num).toDouble(),
      height: (size['height'] as num).toDouble(),
      hitbox: RectLayout.fromJson(json['hitbox'] as Map<String, dynamic>),
    );
  }
}

class TreeNodeLayout {
  final int index;
  final int level;
  final double x;
  final double y;
  final double halfWidth;

  const TreeNodeLayout({
    required this.index,
    required this.level,
    required this.x,
    required this.y,
    required this.halfWidth,
  });

  factory TreeNodeLayout.fromJson(Map<String, dynamic> json) {
    return TreeNodeLayout(
      index: json['index'] as int,
      level: json['level'] as int,
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      halfWidth: (json['halfWidth'] as num).toDouble(),
    );
  }
}

class TreeLayout {
  final String assetPath;
  final double positionX;
  final double positionY;

  final double scale;

  final List<TreeNodeLayout> nodes;

  const TreeLayout({
    required this.assetPath,
    required this.positionX,
    required this.positionY,
    required this.scale,
    required this.nodes,
  });

  factory TreeLayout.fromJson(Map<String, dynamic> json) {
    final position = json['position'] as Map<String, dynamic>;
    return TreeLayout(
      assetPath: json['assetPath'] as String,
      positionX: (position['x'] as num).toDouble(),
      positionY: (position['y'] as num).toDouble(),
      scale: (json['scale'] as num).toDouble(),
      nodes: (json['nodes'] as List)
          .map((e) => TreeNodeLayout.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SpawnLayout {
  final double x;
  final double y;

  const SpawnLayout({required this.x, required this.y});

  factory SpawnLayout.fromJson(Map<String, dynamic> json) {
    return SpawnLayout(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
    );
  }
}

class BossLayout {
  final double x;
  final double y;

  const BossLayout({required this.x, required this.y});

  factory BossLayout.fromJson(Map<String, dynamic> json) {
    return BossLayout(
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

class TreeLayoutConfig {
  final CanvasLayout canvas;
  final FloorLayout floor;
  final TreeLayout tree;
  final SpawnLayout spawn;
  final BossLayout boss;
  final DeathZoneLayout deathZone;

  const TreeLayoutConfig({
    required this.canvas,
    required this.floor,
    required this.tree,
    required this.spawn,
    required this.boss,
    required this.deathZone,
  });

  factory TreeLayoutConfig.fromJson(Map<String, dynamic> json) {
    return TreeLayoutConfig(
      canvas: CanvasLayout.fromJson(json['canvas'] as Map<String, dynamic>),
      floor: FloorLayout.fromJson(json['floor'] as Map<String, dynamic>),
      tree: TreeLayout.fromJson(json['tree'] as Map<String, dynamic>),
      spawn: SpawnLayout.fromJson(json['spawn'] as Map<String, dynamic>),
      boss: BossLayout.fromJson(json['boss'] as Map<String, dynamic>),
      deathZone: DeathZoneLayout.fromJson(
        json['deathZone'] as Map<String, dynamic>,
      ),
    );
  }

  static Future<TreeLayoutConfig> load() async {
    final raw = await rootBundle.loadString(treeLayoutConfigAssetPath);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return TreeLayoutConfig.fromJson(json);
  }
}
