// Serviço de áudio genérico

import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io' show Platform;

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show MissingPluginException;

import '../settings/game_settings.dart';

bool get _runningUnderFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

class GameAudio {
  GameAudio({required this.prefix, bool? enabled, GameSettings? settings})
    : _enabled = enabled ?? !_runningUnderFlutterTest,
      _settings = settings ?? GameSettings.instance {
    _settings.addListener(_applyGains);
  }

  static bool _platformConfigured = false;

  static final AudioContext _gameAudioContext = AudioContext(
    // A categoria ambient já toca junto com o áudio de outros apps. A opção
    // mixWithOthers só é aceita com playback/playAndRecord/multiRoute: com
    // ambient ela dispara um assert do audioplayers que, em debug, impedia a
    // criação de todos os players (o jogo ficava sem som em todas as
    // plataformas).
    iOS: AudioContextIOS(
      category: AVAudioSessionCategory.ambient,
      options: const {},
    ),
    android: const AudioContextAndroid(
      isSpeakerphoneOn: false,
      stayAwake: false,
      contentType: AndroidContentType.music,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  /// Configura o contexto global de áudio para que músicas, efeitos sonoros e
  /// sons de interface toquem juntos no Android/iOS sem um roubar foco do outro.
  static Future<void> configurePlatformAudio() async {
    if (_platformConfigured || _runningUnderFlutterTest || kIsWeb) return;
    _platformConfigured = true;
    try {
      await AudioPlayer.global.setAudioContext(_gameAudioContext);
    } catch (error) {
      developer.log('falha ao configurar AudioContext: $error', name: 'GameAudio');
    }
  }

  final String prefix;
  final GameSettings _settings;
  bool _enabled;
  bool _disposed = false;
  bool _paused = false;

  late final AudioCache _cache = AudioCache(prefix: prefix);
  final Map<String, AudioPool> _pools = {};
  final Map<String, _Channel> _channels = {};
  final Map<String, DateTime> _lastPlay = {};
  final Set<Type> _reported = {};

  Timer? _fadeTicker;
  String _musicChannel = _musicA;

  static const String _musicA = '_music_a';
  static const String _musicB = '_music_b';
  static const Duration _fadeTick = Duration(milliseconds: 80);

  bool get isEnabled => _enabled && !_disposed;

  Future<void> load({
    required Map<String, int> sfx,
    List<String> streams = const [],
    bool preloadVoices = false,
  }) async {
    if (!isEnabled) {
      return;
    }
    await configurePlatformAudio();
    await _guard(() => _cache.loadAll([...sfx.keys, ...streams]));
    unawaited(_createPools(sfx, preloadVoices));
  }

  Future<void> _createPools(Map<String, int> sfx, bool preloadVoices) async {
    final isAndroid = !kIsWeb && Platform.isAndroid;
    for (final entry in sfx.entries) {
      if (!isEnabled) {
        return;
      }
      await _guard(() async {
        final maxPlayers = isAndroid ? 1 : entry.value;
        final pool = await AudioPool.create(
          source: AssetSource(entry.key),
          audioCache: _cache,
          audioContext: _gameAudioContext,
          maxPlayers: maxPlayers,
          minPlayers: isAndroid ? 1 : (preloadVoices ? maxPlayers : 1),
        );
        if (_disposed) {
          await pool.dispose();
        } else {
          _pools[entry.key] = pool;
        }
      });
    }
  }

  void play(String file, {double volume = 1, Duration? minGap}) {
    final gain = volume * _settings.sfxGain;
    if (!isEnabled || _paused || gain <= 0) {
      return;
    }
    final pool = _pools[file];
    if (pool == null) {
      return;
    }
    if (minGap != null) {
      final now = DateTime.now();
      final last = _lastPlay[file];
      if (last != null && now.difference(last) < minGap) {
        return;
      }
      _lastPlay[file] = now;
    }
    _guard(() => pool.start(volume: gain.clamp(0.0, 1.0)));
  }

  Future<void> playChannel(
    String channel,
    String file, {
    double volume = 1,
    bool loop = false,
    double fadeIn = 0,
    bool music = false,
  }) async {
    if (!isEnabled) {
      return;
    }
    await configurePlatformAudio();
    final ch = _channels.putIfAbsent(channel, _Channel.new)..music = music;
    await _guard(() async {
      final player = await ch.ensurePlayer(_cache, _gameAudioContext);
      await player.stop();
      await player.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.stop);
      final isAndroid = !kIsWeb && Platform.isAndroid;
      final startVolume = fadeIn > 0 ? (isAndroid ? 0.02 : 0.0) : volume;
      ch
        ..file = file
        ..volume = startVolume
        ..target = volume
        ..rate = fadeIn > 0 ? (volume - startVolume).abs() / fadeIn : 0
        ..stopAtTarget = false;
      if (!_paused && !_disposed) {
        await player.play(AssetSource(file), volume: _gained(ch));
      } else {
        await player.setSource(AssetSource(file));
        await player.setVolume(_gained(ch));
      }
    });
    if (_disposed) {
      await _guard(() async => ch.player?.dispose());
      return;
    }
    _ensureTicker();
  }

  void fadeChannel(
    String channel, {
    required double volume,
    double seconds = 0.5,
    bool stop = false,
  }) {
    final ch = _channels[channel];
    if (ch == null || ch.file == null || !isEnabled) {
      return;
    }
    ch
      ..target = volume
      ..rate = seconds <= 0
          ? double.infinity
          : (ch.volume - volume).abs() / seconds
      ..stopAtTarget = stop;
    _ensureTicker();
  }

  void stopChannel(String channel, {double fadeOut = 0}) =>
      fadeChannel(channel, volume: 0, seconds: fadeOut, stop: true);

  bool isChannelPlaying(String channel, String file) =>
      _channels[channel]?.file == file;

  Future<void> crossfadeMusic(
    String file, {
    double volume = 1,
    double fadeOut = 1,
    double fadeIn = 1,
  }) async {
    if (isChannelPlaying(_musicChannel, file)) {
      fadeChannel(_musicChannel, volume: volume, seconds: fadeIn);
      return;
    }
    final old = _musicChannel;
    _musicChannel = old == _musicA ? _musicB : _musicA;
    stopChannel(old, fadeOut: fadeOut);
    await playChannel(
      _musicChannel,
      file,
      volume: volume,
      loop: true,
      fadeIn: fadeIn,
      music: true,
    );
  }

  void stopMusic({double fadeOut = 1}) {
    stopChannel(_musicA, fadeOut: fadeOut);
    stopChannel(_musicB, fadeOut: fadeOut);
  }

  void pause() {
    if (_paused || !isEnabled) {
      return;
    }
    _paused = true;
    for (final ch in _channels.values) {
      if (ch.file != null) {
        _guard(() async => ch.player?.pause());
      }
    }
  }

  void resume() {
    if (!_paused || !isEnabled) {
      return;
    }
    _paused = false;
    for (final ch in _channels.values) {
      if (ch.file != null) {
        _guard(() async => ch.player?.resume());
      }
    }
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _settings.removeListener(_applyGains);
    _fadeTicker?.cancel();
    final pools = List.of(_pools.values);
    final channels = List.of(_channels.values);
    _pools.clear();
    _channels.clear();
    if (!_enabled) {
      return;
    }
    for (final pool in pools) {
      _guard(pool.dispose);
    }
    for (final ch in channels) {
      _guard(() async => ch.player?.dispose());
    }
  }

  /// Volume do canal com o ajuste do jogador (geral x música/efeitos).
  double _gained(_Channel ch) =>
      (ch.volume * (ch.music ? _settings.musicGain : _settings.sfxGain))
          .clamp(0.0, 1.0);

  /// Aplica na hora a mudança feita na tela de configurações.
  void _applyGains() {
    if (!isEnabled) {
      return;
    }
    for (final ch in _channels.values) {
      final player = ch.player;
      if (player != null && ch.file != null) {
        final v = _gained(ch);
        _guard(() => player.setVolume(v));
      }
    }
  }

  void _ensureTicker() {
    if (_fadeTicker?.isActive ?? false) {
      return;
    }
    _fadeTicker = Timer.periodic(_fadeTick, (_) => _tickFades());
  }

  void _tickFades() {
    if (_disposed) {
      _fadeTicker?.cancel();
      return;
    }
    if (_paused) {
      return;
    }
    const dt = 0.08;
    var busy = false;
    for (final ch in _channels.values) {
      final player = ch.player;
      if (player == null || ch.file == null) {
        continue;
      }
      if (ch.volume != ch.target) {
        final step = ch.rate * dt;
        ch.volume = ch.volume < ch.target
            ? (ch.volume + step).clamp(0.0, ch.target)
            : (ch.volume - step).clamp(ch.target, 1.0);
        final v = _gained(ch);
        _guard(() => player.setVolume(v));
      }
      if (ch.volume == ch.target) {
        if (ch.stopAtTarget) {
          ch
            ..file = null
            ..stopAtTarget = false;
          _guard(player.stop);
        }
      } else {
        busy = true;
      }
    }
    if (!busy) {
      _fadeTicker?.cancel();
    }
  }

  Future<void> _guard(Future<void> Function() action) async {
    if (!_enabled) {
      return;
    }
    try {
      await action();
    } on MissingPluginException catch (error) {
      _enabled = false;
      developer.log('áudio desativado: $error', name: 'GameAudio');
    } catch (error) {
      if (!_disposed && _reported.add(error.runtimeType)) {
        developer.log('falha de áudio: $error', name: 'GameAudio');
      }
    }
  }
}

class _Channel {
  AudioPlayer? player;
  String? file;
  bool music = false;
  double volume = 0;
  double target = 0;
  double rate = 0;
  bool stopAtTarget = false;

  Future<AudioPlayer> ensurePlayer(AudioCache cache, AudioContext context) async {
    final existing = player;
    if (existing != null) return existing;
    final created = AudioPlayer()..audioCache = cache;
    await created.setPlayerMode(PlayerMode.mediaPlayer);
    if (!kIsWeb) {
      await created.setAudioContext(context);
    }
    player = created;
    return created;
  }
}
