// Lugares marcados no mapa do hub e o rosto de cada professor.

import 'dart:ui';

class HubPlace {
  const HubPlace(this.name, this.tileX, this.tileY);

  final String name;
  final double tileX;
  final double tileY;
}

const List<HubPlace> kHubPlaces = [
  HubPlace('BIBLIOTECA', 147, -63),
  HubPlace('PRÉDIO 34', 23, -45),
  HubPlace('ESTACIONAMENTO', 44, -33),
  HubPlace('DCE', 37, -7.5),
  HubPlace('PRÉDIO 41', -15, -6),
  HubPlace('POSTO', -11, 13),
  HubPlace('SANTANDER', -20.5, 31),
  HubPlace('PRÉDIO 43', -4, 30),
];

class NpcFace {
  const NpcFace({
    required this.title,
    required this.image,
    required this.crop,
    required this.color,
  });

  final String title;
  final String image;
  final Rect crop;

  final Color color;
}

const Map<String, NpcFace> kNpcFaces = {
  'Max': NpcFace(
    title: 'PROF. MAX',
    image: 'npcs/max/max_portrait.png',
    crop: Rect.fromLTWH(28, 16, 320, 320),
    color: Color(0xFF9CF6FF),
  ),
  'Felipe Belém': NpcFace(
    title: 'PROF. FELIPE BELÉM',
    image: 'npcs/felipe_belem/felipe_belem_portrait.png',
    crop: Rect.fromLTWH(6, 4, 181, 181),
    color: Color(0xFFFFC857),
  ),
  'Silvio': NpcFace(
    title: 'PROF. SILVIO',
    image: 'npcs/silvio/silvio_portrait.png',
    crop: Rect.fromLTWH(15, 30, 300, 300),
    color: Color(0xFF8FD694),
  ),
  'Ilo': NpcFace(
    title: 'PROF. ILO',
    image: 'npcs/ilo/ilo_portrait.png',
    crop: Rect.fromLTWH(30, 15, 320, 320),
    color: Color(0xFFF59AB4),
  ),
};
