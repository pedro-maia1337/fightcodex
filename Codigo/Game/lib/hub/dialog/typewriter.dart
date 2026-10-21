// Texto que aparece letra por letra, com o "blip" de máquina de escrever.

import '../../shared/audio/ui_sounds.dart';

class Typewriter {
  Typewriter([this._text = '']);

  static const double charsPerSecond = 40;

  static const double _blipInterval = 0.1;

  String _text;
  double _typed = 0;
  double _sinceBlip = _blipInterval;

  String get text => _text;

  int get visibleChars => _typed.floor().clamp(0, _text.length);

  bool get typing => visibleChars < _text.length;

  /// Avança o texto. Devolve true se apareceu alguma letra nova.
  bool tick(double dt) {
    if (!typing) return false;
    final before = visibleChars;
    _typed += dt * charsPerSecond;
    _sinceBlip += dt;
    final now = visibleChars;
    if (now == before) return false;
    if (_sinceBlip >= _blipInterval && _text[now - 1] != ' ') {
      _sinceBlip = 0;
      UiSounds.instance.play(UiSound.tick);
    }
    return true;
  }

  /// Mostra o texto inteiro. Devolve true se ainda estava digitando.
  bool skip() {
    if (!typing) return false;
    _typed = _text.length.toDouble();
    return true;
  }

  /// Começa a digitar outro texto do zero.
  void restart(String text) {
    _text = text;
    _typed = 0;
    _sinceBlip = _blipInterval;
  }
}
