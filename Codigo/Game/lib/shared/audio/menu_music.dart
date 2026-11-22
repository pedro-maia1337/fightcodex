// Música tema do Menu Inicial (continua suavemente na Seleção de Personagem,
// Sobre e Configurações, e para ao entrar no Hub).

import 'dart:async';

import 'game_audio.dart';

class MenuMusic {
  MenuMusic._();

  static final MenuMusic instance = MenuMusic._();

  static const String _file = 'menu_theme.mp3';

  final GameAudio _audio = GameAudio(prefix: 'assets/ui/audio/');
  bool _loaded = false;
  bool _playing = false;

  Future<void> start() async {
    if (_playing || !_audio.isEnabled) return;
    _playing = true;
    if (!_loaded) {
      await _audio.load(sfx: const {}, streams: const [_file]);
      _loaded = true;
    }
    if (!_playing) return;
    await _audio.crossfadeMusic(_file, volume: 0.48, fadeIn: 1.4);
  }

  void stop({double fadeOut = 0.8}) {
    if (!_playing) return;
    _playing = false;
    _audio.stopMusic(fadeOut: fadeOut);
  }
}
