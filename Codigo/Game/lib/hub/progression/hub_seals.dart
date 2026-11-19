// Quais áreas do hub estão seladas agora, com os caminhos já prontos em coordenadas do mundo.

import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'hub_zones.dart';

class HubSeals extends ChangeNotifier {
  HubSeals({required this.tileWorld, List<HubZone>? zones}) : zones = zones ?? kHubZones;

  final double tileWorld;
  final List<HubZone> zones;

  final Set<String> _sealed = {};
  final Map<String, Path> _paths = {};
  Path? _union;

  Set<String> get sealedIds => Set.unmodifiable(_sealed);

  bool isSealed(String faseId) => _sealed.contains(faseId);

  Iterable<HubZone> get sealedZones => zones.where((z) => _sealed.contains(z.faseId));

  Path pathOf(HubZone zone) => _paths.putIfAbsent(zone.faseId, () => zone.worldPath(tileWorld));

  Path? get union {
    if (_sealed.isEmpty) return null;
    return _union ??= sealedZones.map(pathOf).reduce((a, b) => Path.combine(PathOperation.union, a, b));
  }

  Offset toWorld(Offset tile) => tile * tileWorld;

  HubZone? sealedAtWorld(Offset world) {
    if (_sealed.isEmpty) return null;
    final x = world.dx / tileWorld;
    final y = world.dy / tileWorld;
    for (final zone in sealedZones) {
      if (zone.contains(x, y)) return zone;
    }
    return null;
  }

  HubZone? zoneAtWorld(Offset world) {
    final x = world.dx / tileWorld;
    final y = world.dy / tileWorld;
    for (final zone in zones) {
      if (zone.contains(x, y)) return zone;
    }
    return null;
  }

  bool blocks(Rect feet) => sealedAtWorld(Offset(feet.center.dx, feet.bottom)) != null;

  void seal(String faseId) {
    if (_sealed.add(faseId)) _changed();
  }

  void unseal(String faseId) {
    if (_sealed.remove(faseId)) _changed();
  }

  void _changed() {
    _union = null;
    notifyListeners();
  }
}
