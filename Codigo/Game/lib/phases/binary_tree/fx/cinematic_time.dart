// Hit-stop e câmera lenta do jogo.

import 'dart:math' as math;

class CinematicTime {
  double _freezeRemaining = 0;

  double _slowRemaining = 0;
  double _slowDuration = 0;
  double _slowScale = 1;

  void hitStop(double seconds) {
    _freezeRemaining = math.max(_freezeRemaining, seconds);
  }

  void slowMotion(double seconds, double scale) {
    _slowDuration = seconds;
    _slowRemaining = seconds;
    _slowScale = scale;
  }

  double scale(double realDt) {
    if (_freezeRemaining > 0) {
      _freezeRemaining = math.max(0, _freezeRemaining - realDt);
      return 0;
    }
    if (_slowRemaining > 0) {
      _slowRemaining = math.max(0, _slowRemaining - realDt);
      final progress = _slowDuration <= 0
          ? 1.0
          : 1 - _slowRemaining / _slowDuration;
      final t = progress * progress;
      return realDt * (_slowScale + (1 - _slowScale) * t);
    }
    return realDt;
  }
}
