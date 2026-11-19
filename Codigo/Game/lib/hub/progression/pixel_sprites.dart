// Sprites em pixel art desenhados direto no canvas: o cadeado do selo e a seta sobre o professor liberado.

import 'dart:ui';

const Color kSealGold = Color(0xFFF2C230);
const Color kSealInk = Color(0xFF1B1410);

const Map<String, Color> _palette = {
  'd': kSealInk,
  's': Color(0xFFC9C3D6),
  'g': kSealGold,
  'h': Color(0xFFFFF0A0),
  'k': Color(0xFF3A2410),
};

const List<String> kLockShackle = [
  '..ddddd..',
  '.dsssssd.',
  '.ds...sd.',
  '.ds...sd.',
];

const List<String> kLockBody = [
  'ddddddddd',
  'dhggggggd',
  'dhggkgggd',
  'dgggkgggd',
  'dgggkgggd',
  'dgggggggd',
  'ddddddddd',
];

const List<String> kArrowDown = [
  'ddddddd',
  'dgggggd',
  'ddgggdd',
  '.dgggd.',
  '..dgd..',
  '...d...',
];

final Paint _pixel = Paint()..isAntiAlias = false;

Color? pixelColor(String key, Map<String, Color> recolor) => recolor[key] ?? _palette[key];

void drawPixels(
  Canvas canvas,
  List<String> rows,
  Offset topLeft,
  double px, {
  Map<String, Color> recolor = const {},
}) {
  for (var y = 0; y < rows.length; y++) {
    final row = rows[y];
    for (var x = 0; x < row.length; x++) {
      final color = pixelColor(row[x], recolor);
      if (color == null) continue;
      _pixel.color = color;
      canvas.drawRect(Rect.fromLTWH(topLeft.dx + x * px, topLeft.dy + y * px, px, px), _pixel);
    }
  }
}

Iterable<(Offset, Color)> pixelsOf(List<String> rows, Offset topLeft, double px) sync* {
  for (var y = 0; y < rows.length; y++) {
    final row = rows[y];
    for (var x = 0; x < row.length; x++) {
      final color = pixelColor(row[x], const {});
      if (color != null) yield (topLeft + Offset((x + 0.5) * px, (y + 0.5) * px), color);
    }
  }
}

void drawLock(Canvas canvas, Offset center, double px, {double lift = 0}) {
  final left = center.dx - 4.5 * px;
  final top = center.dy - 5.5 * px;
  drawPixels(canvas, kLockShackle, Offset(left, top - lift * px), px);
  drawPixels(canvas, kLockBody, Offset(left, top + 4 * px), px);
}

Iterable<(Offset, Color)> lockPixels(Offset center, double px) sync* {
  final left = center.dx - 4.5 * px;
  final top = center.dy - 5.5 * px;
  yield* pixelsOf(kLockShackle, Offset(left, top), px);
  yield* pixelsOf(kLockBody, Offset(left, top + 4 * px), px);
}
