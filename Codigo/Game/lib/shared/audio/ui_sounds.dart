import 'dart:async';

import 'game_audio.dart';

enum UiSound {
  move('ui_move.mp3', 0.6, 3),
  tick('ui_tick.mp3', 0.7, 3),
  select('ui_select.mp3', 0.8, 2),
  tab('ui_tab.mp3', 0.8, 2),
  capture('ui_capture.mp3', 0.8, 1),
  confirm('ui_confirm.mp3', 0.85, 2),
  error('ui_error.mp3', 0.85, 2),
  open('ui_open.mp3', 0.9, 1),
  close('ui_close.mp3', 0.85, 1);

  const UiSound(this.file, this.volume, this.voices);

  final String file;
  final double volume;
  final int voices;
}

class UiSounds {
  UiSounds._();

  static final UiSounds instance = UiSounds._();

  static const String prefix = 'assets/ui/audio/';

  static const Duration _minGap = Duration(milliseconds: 45);

  late final GameAudio _audio = GameAudio(prefix: prefix);
  Future<void>? _loading;
  DateTime _quietUntil = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> load() => _loading ??= _audio.load(
    sfx: {for (final sound in UiSound.values) sound.file: sound.voices},
    preloadVoices: true,
  );

  void play(UiSound sound) {
    unawaited(load());
    final now = DateTime.now();
    if (sound == UiSound.move && now.isBefore(_quietUntil)) return;
    if (sound == UiSound.open || sound == UiSound.close) {
      _quietUntil = now.add(const Duration(milliseconds: 250));
    }
    _audio.play(sound.file, volume: sound.volume, minGap: _minGap);
  }
}
