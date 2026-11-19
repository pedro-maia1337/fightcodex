// Névoa preta translúcida sobre as áreas seladas, com borda de fumaça e o cadeado em pixel art na entrada.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle, Shadow;

import '../hub_game.dart';
import 'hub_seals.dart';
import 'hub_zones.dart';
import 'pixel_sprites.dart';
import 'zone_unlock_cinematic.dart';

const Color kFogColor = Color(0xB8000000);
const double kLockPixel = 1.5;
const double kDissolveNoise = 48;
const double kSmokeFade = 36;

class SealedFogComponent extends Component with HasGameReference<HubGame> {
  SealedFogComponent() : super(priority: 1001);

  double _time = 0;

  final Paint _fog = Paint()
    ..color = const Color(0xFF000000)
    ..isAntiAlias = false;
  final Paint _layer = Paint()..color = Color.fromRGBO(0, 0, 0, kFogColor.a);
  final Paint _fade = Paint()
    ..blendMode = BlendMode.dstOut
    ..style = PaintingStyle.stroke
    ..strokeWidth = kSmokeFade
    ..strokeJoin = StrokeJoin.round
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, kSmokeFade / 3);
  final Paint _haze = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  final Paint _box = Paint()
    ..color = const Color(0xCC000000)
    ..isAntiAlias = false;

  String? _restKey;
  Path? _rest;

  final Map<(String, int, double), TextPainter> _texts = {};

  @override
  void update(double dt) => _time += dt;

  @override
  void render(Canvas canvas) {
    final seals = game.seals;
    if (seals == null || seals.sealedIds.isEmpty) return;
    final view = game.camera.visibleWorldRect.inflate(40);
    final cine = game.cinematic.value;
    final revealing = cine != null && seals.isSealed(cine.zone.faseId) ? cine : null;

    final dissolving = revealing != null && revealing.burst;
    final rest = _pathExcept(seals, revealing?.zone);
    final edge = dissolving ? rest : _pathExcept(seals, null);

    canvas.saveLayer(view, _layer);
    if (rest != null) canvas.drawPath(rest, _fog);
    if (revealing != null) {
      if (dissolving) {
        _dissolve(canvas, seals, revealing, view);
      } else {
        canvas.drawPath(seals.pathOf(revealing.zone), _fog);
      }
    }
    if (edge != null) {
      canvas.drawPath(edge, _fade);
      _hazeAlong(canvas, edge);
    }
    canvas.restore();

    for (final zone in seals.sealedZones) {
      if (revealing?.zone == zone) {
        if (!revealing!.burst) _lock(canvas, seals, zone, view, revealing.breakProgress);
      } else {
        _lock(canvas, seals, zone, view, 0);
      }
    }
  }

  Path? _pathExcept(HubSeals seals, HubZone? skip) {
    final key = '${seals.sealedIds.toList()..sort()}|${skip?.faseId}';
    if (key == _restKey) return _rest;
    _restKey = key;
    final paths = seals.sealedZones.where((z) => z != skip).map(seals.pathOf).toList();
    _rest = paths.isEmpty ? null : paths.reduce((a, b) => Path.combine(PathOperation.union, a, b));
    return _rest;
  }

  static double _hash(int x, int y) {
    var h = x * 374761393 + y * 668265263;
    h = (h ^ (h >> 13)) * 1274126177;
    h = h ^ (h >> 16);
    return (h & 0xFFFF) / 0xFFFF;
  }

  void _hazeAlong(Canvas canvas, Path edge) {
    final breathe = 0.5 + 0.5 * math.sin(_time * 0.6);
    final width = kSmokeFade * (1 + 0.12 * breathe);
    _haze
      ..strokeWidth = width
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, width / 2.4)
      ..color = Color.fromRGBO(0, 0, 0, 0.5 + 0.08 * breathe);
    canvas.drawPath(edge, _haze);
  }

  void _dissolve(Canvas canvas, HubSeals seals, ZoneUnlockCinematic cine, Rect view) {
    final tw = seals.tileWorld;
    final r = cine.revealRadius;
    final zone = cine.zone;
    final cells = Path();
    for (var cx = (view.left / tw).floor(); cx <= (view.right / tw).ceil(); cx++) {
      for (var cy = (view.top / tw).floor(); cy <= (view.bottom / tw).ceil(); cy++) {
        if (!zone.contains(cx + 0.5, cy + 0.5)) continue;
        final center = Offset((cx + 0.5) * tw, (cy + 0.5) * tw);
        if ((center - cine.gate).distance + _hash(cx, cy) * kDissolveNoise > r) {
          cells.addRect(Rect.fromLTWH(cx * tw, cy * tw, tw, tw));
        }
      }
    }
    canvas.drawPath(cells, _fog);
  }

  TextPainter _text(String text, Color color, double size) {
    return _texts.putIfAbsent((text, color.toARGB32(), size), () {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'PressStart2P',
            fontSize: size,
            color: color,
            shadows: const [Shadow(color: Color(0xFF000000), offset: Offset(0.5, 0.5))],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
  }

  void _label(Canvas canvas, Offset center, String text, Color color, double size) {
    final painter = _text(text, color, size);
    final box = Rect.fromCenter(center: center, width: painter.width + 4, height: painter.height + 3);
    canvas.drawRect(box, _box);
    painter.paint(canvas, Offset(center.dx - painter.width / 2, center.dy - painter.height / 2));
  }

  void _lock(Canvas canvas, HubSeals seals, HubZone zone, Rect view, double breaking) {
    final c = seals.toWorld(zone.gate);
    if (!view.inflate(40).contains(c)) return;
    const px = kLockPixel;
    if (breaking > 0) {
      final shake = breaking > 0.25 ? ((_time * 24).floor().isEven ? px : -px) : 0.0;
      final lift = breaking > 0.7 ? 2.0 : (breaking > 0.45 ? 1.0 : 0.0);
      drawLock(canvas, c + Offset(shake, 0), px, lift: lift);
      return;
    }
    final bob = (_time * 1.5).floor().isEven ? 0.0 : px;
    drawLock(canvas, c - Offset(0, bob), px);
    _label(canvas, c + const Offset(0, -14), 'SELADO', const Color(0xFFFFFFFF), 3.6);
    _label(canvas, c + const Offset(0, 12), zone.area, const Color(0xFFFFFFFF), 2.6);
    _label(canvas, c + const Offset(0, 17.5), 'VENÇA: ${game.requirementFor(zone).toUpperCase()}', kSealGold, 2.4);
  }
}
