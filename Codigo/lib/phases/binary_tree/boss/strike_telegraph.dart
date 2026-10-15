// Aviso do golpe: linha do caminho, setas, marcador e legenda.

import '../fx/cinematic_overlay.dart';
import '../fx/strike_route_data.dart';
import 'root_strike_config.dart';
import 'strike_priorities.dart';
import 'strike_scheduler.dart';
import 'strike_sprites.dart';

class StrikeTelegraph {
  StrikeTelegraph({
    required this.sprites,
    required this.scheduler,
    required this.overlay,
  });

  final StrikeSprites sprites;
  final StrikeScheduler scheduler;
  final CinematicOverlay overlay;

  static const double _above = -1e5;
  static const double _below = 1e5;

  double spentY = _above;

  StrikeRouteData? _route;
  double _since = 0;
  int _revealed = 0;

  void update(double dt) => _since += dt;

  void begin(StrikeRouteData route, int leaf) {
    _route = route;
    _since = 0;
    _revealed = 0;
    spentY = _above;

    sprites.play(
      'line_${leaf}_spent',
      band: () => (_above, spentY),
      priority: rootStrikePriorityLine,
      telegraph: true,
    );
    sprites.play(
      'line_${leaf}_live',
      band: () => (spentY, _revealY),
      priority: rootStrikePriorityLine,
      telegraph: true,
    );
    final tip = sprites.play(
      'line_tip',
      path: route.reveal,
      priority: rootStrikePriorityLine,
    );
    scheduler
      ..after(rootTelegraphRevealDuration, tip.removeFromParent)
      ..after(
        rootTelegraphRevealDuration,
        () => sprites.play(
          'impact_marker',
          at: route.impact,
          priority: rootStrikePriorityMarker,
          telegraph: true,
        ),
      );
    for (final node in route.nodes) {
      scheduler.after(node.reveal, () => _revealNode(node));
    }
  }

  void consumeAll() => spentY = _below;

  double get _revealY {
    final reveal = _route!.reveal;
    final i = _since ~/ sprites.clips['line_tip'].step;
    return i < reveal.length ? reveal[i][1] : _below;
  }

  void _revealNode(StrikeNodeData node) {
    final kind = switch (node.turn) {
      < 0 => 'node_left',
      > 0 => 'node_right',
      _ => 'node_leaf',
    };
    sprites.play(
      kind,
      at: node.top,
      priority: rootStrikePriorityNode,
      telegraph: true,
    );

    _revealed++;
    final nodes = _route!.nodes;
    final steps = [
      'raiz',
      for (var i = 1; i < _revealed; i++) nodes[i - 1].turn < 0 ? 'esq' : 'dir',
    ];
    overlay.caption = rootStrikeCaptionPrefix + steps.join(' → ');
  }
}
