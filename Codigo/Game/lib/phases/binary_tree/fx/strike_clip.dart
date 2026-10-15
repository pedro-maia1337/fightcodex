// Componente que toca um clipe de sprites pré-renderizado.

import 'dart:ui';

import 'package:flame/components.dart';

import 'strike_clip_data.dart';

class StrikeClip extends Component {
  StrikeClip(
    this.data, {
    Vector2? at,
    this.path,
    this.band,
    super.priority,
  }) : at = at ?? Vector2.zero();

  final StrikeClipData data;
  final Vector2 at;
  final List<List<double>>? path;
  final (double, double) Function()? band;

  double _t = 0;
  double? _fadeDuration;
  double _fadeRemaining = 0;

  final Paint _paint = Paint()..filterQuality = FilterQuality.low;

  void fadeOut(double seconds) {
    if (_fadeDuration == null) {
      _fadeDuration = seconds;
      _fadeRemaining = seconds;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_fadeDuration != null) {
      _fadeRemaining -= dt;
      if (_fadeRemaining <= 0) {
        removeFromParent();
      }
    }
    if (data.indexAt(_t) == null) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final i = data.indexAt(_t);
    final frame = i == null ? null : data.frames[i];
    if (frame == null) {
      return;
    }
    final fade = _fadeDuration;
    final alpha = fade == null ? 1.0 : (_fadeRemaining / fade).clamp(0.0, 1.0);
    _paint
      ..blendMode = data.blend
      ..color = Color.fromRGBO(255, 255, 255, alpha);

    canvas.save();
    final band = this.band?.call();
    if (band != null) {
      canvas.clipRect(Rect.fromLTRB(-1e5, band.$1, 1e5, band.$2));
    }
    final path = this.path;
    if (path != null) {
      final p = path[(_t ~/ data.step).clamp(0, path.length - 1)];
      canvas.translate(p[0], p[1]);
      if (p.length > 2) {
        canvas.rotate(p[2]);
      }
    } else {
      canvas.translate(at.x, at.y);
    }
    canvas.drawImageRect(frame.image, frame.src, frame.dst, _paint);
    canvas.restore();
  }
}
