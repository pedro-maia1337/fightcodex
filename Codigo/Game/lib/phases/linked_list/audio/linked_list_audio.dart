// Trilha e efeitos da fase do Vagoneiro: um método por acontecimento do jogo.

import '../../../shared/audio/game_audio.dart';
import '../../../shared/player/player.dart';
import '../boss/boss_combat.dart';
import 'linked_list_audio_config.dart';

class LinkedListAudio {
  LinkedListAudio({GameAudio? audio})
    : _audio = audio ?? GameAudio(prefix: linkedListAudioPrefix);

  final GameAudio _audio;

  static const String _stinger = 'stinger';
  static const String _ambience = 'ambience';
  static const Duration _sameFrame = Duration(milliseconds: 90);

  Future<void> load() =>
      _audio.load(sfx: llSfxVoices, streams: llAudioStreams);

  /// Começa o ambiente de caverna e a música da fase 1 (se existir).
  void start() {
    _setAmbience(llAmbienceBase);
    _playMusicFor(BossPhase.fase1);
  }

  // --- Player -----------------------------------------------------------------

  void jump({required bool air}) => air
      ? _audio.play(llSfxDoubleJump, volume: llVolDoubleJump)
      : _audio.play(llSfxJump, volume: llVolJump);

  void land(double impactSpeed) {
    final k = (impactSpeed / playerJumpVelocity.abs()).clamp(0.3, 1.0);
    _audio.play(llSfxLand, volume: llVolLand * k, minGap: _sameFrame);
  }

  void dash() => _audio.play(llSfxDash, volume: llVolDash);

  void swing(SwordSwing swing) => _audio.play(
    swing == SwordSwing.first ? llSfxSwing1 : llSfxSwing2,
    volume: llVolSwing,
  );

  void playerHurt() => _audio.play(
    llSfxPlayerHurt,
    volume: llVolPlayerHurt,
    minGap: _sameFrame,
  );

  void lavaSplash() => _audio.play(
    llSfxLavaSplash,
    volume: llVolLavaSplash,
    minGap: _sameFrame,
  );

  // --- Boss e lista -------------------------------------------------------------

  /// RemoverNo: o boss escolheu o nó.
  void aim() => _audio.play(llSfxAim, volume: llVolAim, minGap: _sameFrame);

  /// InserirNo: o apito que anuncia o empurrão.
  void whistle() => _audio.play(llSfxWhistle, volume: llVolWhistle);

  void trainShove() => _audio.play(llSfxTrainShove, volume: llVolTrainShove);

  void wagonTremor() => _audio.play(
    llSfxWagonTremor,
    volume: llVolWagonTremor,
    minGap: _sameFrame,
  );

  /// O elo rompe e o vagão despenca — os dois sons saem juntos; o de queda
  /// já traz o próprio atraso até o impacto lá embaixo.
  void wagonFalls() {
    _audio
      ..play(llSfxChainSnap, volume: llVolChainSnap, minGap: _sameFrame)
      ..play(llSfxWagonFall, volume: llVolWagonFall, minGap: _sameFrame);
  }

  void wagonSpawn() => _audio.play(
    llSfxWagonSpawn,
    volume: llVolWagonSpawn,
    minGap: _sameFrame,
  );

  /// Brasa da Locomotiva chiando no teto de um vagão.
  void emberLand() => _audio.play(
    llSfxLavaSplash,
    volume: llVolEmberLand,
    minGap: _sameFrame,
  );

  void bossHit() =>
      _audio.play(llSfxBossHit, volume: llVolBossHit, minGap: _sameFrame);

  void deflect() =>
      _audio.play(llSfxDeflect, volume: llVolDeflect, minGap: _sameFrame);

  /// A caldeira superaquece: janela `exposed` aberta.
  void bossExposed() => _audio.play(
    llSfxBoilerHiss,
    volume: llVolBoilerHiss,
    minGap: const Duration(milliseconds: 600),
  );

  // --- Fluxo da luta ------------------------------------------------------------

  void phase(BossPhase phase) {
    _audio.playChannel(
      _stinger,
      llStingerPhase,
      volume: llStingerVolume,
      music: true,
    );
    _playMusicFor(phase);
    _setAmbience(llAmbienceBase + llAmbienceByPhase * phase.index);
  }

  void victory() {
    _audio
      ..stopMusic(fadeOut: 1.0)
      ..playChannel(
        _stinger,
        llStingerVictory,
        volume: llStingerVolume,
        music: true,
      )
      ..stopChannel(_ambience, fadeOut: 3.0);
  }

  /// O player ficou sem HP: a luta reinicia logo depois, então a trilha
  /// volta para a fase 1 em vez de parar.
  void defeat() {
    _audio.playChannel(
      _stinger,
      llStingerDefeat,
      volume: llStingerVolume,
      music: true,
    );
    _playMusicFor(BossPhase.fase1);
    _setAmbience(llAmbienceBase);
  }

  void pause() => _audio.pause();

  void resume() => _audio.resume();

  void dispose() => _audio.dispose();

  void _playMusicFor(BossPhase phase) {
    if (llMusicPhases.isEmpty) {
      return;
    }
    _audio.crossfadeMusic(
      llMusicPhases[phase.index.clamp(0, llMusicPhases.length - 1)],
      volume: llMusicVolume,
      fadeOut: llMusicFadeOut,
      fadeIn: llMusicFadeIn,
    );
  }

  void _setAmbience(double volume) {
    if (_audio.isChannelPlaying(_ambience, llCaveAmbience)) {
      _audio.fadeChannel(_ambience, volume: volume, seconds: 1.5);
    } else {
      _audio.playChannel(
        _ambience,
        llCaveAmbience,
        volume: volume,
        loop: true,
        fadeIn: 1.5,
      );
    }
  }
}
