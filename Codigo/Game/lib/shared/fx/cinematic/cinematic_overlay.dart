// Barras de cinema, flash de tela e o texto das cinemáticas num único bloco.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';


enum CinematicTextMode { banner, card }

class CinematicOverlay extends Component {
  CinematicOverlay({
    required this.camera,
    super.priority,
    this.accent = const Color(0xFFB04DFF),
    this.accentHot = const Color(0xFFE6B8FF),
    this.captionColor = const Color(0xFFFFF2FF),
    this.letterboxFraction = 0.05,
    this.letterboxStiffness = 6,
  });

  final CameraComponent camera;

  /// Palette and bar size. The defaults are the binary_tree values (its
  /// violet strike theme), so that phase is unchanged; other phases pass
  /// their own.
  final Color accent;
  final Color accentHot;
  final Color captionColor;
  final double letterboxFraction;
  final double letterboxStiffness;

  double _letterbox = 0;
  double _letterboxTarget = 0;

  Color _flashColor = const Color(0xFFFFFFFF);
  double _flashPeak = 0;
  double _flashRemaining = 0;
  double _flashDuration = 0;

  final Paint _barPaint = Paint()..color = const Color(0xFF000000);
  final Paint _flashPaint = Paint();
  final Paint _paint = Paint();

  String title = '';
  String caption = '';
  CinematicTextMode mode = CinematicTextMode.banner;

  double _text = 0;
  double _reveal = 0;
  String _shownTitle = '';

  set letterbox(bool on) => _letterboxTarget = on ? 1 : 0;

  bool get isActive => _letterboxTarget > 0;

  void flash(Color color, {required double alpha, required double duration}) {
    _flashColor = color;
    _flashPeak = alpha;
    _flashDuration = duration;
    _flashRemaining = duration;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final t = 1 - math.exp(-letterboxStiffness * dt);
    _letterbox += (_letterboxTarget - _letterbox) * t;
    if ((_letterbox - _letterboxTarget).abs() < 0.002) {
      _letterbox = _letterboxTarget;
    }
    if (_flashRemaining > 0) {
      _flashRemaining = math.max(0, _flashRemaining - dt);
    }

    if (title != _shownTitle && title.isNotEmpty) {
      _shownTitle = title;
      _reveal = 0;
    }
    _reveal += dt;
    final wantText = isActive && title.isNotEmpty ? 1.0 : 0.0;
    _text += (wantText - _text) * (1 - math.exp(-8 * dt));
    if (_text < 0.01 && wantText == 0) {
      _text = 0;
      _shownTitle = '';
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
      final bar = size.y * letterboxFraction * _letterbox;
      canvas
        ..drawRect(Rect.fromLTWH(0, 0, size.x, bar), _barPaint)
        ..drawRect(Rect.fromLTWH(0, size.y - bar, size.x, bar), _barPaint);
    }

    if (_text > 0 && _shownTitle.isNotEmpty) {
      switch (mode) {
        case CinematicTextMode.card:
          _renderCard(canvas, size);
        case CinematicTextMode.banner:
          _renderBanner(canvas, size);
      }
    }
  }

  double _easeOut(double t) {
    final k = 1 - t.clamp(0.0, 1.0);
    return 1 - k * k * k;
  }

  TextPaint _style(
    Color color,
    double fontSize,
    double alpha,
    double spacing,
  ) => TextPaint(
    style: TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: fontSize,
      color: color.withValues(alpha: alpha.clamp(0.0, 1.0)),
      letterSpacing: fontSize * spacing,
      height: 1,
    ),
  );

  double _drawText(
    Canvas canvas,
    String text,
    Vector2 at,
    Color color,
    double fontSize,
    double alpha, {
    double spacing = 0.12,
  }) {
    final shadow = math.max(2.0, fontSize * 0.09);
    _style(const Color(0xFF07020D), fontSize, alpha * 0.85, spacing).render(
      canvas,
      text,
      at + Vector2(shadow, shadow),
      anchor: Anchor.topCenter,
    );
    final paint = _style(color, fontSize, alpha, spacing);
    paint.render(canvas, text, at, anchor: Anchor.topCenter);
    return paint.toTextPainter(text).width;
  }

  void _renderCard(Canvas canvas, Vector2 size) {
    final unit = size.y / 1080;
    final titleSize = (46 * unit).clamp(18.0, 64.0);
    final captionSize = (20 * unit).clamp(11.0, 28.0);
    final centerY = size.y * 0.42;

    final rise = _easeOut(_reveal / 0.6);
    final alpha = _text * rise;
    final captionAlpha = _text * _easeOut((_reveal - 0.25) / 0.5);

    final bandHalf = titleSize * 2.4;
    _paint.shader = Gradient.linear(
      Offset(0, centerY - bandHalf),
      Offset(0, centerY + bandHalf),
      [
        const Color(0x00050010),
        Color.fromRGBO(5, 0, 16, 0.84 * alpha),
        Color.fromRGBO(5, 0, 16, 0.84 * alpha),
        const Color(0x00050010),
      ],
      [0, 0.25, 0.75, 1],
    );
    canvas.drawRect(
      Rect.fromLTWH(0, centerY - bandHalf, size.x, bandHalf * 2),
      _paint,
    );
    _paint.shader = null;

    final titleTop = centerY - titleSize - 6 * unit + (1 - rise) * 14 * unit;
    final spacing = 0.12 + 0.35 * (1 - rise);
    final titleWidth = _drawText(
      canvas,
      _shownTitle,
      Vector2(size.x / 2, titleTop),
      accentHot,
      titleSize,
      alpha,
      spacing: spacing,
    );

    final gap = 28 * unit;
    final line = math.min(size.x * 0.18, 260 * unit) * rise;
    final lineY = titleTop + titleSize / 2;
    _paint.color = accent.withValues(alpha: 0.9 * alpha);
    canvas
      ..drawRect(
        Rect.fromLTWH(
          size.x / 2 - titleWidth / 2 - gap - line,
          lineY - 1.5 * unit,
          line,
          3 * unit,
        ),
        _paint,
      )
      ..drawRect(
        Rect.fromLTWH(
          size.x / 2 + titleWidth / 2 + gap,
          lineY - 1.5 * unit,
          line,
          3 * unit,
        ),
        _paint,
      );

    if (caption.isNotEmpty) {
      _drawText(
        canvas,
        caption,
        Vector2(size.x / 2, centerY + 22 * unit),
        captionColor,
        captionSize,
        captionAlpha,
        spacing: 0.08,
      );
    }
  }

  void _renderBanner(Canvas canvas, Vector2 size) {
    final unit = size.y / 1080;
    final titleSize = (26 * unit).clamp(13.0, 36.0);
    final captionSize = (17 * unit).clamp(10.0, 24.0);
    final top = size.y * letterboxFraction * _letterbox + 10 * unit;
    final pad = 13 * unit;
    final hasCaption = caption.isNotEmpty;

    final titlePainter = _style(accentHot, titleSize, 1, 0.14);
    final captionPainter = _style(captionColor, captionSize, 1, 0.08);
    final width = math.max(
      titlePainter.toTextPainter(_shownTitle).width,
      hasCaption ? captionPainter.toTextPainter(caption).width : 0.0,
    );
    final height =
        titleSize + (hasCaption ? captionSize + 14 * unit : 0) + pad * 2;
    final plate = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.x / 2, top + height / 2),
        width: width + pad * 3,
        height: height,
      ),
      Radius.circular(6 * unit),
    );
    _paint.color = Color.fromRGBO(6, 0, 16, 0.68 * _text);
    canvas.drawRRect(plate, _paint);
    _paint.color = accent.withValues(alpha: 0.85 * _text);
    canvas.drawRect(
      Rect.fromLTWH(plate.left, plate.bottom - 3 * unit, plate.width, 3 * unit),
      _paint,
    );

    _drawText(
      canvas,
      _shownTitle,
      Vector2(size.x / 2, top + pad),
      accentHot,
      titleSize,
      _text,
      spacing: 0.14,
    );
    if (hasCaption) {
      _drawText(
        canvas,
        caption,
        Vector2(size.x / 2, top + pad + titleSize + 14 * unit),
        captionColor,
        captionSize,
        _text,
        spacing: 0.08,
      );
    }
  }
}
