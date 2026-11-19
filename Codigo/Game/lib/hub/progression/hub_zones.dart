// Áreas do hub que ficam seladas pela névoa até a fase anterior da campanha ser vencida.

import 'dart:ui';

import '../../phases/binary_tree/binary_tree_phase.dart';
import '../../phases/grafos/grafos_phase.dart';
import '../../phases/linked_list/linked_list_phase.dart';

class HubZone {
  const HubZone({
    required this.faseId,
    required this.area,
    required this.phaseTitle,
    required this.npc,
    required this.professor,
    required this.color,
    required this.points,
    required this.gate,
    required this.focus,
  });

  final String faseId;
  final String area;
  final String phaseTitle;
  final String npc;
  final String professor;
  final Color color;
  final List<Offset> points;
  final Offset gate;
  final Offset focus;

  bool contains(double tileX, double tileY) {
    var inside = false;
    for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
      final a = points[i];
      final b = points[j];
      if ((a.dy > tileY) != (b.dy > tileY) && tileX < (b.dx - a.dx) * (tileY - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }

  Path worldPath(double tileWorld) =>
      Path()..addPolygon([for (final p in points) p * tileWorld], true);
}

final List<HubZone> kHubZones = [
  HubZone(
    faseId: linkedListPhase.faseId,
    area: 'BOSQUE DO PRÉDIO 34',
    phaseTitle: 'LISTA ENCADEADA',
    npc: 'Ilo',
    professor: 'PROF. ILO',
    color: const Color(0xFFF59AB4),
    points: const [Offset(-130, -112), Offset(252, -112), Offset(252, -27), Offset(-130, -27)],
    gate: const Offset(23, -27),
    focus: const Offset(24, -44),
  ),
  HubZone(
    faseId: binaryTreePhase.faseId,
    area: 'PRAÇA DA CAPELA',
    phaseTitle: 'ÁRVORE BINÁRIA',
    npc: 'Max',
    professor: 'PROF. MAX',
    color: const Color(0xFF9CF6FF),
    points: const [
      Offset(-8, 17),
      Offset(92, 17),
      Offset(92, -27),
      Offset(252, -27),
      Offset(252, 152),
      Offset(-8, 152),
    ],
    gate: const Offset(12, 17),
    focus: const Offset(19, 46),
  ),
  HubZone(
    faseId: grafosPhase.faseId,
    area: 'ALA DO POSTO',
    phaseTitle: 'GRAFOS',
    npc: 'Silvio',
    professor: 'PROF. SILVIO',
    color: const Color(0xFF8FD694),
    points: const [
      Offset(-130, -27),
      Offset(-3, -27),
      Offset(-3, 17),
      Offset(-8, 17),
      Offset(-8, 152),
      Offset(-130, 152),
    ],
    gate: const Offset(-3, 4),
    focus: const Offset(-12, 13),
  ),
];

HubZone? hubZoneOf(String faseId) {
  for (final zone in kHubZones) {
    if (zone.faseId == faseId) return zone;
  }
  return null;
}

HubZone? hubZoneForNpc(String npc) {
  for (final zone in kHubZones) {
    if (zone.npc == npc) return zone;
  }
  return null;
}
