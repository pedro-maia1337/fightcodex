// Move as ilhas em órbita, refaz o grafo e carrega o player junto.

import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../shared/player/player.dart';
import '../config/grafos_layout_config.dart';
import '../graph/archipelago_graph.dart';
import 'graph_island.dart';

/// O arquipélago dinâmico. Um relógio próprio ([orbitTime]) avança com
/// [speed] e posiciona cada ilha na sua elipse; a cada quadro o grafo é
/// recalculado a partir das posições. Quem pisa numa ilha em movimento é
/// levado junto com ela.
///
/// O Cartógrafo "fixa o mapa" levando [targetSpeed] a 0: as ilhas param e o
/// grafo fica constante enquanto ele busca e o player persegue.
class Archipelago extends Component {
  Archipelago({required this.layout, required this.islands});

  final GrafosLayoutConfig layout;
  final List<GraphIsland> islands;

  /// Ligado depois que o player é criado.
  Player? player;

  /// Ilha em que o player está de pé (a última em que pousou).
  int? standingIsland;

  double orbitTime = 0;
  double speed = 1;
  double targetSpeed = 1;

  /// Quanto [speed] anda por segundo rumo a [targetSpeed].
  double speedEase = 1.5;

  late List<VertexGeometry> geometry = layout.geometryAt(orbitTime);
  late ArchipelagoGraph graph = ArchipelagoGraph.fromGeometry(
    geometry,
    layout.reach,
    wind: _wind,
    blocked: blocked,
  );

  /// Arestas cortadas pelo Cartógrafo (Corte de Aresta): somem do grafo
  /// até a rodada acabar.
  final Set<Edge> blocked = {};

  /// Vento do Ato II: com ele, o grafo é direcionado.
  WindRule? _wind;
  WindRule? get wind => _wind;
  set wind(WindRule? value) {
    _wind = value;
    rebuildGraph();
  }

  bool get isFrozen => speed == 0 && targetSpeed == 0;

  /// Recalcula o grafo a partir das posições atuais (ao trocar o vento com
  /// o mapa parado).
  void rebuildGraph() {
    graph = ArchipelagoGraph.fromGeometry(
      geometry,
      layout.reach,
      wind: _wind,
      blocked: blocked,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (speed != targetSpeed) {
      final step = speedEase * dt;
      speed = (targetSpeed - speed).abs() <= step
          ? targetSpeed
          : speed + step * (targetSpeed - speed).sign;
    }
    if (speed == 0) return;

    orbitTime += speed * dt;
    geometry = layout.geometryAt(orbitTime);
    rebuildGraph();

    final rider = player;
    final riding = rider != null && rider.isOnGround ? standingIsland : null;
    final ground = riding == null ? null : islands[riding];
    if (ground != null && !ground.isSolid) {
      // Ilha que cedeu: não carrega mais ninguém.
      return _moveIslands(null, null);
    }
    _moveIslands(rider, riding);
  }

  void _moveIslands(Player? rider, int? riding) {
    for (final island in islands) {
      final g = geometry[island.index];
      final dx = g.x - island.position.x;
      final dy = g.groundY - island.position.y;
      if (dx == 0 && dy == 0) continue;
      island.position.setValues(g.x, g.groundY);
      if (island.index == riding) {
        rider!.position.add(Vector2(dx, dy));
      }
    }
  }

  /// Ilha mais próxima de [point] (pelo centro do chão).
  int nearestIsland(Vector2 point) {
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < geometry.length; i++) {
      final g = geometry[i];
      final d = math.pow(g.x - point.x, 2) + math.pow(g.groundY - point.y, 2);
      if (d < bestDistance) {
        bestDistance = d.toDouble();
        best = i;
      }
    }
    return best;
  }
}
