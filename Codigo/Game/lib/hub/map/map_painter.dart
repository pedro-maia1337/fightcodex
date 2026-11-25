// Desenho do mapa do hub, igual no minimapa e no mapa grande: a foto do
// campus, a rota, os lugares, o rosto de cada professor e o jogador.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../hub_game.dart';
import '../npc_component.dart' show kNpcFootH;
import '../progression/pixel_sprites.dart';
import '../progression/sealed_fog.dart' show kFogColor;
import 'hub_map.dart';
import 'hub_navigator.dart';
import 'hub_places.dart';

const Color kRouteColor = Color(0xFFFFD84A);
const Color kRouteOutline = Color(0xE60A1736);
const Color kPreviewColor = Color(0xFF9CF6FF);
const Color kGoalColor = Color(0xFFFF5A5A);
const Color kPlayerColor = Color(0xFFFFFFFF);
const Color kPlayerRing = Color(0xFF2E6BFF);
const Color kPlaceColor = Color(0xFFE8F1FF);

class MapTransform {
  const MapTransform(this.center, this.scale, this.canvasCenter);

  factory MapTransform.fit(Rect world, Size size) => MapTransform(
        world.center,
        math.min(size.width / world.width, size.height / world.height),
        size.center(Offset.zero),
      );

  final Offset center;
  final double scale;
  final Offset canvasCenter;

  Offset toCanvas(Offset world) => (world - center) * scale + canvasCenter;
  Offset toWorld(Offset canvas) => (canvas - canvasCenter) / scale + center;
  Rect rectToCanvas(Rect r) => Rect.fromPoints(toCanvas(r.topLeft), toCanvas(r.bottomRight));
}

enum MapMode { minimap, full }

class HubMapPainter extends CustomPainter {
  HubMapPainter({
    required this.game,
    required this.map,
    required this.mode,
    this.controller,
    this.minimapSpan = 640,
    super.repaint,
  });

  final HubGame game;
  final HubMap map;
  final MapMode mode;
  final HubMapController? controller;

  final double minimapSpan;

  bool get _full => mode == MapMode.full;

  MapTransform transformFor(Size size) => _full
      ? MapTransform.fit(map.bounds, size)
      : MapTransform(game.playerFeet, size.width / minimapSpan, size.center(Offset.zero));

  @override
  void paint(Canvas canvas, Size size) {
    final t = transformFor(size);
    final time = game.clock.value;
    final frame = Offset.zero & size;
    canvas.save();
    canvas.clipRect(frame);
    canvas.drawRect(frame, Paint()..color = const Color(0xFF050B18));

    final snap = map.snapshot;
    canvas.drawImageRect(
      snap.image,
      Rect.fromLTWH(0, 0, snap.image.width.toDouble(), snap.image.height.toDouble()),
      t.rectToCanvas(snap.worldBounds),
      Paint()..filterQuality = FilterQuality.medium,
    );

    _sealedZones(canvas, t, time);

    final c = controller;
    if (c != null && c.preview.length >= 2) {
      _route(canvas, t, c.preview, time, kPreviewColor, width: 3, opacity: 0.85);
    }
    final nav = map.navigator;
    if (nav.route.length >= 2) _route(canvas, t, nav.route, time, kRouteColor, width: _full ? 4 : 3);

    final markerScale = _full ? 1.0 : 0.62;
    for (final d in map.destinations) {
      if (d.kind == DestinationKind.place && !map.isSealed(d.position)) _place(canvas, t, d, frame, markerScale);
    }

    final goal = nav.goal;
    final dest = nav.destination;
    if (goal != null && dest != null && dest.kind != DestinationKind.professor && dest.kind != DestinationKind.quest) {
      _pin(canvas, t, goal, frame, time, kGoalColor, markerScale);
    }
    if (c != null && c.hover != null) {
      _pin(canvas, t, c.hover!, frame, time, kPreviewColor, markerScale, ghost: true);
      final meters = c.previewMeters;
      if (meters != null) {
        _label(canvas, t.toCanvas(c.hover!) + const Offset(0, 10), formatMeters(meters), kPreviewColor, 10);
      }
    }

    for (final npc in game.npcs) {
      final face = kNpcFaces[npc.npc.nome];
      final image = map.faces[npc.npc.nome];
      if (face == null || image == null) continue;
      final outPos = npc.mapOutdoorPosition;
      final feet = Offset(outPos.x, outPos.y - kNpcFootH / 2);
      if (map.isSealed(feet)) continue;
      final targeted = dest?.npc == npc;
      final selected = c != null && c.hover == null && c.entries.isNotEmpty && c.entries[c.selected].npc == npc;
      _professor(canvas, t, feet, face, image, frame, time, markerScale, highlight: targeted || selected);
    }

    final questObj = game.questMapObjective;
    if (questObj != null) {
      _questObjective(
        canvas,
        t,
        questObj.position,
        questObj.label,
        questObj.isPickup,
        frame,
        time,
        markerScale,
      );
    }

    final tutoringObj = game.tutoringMapObjective;
    if (tutoringObj != null) {
      _questObjective(
        canvas,
        t,
        tutoringObj.position,
        tutoringObj.label,
        false,
        frame,
        time,
        markerScale,
        customColor: const Color(0xFF4ADE80),
      );
    }

    _player(canvas, t, time);
    canvas.restore();
  }

  void _sealedZones(Canvas canvas, MapTransform t, double time) {
    final seals = game.seals;
    if (seals == null) return;
    final revealing = game.cinematic.value?.zone;
    final fog = Paint()
      ..color = kFogColor
      ..isAntiAlias = false;
    for (final zone in seals.sealedZones) {
      final path = Path()
        ..addPolygon([for (final p in zone.points) t.toCanvas(seals.toWorld(p))], true);
      canvas.drawPath(path, fog);
      if (zone == revealing) continue;
      final center = t.toCanvas(seals.toWorld(zone.focus));
      drawLock(canvas, center, _full ? 2 : 1.2);
      if (_full) {
        _label(canvas, center + const Offset(0, 16), zone.area, kPlaceColor, 9);
        _label(canvas, center + const Offset(0, 34), 'VENÇA: ${game.requirementFor(zone).toUpperCase()}', kSealGold, 8);
      }
    }
  }

  void _route(
    Canvas canvas,
    MapTransform t,
    List<Offset> points,
    double time,
    Color color, {
    required double width,
    double opacity = 1,
  }) {
    final path = Path()..moveTo(t.toCanvas(points.first).dx, t.toCanvas(points.first).dy);
    for (final p in points.skip(1)) {
      final c = t.toCanvas(p);
      path.lineTo(c.dx, c.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width + 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = kRouteOutline.withValues(alpha: kRouteOutline.a * opacity),
    );
    final dash = width * 2.6;
    final gap = width * 1.6;
    final period = dash + gap;
    final phase = (time * period * 1.6) % period;
    final dashes = Path();
    for (final metric in path.computeMetrics()) {
      for (var s = phase - period; s < metric.length; s += period) {
        final a = math.max(0.0, s);
        final b = math.min(metric.length, s + dash);
        if (b > a) dashes.addPath(metric.extractPath(a, b), Offset.zero);
      }
    }
    canvas.drawPath(
      dashes,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: opacity),
    );
  }

  (Offset, bool) _clampToFrame(Offset p, Rect frame, double margin) {
    if (_full) return (p, false);
    final inner = frame.deflate(margin);
    if (inner.contains(p)) return (p, false);
    final c = inner.center;
    final d = p - c;
    final sx = d.dx == 0 ? double.infinity : (inner.width / 2) / d.dx.abs();
    final sy = d.dy == 0 ? double.infinity : (inner.height / 2) / d.dy.abs();
    return (c + d * math.min(sx, sy), true);
  }

  void _place(Canvas canvas, MapTransform t, NavDestination d, Rect frame, double k) {
    final p = t.toCanvas(d.position);
    if (!_full && !frame.contains(p)) return;
    final c = controller;
    final selected = c != null && c.hover == null && c.entries.isNotEmpty && c.entries[c.selected] == d;
    final r = (selected ? 7.0 : 5.5) * k;
    final diamond = Path()
      ..moveTo(p.dx, p.dy - r)
      ..lineTo(p.dx + r, p.dy)
      ..lineTo(p.dx, p.dy + r)
      ..lineTo(p.dx - r, p.dy)
      ..close();
    canvas.drawPath(diamond, Paint()..color = kRouteOutline);
    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..color = selected ? kPreviewColor : kPlaceColor,
    );
    canvas.drawCircle(p, 1.6 * k, Paint()..color = selected ? kPreviewColor : kPlaceColor);
    if (_full) {
      _label(canvas, p + Offset(0, r + 9), d.label, selected ? kPreviewColor : kPlaceColor, selected ? 10 : 9);
    }
  }

  void _pin(
    Canvas canvas,
    MapTransform t,
    Offset world,
    Rect frame,
    double time,
    Color color,
    double k, {
    bool ghost = false,
  }) {
    final (p, clamped) = _clampToFrame(t.toCanvas(world), frame, 10);
    final pulse = (time * 1.2) % 1;
    if (!clamped) {
      canvas.drawCircle(
        p,
        (4 + 10 * pulse) * k,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * k
          ..color = color.withValues(alpha: (1 - pulse) * (ghost ? 0.5 : 0.9)),
      );
    }
    final head = p - Offset(0, (clamped ? 0 : 13) * k);
    final r = 6.5 * k;
    if (!clamped) {
      final tip = Path()
        ..moveTo(p.dx, p.dy)
        ..lineTo(head.dx - r * 0.7, head.dy + r * 0.5)
        ..lineTo(head.dx + r * 0.7, head.dy + r * 0.5)
        ..close();
      canvas.drawPath(tip, Paint()..color = kRouteOutline);
    }
    canvas.drawCircle(head, r + 1.5 * k, Paint()..color = kRouteOutline);
    canvas.drawCircle(head, r, Paint()..color = color.withValues(alpha: ghost ? 0.7 : 1));
    canvas.drawCircle(head, r * 0.38, Paint()..color = kRouteOutline);
  }

  void _questObjective(
    Canvas canvas,
    MapTransform t,
    Offset world,
    String label,
    bool isPickup,
    Rect frame,
    double time,
    double k, {
    Color? customColor,
  }) {
    final color = customColor ?? (isPickup ? kRouteColor : kPreviewColor);
    final raw = t.toCanvas(world);
    final r = (_full ? 10.0 : 8.0);
    final (p, clamped) = _clampToFrame(raw, frame, r + 6);
    final pulse = (time * 1.4) % 1;

    if (!clamped) {
      canvas.drawCircle(
        p,
        r + 3 + 12 * pulse,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * k
          ..color = color.withValues(alpha: 1 - pulse),
      );
    } else {
      final dir = (raw - p).direction;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(dir);
      final arrow = Path()
        ..moveTo(r + 7, 0)
        ..lineTo(r + 1, -4.5)
        ..lineTo(r + 1, 4.5)
        ..close();
      canvas.drawPath(arrow, Paint()..color = color);
      canvas.restore();
    }

    final diamond = Path()
      ..moveTo(p.dx, p.dy - r)
      ..lineTo(p.dx + r, p.dy)
      ..lineTo(p.dx, p.dy + r)
      ..lineTo(p.dx - r, p.dy)
      ..close();
    canvas.drawPath(diamond, Paint()..color = kRouteOutline);
    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = color,
    );
    canvas.drawCircle(p, r * 0.35, Paint()..color = color);

    if (_full) {
      _label(canvas, p + Offset(0, r + 8), label, color, 9);
    }
  }

  void _professor(
    Canvas canvas,
    MapTransform t,
    Offset feet,
    NpcFace face,
    ui.Image image,
    Rect frame,
    double time,
    double k, {
    required bool highlight,
  }) {
    final r = (_full ? 15.0 : 11.0) * (highlight ? 1.15 : 1);
    final raw = t.toCanvas(feet);
    final (p, clamped) = _clampToFrame(raw, frame, r + 3);
    final center = clamped ? p : p - Offset(0, r + 6);
    if (!clamped) {
      final tip = Path()
        ..moveTo(p.dx, p.dy)
        ..lineTo(center.dx - r * 0.45, center.dy + r * 0.7)
        ..lineTo(center.dx + r * 0.45, center.dy + r * 0.7)
        ..close();
      canvas.drawPath(tip, Paint()..color = face.color);
    } else {
      final dir = (raw - p).direction;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(dir);
      final arrow = Path()
        ..moveTo(r + 6, 0)
        ..lineTo(r, -4)
        ..lineTo(r, 4)
        ..close();
      canvas.drawPath(arrow, Paint()..color = face.color);
      canvas.restore();
    }
    if (highlight) {
      final pulse = (time * 1.4) % 1;
      canvas.drawCircle(
        center,
        r + 3 + 8 * pulse,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = face.color.withValues(alpha: 1 - pulse),
      );
    }
    paintFace(canvas, image, face, center, r, dimmed: clamped);
    if (_full && highlight) {
      _label(canvas, center + Offset(0, r + 10), face.title, face.color, highlight ? 10 : 9);
    }
  }

  void _player(Canvas canvas, MapTransform t, double time) {
    final p = t.toCanvas(game.playerFeet);
    final k = _full ? 1.0 : 0.85;
    if (_full) {
      final pulse = (time * 0.9) % 1;
      canvas.drawCircle(
        p,
        6 + 12 * pulse,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = kPlayerRing.withValues(alpha: 1 - pulse),
      );
    }
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.rotate(-math.pi / 2 + game.player.facing.index * math.pi / 4);
    final arrow = Path()
      ..moveTo(9 * k, 0)
      ..lineTo(-5 * k, -6.5 * k)
      ..lineTo(-2 * k, 0)
      ..lineTo(-5 * k, 6.5 * k)
      ..close();
    canvas.drawPath(
      arrow,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * k
        ..strokeJoin = StrokeJoin.round
        ..color = kRouteOutline,
    );
    canvas.drawPath(arrow, Paint()..color = kPlayerColor);
    canvas.restore();
    canvas.drawCircle(p, 2.2 * k, Paint()..color = kPlayerRing);
    if (_full) _label(canvas, p + const Offset(0, 18), 'VOCÊ', kPlayerColor, 9);
  }

  static final Map<(String, int, int), TextPainter> _labels = {};

  void _label(Canvas canvas, Offset topCenter, String text, Color color, double size) {
    final painter = _labels.putIfAbsent((text, color.toARGB32(), size.round()), () {
      return TextPainter(
        text: TextSpan(text: text, style: pixelText(size, color)),
        textDirection: TextDirection.ltr,
      )..layout();
    });
    final box = Rect.fromCenter(
      center: topCenter + Offset(0, painter.height / 2),
      width: painter.width + 8,
      height: painter.height + 6,
    );
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(3)), Paint()..color = const Color(0xCC050B18));
    painter.paint(canvas, box.topLeft + const Offset(4, 3));
  }

  @override
  bool shouldRepaint(HubMapPainter old) =>
      old.map != map || old.mode != mode || old.controller != controller || old.minimapSpan != minimapSpan;
}

void paintFace(Canvas canvas, ui.Image image, NpcFace face, Offset center, double radius, {bool dimmed = false}) {
  canvas.drawCircle(center + const Offset(0, 1.5), radius + 2.5, Paint()..color = const Color(0x99000000));
  canvas.drawCircle(center, radius + 2, Paint()..color = face.color);
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: radius)));
  canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF1B2A4A));
  canvas.drawImageRect(
    image,
    face.crop,
    Rect.fromCircle(center: center, radius: radius),
    Paint()..filterQuality = FilterQuality.medium,
  );
  if (dimmed) canvas.drawCircle(center, radius, Paint()..color = const Color(0x55050B18));
  canvas.restore();
}
