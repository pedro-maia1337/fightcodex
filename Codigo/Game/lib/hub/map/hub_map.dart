// Tudo o que o mapa do hub precisa, montado uma vez no carregamento, e o
// estado da tela de mapa aberta.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../shared/audio/ui_sounds.dart';
import '../../shared/graph/dijkstra.dart';
import '../hub_game.dart';
import '../map_data.dart';
import 'hub_navigator.dart';
import 'hub_places.dart';
import 'map_snapshot.dart';
import 'nav_graph.dart';

const double kMapMarginTiles = 3;

class HubMap {
  HubMap._({
    required this.snapshot,
    required this.nav,
    required this.navigator,
    required this.faces,
    required this.destinations,
    required this.bounds,
    required this.isSealed,
  });

  final HubMapSnapshot snapshot;
  final HubNavGraph nav;
  final HubNavigator navigator;

  final Map<String, ui.Image> faces;

  final List<NavDestination> destinations;

  final ui.Rect bounds;

  final bool Function(ui.Offset world) isSealed;

  static Future<HubMap> build(HubGame game, {void Function(NavDestination)? onArrive}) async {
    final data = game.mapData!;
    final tileWorld = data.tileWidth * kMapScale;
    final nav = buildHubNavGraph(data, game.walkableForPlayer);
    final bounds = hubPlayableWorldRect(data).inflate(kMapMarginTiles * tileWorld);
    final snapshot = await HubMapSnapshot.render(data, bounds);

    final faces = <String, ui.Image>{};
    for (final MapEntry(key: name, value: face) in kNpcFaces.entries) {
      try {
        faces[name] = await game.images.load(face.image);
      } catch (e) {
        debugPrint('AVISO: rosto de $name não carregou: $e');
      }
    }

    final destinations = [
      for (final npc in game.npcs)
        if (kNpcFaces[npc.npc.nome] case final face?) NavDestination.professor(npc, face),
      for (final place in kHubPlaces)
        NavDestination.place(place, ui.Offset(place.tileX * tileWorld, place.tileY * tileWorld)),
    ];

    return HubMap._(
      snapshot: snapshot,
      nav: nav,
      navigator: HubNavigator(nav, unitsPerMeter: tileWorld, onArrive: onArrive),
      faces: faces,
      destinations: destinations,
      bounds: bounds,
      isSealed: (p) => game.seals?.sealedAtWorld(p) != null,
    );
  }

  HubMap withFreshNav(HubGame game, {void Function(NavDestination)? onArrive}) {
    final data = game.mapData!;
    final fresh = buildHubNavGraph(data, game.walkableForPlayer);
    return HubMap._(
      snapshot: snapshot,
      nav: fresh,
      navigator: HubNavigator(fresh, unitsPerMeter: unitsPerMeter, onArrive: onArrive),
      faces: faces,
      destinations: destinations,
      bounds: bounds,
      isSealed: isSealed,
    );
  }

  double get unitsPerMeter => navigator.unitsPerMeter;
}

ui.Rect hubPlayableWorldRect(MapData data) {
  final tileWorld = data.tileWidth * kMapScale;
  final tiles = data.playable.isDefined
      ? data.playable.bounds
      : ui.Rect.fromLTRB(
          kMapMinTileX.toDouble(),
          kMapMinTileY.toDouble(),
          kMapMaxTileX + 1.0,
          kMapMaxTileY + 1.0,
        );
  return ui.Rect.fromLTRB(
    tiles.left * tileWorld,
    tiles.top * tileWorld,
    tiles.right * tileWorld,
    tiles.bottom * tileWorld,
  );
}

HubNavGraph buildHubNavGraph(MapData data, bool Function(ui.Rect feet) groundFree) {
  final step = data.tileWidth * kMapScale / 2;
  final clearanceH = math.max(kFootH, step);
  return HubNavGraph.build(
    bounds: hubPlayableWorldRect(data),
    step: step,
    walkable: (p) => groundFree(ui.Rect.fromCenter(center: p, width: kFootW, height: clearanceH)),
  );
}

class HubMapController extends ChangeNotifier {
  HubMapController(this.map, this.playerFeet, {required this.onPick}) {
    final start = map.nav.nearestVertex(playerFeet);
    if (start != null) {
      _component = map.nav.component[start];
      _fromPlayer = dijkstra(map.nav.graph, start);
    }
    final current = map.navigator.destination;
    final index = current == null ? -1 : entries.indexOf(current);
    selected = index < 0 ? 0 : index;
    _updatePreview();
  }

  final HubMap map;

  final ui.Offset playerFeet;

  final void Function(NavDestination destination) onPick;

  ShortestPaths? _fromPlayer;
  int? _component;

  late final List<NavDestination> entries = [
    for (final d in map.destinations)
      if (d.available && !map.isSealed(d.position)) d,
  ];

  late int selected;

  ui.Offset? hover;

  List<ui.Offset> preview = const [];
  double? previewMeters;

  int get visited => _fromPlayer?.visited ?? 0;

  int? _vertexNear(ui.Offset world) =>
      _component == null ? null : map.nav.nearestVertex(world, inComponent: _component, maxRing: 400);

  double? metersTo(ui.Offset world) {
    final tree = _fromPlayer;
    final v = _vertexNear(world);
    if (tree == null || v == null || !tree.reaches(v)) return null;
    return tree.distanceTo(v) / map.unitsPerMeter;
  }

  List<ui.Offset> _pathTo(ui.Offset world) {
    final tree = _fromPlayer;
    final v = _vertexNear(world);
    if (tree == null || v == null || !tree.reaches(v)) return const [];
    return map.nav.smooth([playerFeet, for (final u in tree.pathTo(v)) map.nav.positionOf(u)]);
  }

  void _updatePreview() {
    final target = hover ?? (entries.isEmpty ? null : entries[selected].position);
    if (target == null) {
      preview = const [];
      previewMeters = null;
      return;
    }
    preview = _pathTo(target);
    previewMeters = metersTo(target);
  }

  void moveSelection(int delta) {
    if (entries.isEmpty) return;
    highlight((selected + delta) % entries.length);
  }

  void highlight(int index) {
    if (index == selected && hover == null) return;
    if (index != selected) UiSounds.instance.play(UiSound.move);
    selected = index;
    hover = null;
    _updatePreview();
    notifyListeners();
  }

  void hoverAt(ui.Offset? world) {
    if (world == hover) return;
    hover = world;
    _updatePreview();
    notifyListeners();
  }

  void confirm([int? index]) {
    if (entries.isEmpty) return;
    if (index != null) selected = index;
    onPick(entries[selected]);
  }

  void pickAt(ui.Offset world, {required double radius}) {
    if (map.isSealed(world)) {
      UiSounds.instance.play(UiSound.error);
      return;
    }
    NavDestination? hit;
    var best = radius;
    for (final d in entries) {
      final dist = (d.position - world).distance;
      if (dist <= best) {
        best = dist;
        hit = d;
      }
    }
    if (hit != null) {
      onPick(hit);
    } else if (_vertexNear(world) != null) {
      onPick(NavDestination.point(world));
    } else {
      UiSounds.instance.play(UiSound.error);
    }
  }
}

String formatMeters(double meters) => '${formatThousands(meters.round())} m';

String formatThousands(int n) {
  final digits = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return out.toString();
}
