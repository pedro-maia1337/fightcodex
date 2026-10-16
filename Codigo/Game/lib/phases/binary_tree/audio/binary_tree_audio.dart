// Trilha e efeitos da fase: um método por acontecimento do jogo.

import '../../../shared/audio/game_audio.dart';
import '../../../shared/player/player.dart';
import '../fury/fury_config.dart';
import 'binary_tree_audio_config.dart';

class BinaryTreeAudio {
  BinaryTreeAudio({GameAudio? audio})
    : _audio = audio ?? GameAudio(prefix: binaryTreeAudioPrefix);

  final GameAudio _audio;

  static const String _stinger = 'stinger';
  static const String _ambience = 'ambience';
  static const Duration _sameFrame = Duration(milliseconds: 90);

  Future<void> load() => _audio.load(sfx: btSfxVoices, streams: btAudioStreams);

  void jump({required bool air}) => air
      ? _audio.play(btSfxDoubleJump, volume: btVolDoubleJump)
      : _audio.play(btSfxJump, volume: btVolJump);

  void land(double impactSpeed) {
    final k = (impactSpeed / playerJumpVelocity.abs()).clamp(0.3, 1.0);
    _audio.play(btSfxLand, volume: btVolLand * k, minGap: _sameFrame);
  }

  void dash() => _audio.play(btSfxDash, volume: btVolDash);

  void swing(SwordSwing swing) => _audio.play(
    swing == SwordSwing.first ? btSfxSwing1 : btSfxSwing2,
    volume: btVolSwing,
  );

  void swordHit() =>
      _audio.play(btSfxSwordHit, volume: btVolSwordHit, minGap: _sameFrame);

  void bossHit({required bool heavy}) {
    swordHit();
    if (heavy) {
      _audio.play(
        btSfxNodeHit(btTreeLevels - 1),
        volume: btVolBossHeavy,
        minGap: _sameFrame,
      );
    }
  }

  void swordDeflect() => _audio.play(
    btSfxSwordHit,
    volume: btVolSwordDeflect,
    minGap: _sameFrame,
  );

  void bossExposed() =>
      _audio.play(btSfxTelegraphPing(0), volume: btVolBossExposed);

  void bossBreak() =>
      _audio.play(btSfxStrikeImpact, volume: btVolBossBreak);

  void playerHurt() =>
      _audio.play(btSfxPlayerHurt, volume: btVolPlayerHurt, minGap: _sameFrame);

  void strikeCharge() =>
      _audio.play(btSfxStrikeCharge, volume: btVolStrikeCharge);

  void strikeReveal(int depth) =>
      _audio.play(btSfxTelegraphPing(depth), volume: btVolTelegraphPing);

  void strikeRelease() {
    _audio
      ..play(btSfxStrikeRelease, volume: btVolStrikeRelease)
      ..play(btSfxFireball, volume: btVolFireball);
  }

  void strikeNode(int depth) =>
      _audio.play(btSfxNodeHit(depth), volume: btVolNodeHit);

  void strikeImpact() =>
      _audio.play(btSfxStrikeImpact, volume: btVolStrikeImpact);

  void act(int index) {
    _audio.playChannel(
      _stinger,
      btStingerAct,
      volume: btStingerVolume,
      music: true,
    );
    _audio.crossfadeMusic(
      btMusicActs[index.clamp(0, btMusicActs.length - 1)],
      volume: btMusicVolume,
      fadeOut: btMusicFadeOut,
      fadeIn: btMusicFadeIn,
    );
    final intensity = index / (furyActs.length - 1);
    _setAmbience(btAmbienceBase + btAmbienceByIntensity * intensity);
  }

  void announce() =>
      _audio.play(btSfxAnnounce, volume: btVolAnnounce, minGap: _sameFrame);

  void nodeWarning() => _audio.play(
    btSfxNodeWarning,
    volume: btVolNodeWarning,
    minGap: _sameFrame,
  );

  void nodeIgnite() =>
      _audio.play(btSfxNodeIgnite, volume: btVolNodeIgnite, minGap: _sameFrame);

  void wispSpawn() => _audio.play(btSfxWispSpawn, volume: btVolWispSpawn);

  void wispAim() =>
      _audio.play(btSfxWispAim, volume: btVolWispAim, minGap: _sameFrame);

  void wispDive() =>
      _audio.play(btSfxWispDive, volume: btVolWispDive, minGap: _sameFrame);

  void eruptionRumble() =>
      _audio.play(btSfxEruptionRumble, volume: btVolEruptionRumble);

  void eruptionBurst({required bool near}) => _audio.play(
    btSfxEruptionBurst,
    volume: near ? btVolEruptionBurstNear : btVolEruptionBurstFar,
  );

  void defeat() {
    _audio
      ..stopMusic(fadeOut: 0.4)
      ..playChannel(
        _stinger,
        btStingerDefeat,
        volume: btStingerVolume,
        music: true,
      );
    _setAmbience(btAmbienceBase * 0.5);
  }

  void victory() {
    _audio
      ..stopMusic(fadeOut: 1.0)
      ..playChannel(
        _stinger,
        btStingerVictory,
        volume: btStingerVolume,
        music: true,
      )
      ..stopChannel(_ambience, fadeOut: 3.0);
  }

  void pause() => _audio.pause();

  void resume() => _audio.resume();

  void dispose() => _audio.dispose();

  void _setAmbience(double volume) {
    if (_audio.isChannelPlaying(_ambience, btFireAmbience)) {
      _audio.fadeChannel(_ambience, volume: volume, seconds: 1.5);
    } else {
      _audio.playChannel(
        _ambience,
        btFireAmbience,
        volume: volume,
        loop: true,
        fadeIn: 1.5,
      );
    }
  }
}
