// Barras de cinema, título, legenda e flash de tela.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../boss/root_strike_config.dart';

class CinematicOverlay extends Component {
  CinematicOverlay({required this.camera, super.priority});

  final CameraComponent camera;

  double _letterbox = 0;
  double _letterboxTarget = 0;

  Color _flashColor = const Color(0xFFFFFFFF);
  double _flashPeak = 0;
  double _flashRemaining = 0;
  double _flashDuration = 0;

  final Paint _barPaint = Paint()..color = const Color(0xFF000000);
  final Paint _flashPaint = Paint();

  String title = '';

  String caption = '';

  set letterbox(bool on) => _letterboxTarget = on ? 1 : 0;

  void flash(Color color, {required double alpha, required double duration}) {
    _flashColor = color;
    _flashPeak = alpha;
    _flashDuration = duration;
    _flashRemaining = duration;
  }

  TextPaint _text(Color color, double fontSize, double alpha) => TextPaint(
    style: TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: fontSize,
      color: color.withValues(alpha: alpha),
      letterSpacing: fontSize * 0.15,
    ),
  );

  @override
  void update(double dt) {
    super.update(dt);
    final t = 1 - math.exp(-cinematicLetterboxStiffness * dt);
    _letterbox += (_letterboxTarget - _letterbox) * t;
    if ((_letterbox - _letterboxTarget).abs() < 0.002) {
      _letterbox = _letterboxTarget;
    }
    if (_flashRemaining > 0) {
      _flashRemaining = math.max(0, _flashRemaining - dt);
    }
  }

  @override
  void render(Canvas canvas) {
    final size = camera.viewport.size;
    if (size.x <= 0 || size.y <= 0) {
      return;
    }

    if (_flashRemaining > 0 && _flashDuration > 0) {
      final k = _flashRemaining / _flashDuration;
      _flashPaint
        ..color = _flashColor.withValues(alpha: _flashPeak * k * k)
        ..blendMode = BlendMode.plus;
      canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y), _flashPaint);
    }

    if (_letterbox > 0) {
      final full = size.y * cinematicLetterboxFraction;
      final bar = full * _letterbox;
      canvas.drawRect(Rect.fromLTWH(0, 0, size.x, bar), _barPaint);
      canvas.drawRect(
        Rect.fromLTWH(0, size.y - bar, size.x, bar),
        _barPaint,
      );
      final textAlpha = ((_letterbox - 0.6) / 0.4).clamp(0.0, 1.0);
      if (textAlpha > 0) {
        final fontSize = (full * 0.3).clamp(9.0, 18.0);
        if (title.isNotEmpty) {
          _text(rootStrikeVioletHot, fontSize, textAlpha).render(
            canvas,
            title,
            Vector2(size.x / 2, bar - full / 2),
            anchor: Anchor.center,
          );
        }
        if (caption.isNotEmpty) {
          _text(rootStrikeCore, fontSize * 0.75, textAlpha).render(
            canvas,
            caption,
            Vector2(size.x / 2, size.y - bar + full / 2),
            anchor: Anchor.center,
          );
        }
      }
    }
  }
}
