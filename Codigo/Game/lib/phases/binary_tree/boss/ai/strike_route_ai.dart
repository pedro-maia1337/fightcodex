// Escolhe a rota do Golpe da Raiz usando a árvore CART.

import 'dart:developer' as developer;

import '../../../../shared/player/player.dart';
import '../../config/tree_layout_config.dart';
import '../../fx/strike_route_data.dart';
import 'cart_tree.dart';

class StrikePlayerState {
  const StrikePlayerState({
    required this.x,
    required this.y,
    required this.velocityX,
    required this.velocityY,
    required this.input,
    required this.facing,
    required this.onGround,
    required this.jumpsRemaining,
    required this.dashing,
  });

  factory StrikePlayerState.of(Player player, {required double velocityX}) {
    return StrikePlayerState(
      x: player.position.x,
      y: player.position.y,
      velocityX: velocityX,
      velocityY: player.verticalVelocity,
      input: player.horizontalInput,
      facing: player.facing == PlayerFacing.west ? -1 : 1,
      onGround: player.isOnGround,
      jumpsRemaining: player.jumpsRemaining,
      dashing: player.dash.isDashing,
    );
  }

  final double x;
  final double y;
  final double velocityX;
  final double velocityY;
  final int input;
  final int facing;
  final bool onGround;
  final int jumpsRemaining;
  final bool dashing;

  String get stateType {
    if (dashing) return 'dash';
    if (!onGround) return 'no_ar';
    return input == 0 ? 'parado' : 'andando';
  }
}

class StrikeRouteAi {
  StrikeRouteAi({required this.model, required this.layout})
    : _nodes = {for (final n in layout.tree.nodes) n.index: n};

  final CartTree model;
  final TreeLayoutConfig layout;
  final Map<int, TreeNodeLayout> _nodes;

  int chooseLeaf(Map<int, StrikeRouteData> routes, StrikePlayerState player) {
    int? best;
    var bestScore = double.negativeInfinity;
    var bestDistance = double.infinity;
    final log = <String>[];
    for (final MapEntry(key: leaf, value: route) in routes.entries) {
      final score = model.predict(features(player, route));
      final distance = (player.x - route.impact.x).abs();
      log.add('${sequenceOf(route)}=${score.toStringAsFixed(3)}');
      if (score > bestScore ||
          (score == bestScore && distance < bestDistance)) {
        best = leaf;
        bestScore = score;
        bestDistance = distance;
      }
    }
    developer.log(
      '${player.stateType} x=${player.x.toStringAsFixed(0)} '
      '${log.join(' ')} -> folha $best',
      name: 'StrikeRouteAi',
    );
    return best!;
  }

  Map<String, double> features(StrikePlayerState p, StrikeRouteData route) {
    final mid = _nodes[route.nodes[1].index]!;
    final surface = surfaceOf(p);
    return {
      'pos_x': p.x,
      'pos_y': p.y,
      'vel_x': p.velocityX,
      'vel_y': p.velocityY,
      'entrada_horizontal': p.input.toDouble(),
      'direcao_olhar': p.facing.toDouble(),
      'no_chao': p.onGround ? 1 : 0,
      'pulos_restantes': p.jumpsRemaining.toDouble(),
      'em_dash': p.dashing ? 1 : 0,
      'impacto_x': route.impact.x,
      'impacto_y': route.impact.y,
      'tempo_voo_s': route.arrival,
      'dx_impacto': p.x - route.impact.x,
      'dist_x_impacto_abs': (p.x - route.impact.x).abs(),
      'dy_impacto': route.impact.y - p.y,
      'dx_no_intermediario': p.x - mid.x,
      'dy_no_intermediario': mid.y - p.y,
      'tipo_estado_${p.stateType}': 1,
      'superficie_$surface': 1,
      'nivel_altura_${_levelOf(surface)}': 1,
      'sequencia_${sequenceOf(route)}': 1,
    };
  }

  String surfaceOf(StrikePlayerState p) {
    if (!p.onGround) return 'ar';
    for (final node in layout.tree.nodes) {
      if ((p.y - node.y).abs() < 0.5 &&
          (p.x - node.x).abs() < node.halfWidth + playerHitboxWidth / 2) {
        return 'no_${node.index}';
      }
    }
    return 'chao';
  }

  String _levelOf(String surface) {
    if (!surface.startsWith('no_')) return surface;
    final node = _nodes[int.parse(surface.substring(3))]!;
    if (node.level == 0) return 'raiz';
    final isLeaf =
        !_nodes.containsKey(node.index * 2 + 1) &&
        !_nodes.containsKey(node.index * 2 + 2);
    return isLeaf ? 'folha' : 'nivel_${node.level}';
  }

  static String sequenceOf(StrikeRouteData route) => [
    for (final n in route.nodes.take(route.nodes.length - 1))
      n.turn < 0 ? 'E' : 'D',
  ].join('-');
}
