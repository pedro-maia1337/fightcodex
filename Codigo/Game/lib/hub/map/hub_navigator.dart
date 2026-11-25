// Rota do jogador até o destino marcado no mapa.
//
// O Dijkstra roda a partir do DESTINO, uma vez por destino. Como o grafo é
// não direcionado, a árvore de caminhos mínimos que sai dele já diz, para
// qualquer vértice, o próximo passo rumo ao destino: enquanto o jogador anda,
// a rota nova sai seguindo os "anteriores", sem rodar a busca de novo.

import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../shared/graph/dijkstra.dart';
import '../npc_component.dart';
import 'hub_places.dart';
import 'nav_graph.dart';

const double kArriveMeters = 1.25;
const double kArriveMetersNpc = 2.3;

const double kRetargetInterval = 0.6;

const double kArrivalNoticeSeconds = 3;

enum DestinationKind { professor, place, point, quest }

class NavDestination {
  NavDestination.place(HubPlace this.place, Offset position)
      : kind = DestinationKind.place,
        label = place.name,
        npc = null,
        face = null,
        _position = position;

  NavDestination.professor(NpcComponent this.npc, NpcFace this.face)
      : kind = DestinationKind.professor,
        label = face.title,
        place = null,
        _position = Offset.zero;

  NavDestination.point(Offset position)
      : kind = DestinationKind.point,
        label = 'PONTO MARCADO',
        place = null,
        npc = null,
        face = null,
        _position = position;

  NavDestination.quest(this.label, {this.npc, Offset? position})
      : kind = DestinationKind.quest,
        place = null,
        face = null,
        _position = position ?? Offset.zero;

  final DestinationKind kind;
  final String label;
  final HubPlace? place;
  final NpcComponent? npc;
  final NpcFace? face;
  final Offset _position;

  Offset get position {
    final n = npc;
    if (n == null) return _position;
    final p = n.mapOutdoorPosition;
    return Offset(p.x, p.y - kNpcFootH / 2);
  }

  bool get available =>
      npc == null ||
      kind == DestinationKind.professor ||
      npc!.isActiveInScene;
}

class HubNavigator extends ChangeNotifier {
  HubNavigator(this.nav, {required this.unitsPerMeter, this.onArrive});

  final HubNavGraph nav;

  final double unitsPerMeter;

  final void Function(NavDestination destination)? onArrive;

  NavDestination? _destination;
  ShortestPaths? _tree;
  int? _goalVertex;
  int? _playerVertex;
  int? _component;
  List<Offset> _route = [];
  double _length = 0;
  double _retargetTimer = 0;

  String? _arrived;
  double _arrivedTimer = 0;

  NavDestination? get destination => _destination;
  bool get active => _destination != null;

  List<Offset> get route => _route;

  double get remainingMeters => _length / unitsPerMeter;

  int lastVisited = 0;

  String? get arrived => _arrived;

  Offset? get goal {
    final d = _destination;
    if (d == null) return null;
    if (d.npc != null) return d.position;
    final g = _goalVertex;
    return g == null ? d.position : nav.positionOf(g);
  }

  void navigateTo(NavDestination destination, Offset playerFeet) {
    final start = nav.nearestVertex(playerFeet);
    if (start == null) return;
    _component = nav.component[start];
    _destination = destination;
    _playerVertex = start;
    _goalVertex = null;
    _tree = null;
    _arrived = null;
    _retargetTimer = kRetargetInterval;
    if (!_search(destination.position)) {
      clear();
      return;
    }
    _rebuild(playerFeet);
    notifyListeners();
  }

  void clear() {
    if (_destination == null && _route.isEmpty) return;
    _destination = null;
    _tree = null;
    _goalVertex = null;
    _route = [];
    _length = 0;
    notifyListeners();
  }

  void update(double dt, Offset playerFeet) {
    if (_arrived != null) {
      _arrivedTimer -= dt;
      if (_arrivedTimer <= 0) {
        _arrived = null;
        notifyListeners();
      }
    }

    final d = _destination;
    if (d == null) return;
    if (!d.available) {
      clear();
      return;
    }

    var changed = false;
    if (d.npc != null) {
      _retargetTimer -= dt;
      if (_retargetTimer <= 0) {
        _retargetTimer = kRetargetInterval;
        final before = _goalVertex;
        _search(d.position);
        changed = before != _goalVertex;
      }
    }

    final here = nav.nearestVertex(playerFeet, inComponent: _component, maxRing: 6) ?? _playerVertex;
    if (here != _playerVertex) {
      _playerVertex = here;
      changed = true;
    }

    final goal = this.goal!;
    final radius = (d.npc != null ? kArriveMetersNpc : kArriveMeters) * unitsPerMeter;
    if ((playerFeet - goal).distance <= radius) {
      _arrive(d);
      return;
    }

    if (changed) {
      _rebuild(playerFeet);
      notifyListeners();
    } else if (_route.isNotEmpty) {
      final old = _route.first;
      _route[0] = playerFeet;
      if (_route.length > 1) {
        _length += (_route[1] - playerFeet).distance - (_route[1] - old).distance;
      }
    }
  }

  bool _search(Offset target) {
    final goal = nav.nearestVertex(target, inComponent: _component, maxRing: 400);
    if (goal == null) return false;
    if (goal == _goalVertex && _tree != null) return true;
    _goalVertex = goal;
    final tree = dijkstra(nav.graph, goal);
    _tree = tree;
    lastVisited = tree.visited;
    return true;
  }

  void _rebuild(Offset playerFeet) {
    final tree = _tree;
    final here = _playerVertex;
    if (tree == null || here == null) {
      _route = [];
      _length = 0;
      return;
    }
    final points = [
      playerFeet,
      for (final v in tree.pathFrom(here)) nav.positionOf(v),
      if (_destination?.npc != null) _destination!.position,
    ];
    _route = nav.smooth(points);
    _length = polylineLength(_route);
  }

  void _arrive(NavDestination d) {
    _arrived = d.label;
    _arrivedTimer = kArrivalNoticeSeconds;
    _destination = null;
    _tree = null;
    _goalVertex = null;
    _route = [];
    _length = 0;
    onArrive?.call(d);
    notifyListeners();
  }
}
