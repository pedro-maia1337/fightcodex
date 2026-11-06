// HUD da Fúria: vida do jogador, vida do boss e avisos.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../player/player_combat_config.dart';

/// Colours of a [BossHud].
class BossHudPalette {
  const BossHudPalette({
    required this.text,
    required this.life,
    required this.dim,
    required this.bossFill,
    required this.danger,
  });

  final Color text;
  final Color life;
  final Color dim;
  final Color bossFill;
  final Color danger;
}

/// The boss-fight HUD both boss phases use: the player's life diamonds,
/// the boss bar (with a lagging "damage taken" trail, shake on hit, act
/// thresholds and an exposed-window pulse) and the warning callout band.
///
/// Extracted from the binary_tree `FuryHud` (Módulo 16 da linked_list);
/// `FuryHud` is now this class with the violet palette.
class BossHud extends PositionComponent {
  BossHud({
    required this.playerHp,
    required this.actLabel,
    required this.bossName,
    required this.bossHp,
    required this.bossThresholds,
    required this.bossExposed,
    required this.hidden,
    required this.palette,
    this.showBoss,
    this.exposedLabel = 'NUCLEO EXPOSTO',
    this.lifeLabel = 'VIDA',
    super.priority,
  });

  final BossHudPalette palette;
  final String exposedLabel;
  final String lifeLabel;

  final int Function() playerHp;
  final String Function() actLabel;
  final String bossName;

  final double Function() bossHp;

  final List<double> Function() bossThresholds;

  final double Function() bossExposed;
  final bool Function() hidden;
  final bool Function()? showBoss;

  Vector2 _screen = Vector2(1280, 720);
  final Paint _paint = Paint();

  String _callout = '';
  double _calloutRemaining = 0;
  static const double _calloutDuration = 1.8;

  int _lastHp = playerMaxHp;
  double _hpShake = 0;
  double _alpha = 1;

  double _bossLag = 1;
  double _bossLagHold = 0;
  double _lastBossHp = 1;
  double _bossShake = 0;
  double _clock = 0;

  void announce(String text) {
    _callout = text;
    _calloutRemaining = _calloutDuration;
  }

  TextPaint _style(Color color, double size, double alpha) => TextPaint(
    style: TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: size,
      color: color.withValues(alpha: alpha.clamp(0.0, 1.0)),
      letterSpacing: size * 0.12,
    ),
  );

  void _write(
    Canvas canvas,
    String text,
    Vector2 at,
    Color color,
    double size, {
    double alpha = 1,
    Anchor anchor = Anchor.topLeft,
  }) {
    final shadow = math.max(1.5, size * 0.12);
    _style(
      const Color(0xFF07020D),
      size,
      alpha * _alpha * 0.85,
    ).render(canvas, text, at + Vector2(shadow, shadow), anchor: anchor);
    _style(
      color,
      size,
      alpha * _alpha,
    ).render(canvas, text, at, anchor: anchor);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _screen = size.clone();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_calloutRemaining > 0) {
      _calloutRemaining = math.max(0, _calloutRemaining - dt);
    }
    final hp = playerHp();
    if (hp < _lastHp) {
      _hpShake = 0.4;
    }
    _lastHp = hp;
    _hpShake = math.max(0, _hpShake - dt);
    _updateBoss(dt);
    final target = hidden() ? 0.0 : 1.0;
    _alpha += (target - _alpha) * (1 - math.exp(-8 * dt));
  }

  @override
  void render(Canvas canvas) {
    if (_alpha < 0.01) {
      return;
    }
    final unit = (_screen.y / 720).clamp(0.8, 2.0);
    _renderLife(canvas, unit);
    if (showBoss?.call() ?? true) _renderBoss(canvas, unit);
    _renderCallout(canvas, unit);
  }

  void _updateBoss(double dt) {
    _clock += dt;
    final hp = bossHp().clamp(0.0, 1.0);
    if (hp < _lastBossHp) {
      _bossShake = 0.25;
      _bossLagHold = 0.45;
    } else if (hp > _lastBossHp) {
      _bossLag = hp;
    }
    _lastBossHp = hp;
    _bossShake = math.max(0, _bossShake - dt);
    if (_bossLagHold > 0) {
      _bossLagHold -= dt;
    } else if (_bossLag > hp) {
      _bossLag = math.max(hp, _bossLag - dt * 0.6);
    }
  }

  void _renderLife(Canvas canvas, double unit) {
    final shake = _hpShake > 0 ? math.sin(_hpShake * 80) * 3 * unit : 0.0;
    final size = 14 * unit;
    final gap = 6 * unit;
    final left = 24 * unit + shake;
    final top = 24 * unit;
    _write(canvas, lifeLabel, Vector2(left, top), palette.text, 9 * unit);
    for (var i = 0; i < playerMaxHp; i++) {
      final cx = left + size / 2 + i * (size + gap);
      final cy = top + 14 * unit + size / 2;
      final alive = i < playerHp();
      final path = Path()
        ..moveTo(cx, cy - size / 2)
        ..lineTo(cx + size / 2, cy)
        ..lineTo(cx, cy + size / 2)
        ..lineTo(cx - size / 2, cy)
        ..close();
      _paint.color = (alive ? palette.life : palette.dim).withValues(
        alpha: _alpha,
      );
      canvas.drawPath(path, _paint);
    }
  }

  void _renderBoss(Canvas canvas, double unit) {
    final width = 340 * unit;
    final shake = _bossShake > 0 ? math.sin(_bossShake * 90) * 3 * unit : 0.0;
    final left = (_screen.x - width) / 2 + shake;
    final top = 22 * unit;
    _write(
      canvas,
      actLabel(),
      Vector2(_screen.x / 2, top),
      palette.text,
      10 * unit,
      anchor: Anchor.topCenter,
    );

    final barTop = top + 17 * unit;
    final barHeight = 9 * unit;
    final hp = bossHp().clamp(0.0, 1.0);
    final exposed = bossExposed().clamp(0.0, 1.0);
    final pulse = 0.5 + 0.5 * math.sin(_clock * 9);

    final frame = Rect.fromLTWH(
      left - 2 * unit,
      barTop - 2 * unit,
      width + 4 * unit,
      barHeight + 4 * unit,
    );
    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.8 * _alpha);
    canvas.drawRect(frame, _paint);
    _paint.color = palette.dim.withValues(alpha: _alpha);
    canvas.drawRect(Rect.fromLTWH(left, barTop, width, barHeight), _paint);

    _paint.color = palette.text.withValues(alpha: 0.85 * _alpha);
    canvas.drawRect(
      Rect.fromLTWH(left, barTop, width * _bossLag, barHeight),
      _paint,
    );

    final fill = exposed > 0
        ? Color.lerp(palette.bossFill, palette.life, pulse)!
        : palette.bossFill;
    _paint.color = fill.withValues(alpha: _alpha);
    canvas.drawRect(
      Rect.fromLTWH(left, barTop, width * hp, barHeight),
      _paint,
    );
    _paint.color = const Color(0xFFFFFFFF).withValues(alpha: 0.18 * _alpha);
    canvas.drawRect(
      Rect.fromLTWH(left, barTop, width * hp, barHeight * 0.35),
      _paint,
    );

    _paint.color = const Color(0xFF07020D).withValues(alpha: _alpha);
    for (final t in bossThresholds()) {
      canvas.drawRect(
        Rect.fromLTWH(left + width * t - unit, barTop, 2 * unit, barHeight),
        _paint,
      );
    }

    final labelTop = barTop + barHeight + 6 * unit;
    _write(
      canvas,
      bossName,
      Vector2(left, labelTop),
      palette.text,
      7 * unit,
      alpha: 0.8,
    );
    if (exposed > 0) {
      _write(
        canvas,
        exposedLabel,
        Vector2(left + width, labelTop),
        palette.life,
        7 * unit,
        alpha: 0.6 + 0.4 * pulse,
        anchor: Anchor.topRight,
      );
      _paint.color = palette.life.withValues(alpha: 0.9 * _alpha);
      canvas.drawRect(
        Rect.fromLTWH(left, barTop + barHeight + 2 * unit, width * exposed,
            2 * unit),
        _paint,
      );
    }
  }

  void _renderCallout(Canvas canvas, double unit) {
    if (_calloutRemaining <= 0) {
      return;
    }
    final elapsed = _calloutDuration - _calloutRemaining;
    final fadeIn = math
        .min(elapsed / 0.2, _calloutRemaining / 0.4)
        .clamp(0.0, 1.0);
    final alpha = fadeIn * _alpha;
    final textSize = 14 * unit;
    final icon = textSize * 1.7;
    final gap = textSize * 0.9;
    final textWidth = _style(
      palette.danger,
      textSize,
      1,
    ).toTextPainter(_callout).width;
    final groupWidth = icon + gap + textWidth;
    final centerY = _screen.y * 0.24 + textSize / 2;
    final left = (_screen.x - groupWidth) / 2;

    final bandWidth = groupWidth + 220 * unit;
    final bandHeight = textSize * 3.2;
    final band = Rect.fromCenter(
      center: Offset(_screen.x / 2, centerY),
      width: bandWidth,
      height: bandHeight,
    );
    Shader fade(double peak) => Gradient.linear(
      band.centerLeft,
      band.centerRight,
      [
        const Color(0x00000000),
        Color.fromRGBO(0, 0, 0, peak * alpha),
        Color.fromRGBO(0, 0, 0, peak * alpha),
        const Color(0x00000000),
      ],
      [0, 0.25, 0.75, 1],
    );
    _paint.shader = fade(0.78);
    canvas.drawRect(band, _paint);
    _paint.shader = Gradient.linear(
      band.centerLeft,
      band.centerRight,
      [
        palette.danger.withValues(alpha: 0),
        palette.danger.withValues(alpha: 0.9 * alpha),
        palette.danger.withValues(alpha: 0),
      ],
      [0, 0.5, 1],
    );
    final line = 2 * unit;
    canvas
      ..drawRect(Rect.fromLTWH(band.left, band.top, band.width, line), _paint)
      ..drawRect(
        Rect.fromLTWH(band.left, band.bottom - line, band.width, line),
        _paint,
      );
    _paint.shader = null;

    final pulse = 1 + 0.08 * math.sin(elapsed * 14);
    _renderWarningIcon(
      canvas,
      Offset(left + icon / 2, centerY),
      icon * pulse,
      alpha,
    );
    _write(
      canvas,
      _callout,
      Vector2(left + icon + gap, centerY - textSize / 2),
      palette.danger,
      textSize,
      alpha: fadeIn,
    );
  }

  void _renderWarningIcon(
    Canvas canvas,
    Offset center,
    double size,
    double alpha,
  ) {
    final h = size * 0.9;
    final triangle = Path()
      ..moveTo(center.dx, center.dy - h / 2)
      ..lineTo(center.dx + size / 2, center.dy + h / 2)
      ..lineTo(center.dx - size / 2, center.dy + h / 2)
      ..close();
    _paint.color = palette.danger.withValues(alpha: alpha);
    canvas.drawPath(triangle, _paint);
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.07
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF07020D).withValues(alpha: alpha * 0.9);
    canvas.drawPath(triangle, _paint);
    _paint.style = PaintingStyle.fill;

    final bar = size * 0.12;
    final ink = const Color(0xFF07020D).withValues(alpha: alpha);
    _paint.color = ink;
    canvas
      ..drawRect(
        Rect.fromLTWH(center.dx - bar / 2, center.dy - h * 0.18, bar, h * 0.38),
        _paint,
      )
      ..drawRect(
        Rect.fromLTWH(center.dx - bar / 2, center.dy + h * 0.28, bar, bar),
        _paint,
      );
  }
}
