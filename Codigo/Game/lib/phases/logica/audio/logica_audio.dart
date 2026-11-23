// Trilha e efeitos da fase de Lógica: um método por acontecimento do jogo.

import '../../../shared/audio/game_audio.dart';
import '../../../shared/player/player.dart';
import 'logica_audio_config.dart';

class LogicaAudio {
  LogicaAudio({GameAudio? audio})
    : _audio = audio ?? GameAudio(prefix: logicaAudioPrefix);

  final GameAudio _audio;

  static const String _stinger = 'stinger';
  static const String _ambience = 'ambience';
  static const Duration _sameFrame = Duration(milliseconds: 90);

  Future<void> load() => _audio.load(sfx: lgSfxVoices, streams: lgAudioStreams);

  // Player ------------------------------------------------------------------

  void jump({required bool air}) => air
      ? _audio.play(lgSfxDoubleJump, volume: lgVolDoubleJump)
      : _audio.play(lgSfxJump, volume: lgVolJump);

  void land(double impactSpeed) {
    final k = (impactSpeed / playerJumpVelocity.abs()).clamp(0.3, 1.0);
    _audio.play(lgSfxLand, volume: lgVolLand * k, minGap: _sameFrame);
  }

  void dash() => _audio.play(lgSfxDash, volume: lgVolDash);

  void swing(SwordSwing swing) => _audio.play(
    swing == SwordSwing.first ? lgSfxSwing1 : lgSfxSwing2,
    volume: lgVolSwing,
  );

  void playerHurt() =>
      _audio.play(lgSfxPlayerHurt, volume: lgVolPlayerHurt, minGap: _sameFrame);

  // Combate -----------------------------------------------------------------

  void bossHit() =>
      _audio.play(lgSfxSwordHit, volume: lgVolSwordHit, minGap: _sameFrame);

  void deflect() =>
      _audio.play(lgSfxDeflect, volume: lgVolDeflect, minGap: _sameFrame);

  void exposed() => _audio.play(lgSfxExposed, volume: lgVolExposed);

  void announce() =>
      _audio.play(lgSfxAnnounce, volume: lgVolAnnounce, minGap: _sameFrame);

  void crystal() => _audio.play(lgSfxCrystal, volume: lgVolCrystal);

  void code() => _audio.play(lgSfxCode, volume: lgVolCode, minGap: _sameFrame);

  // if/else -----------------------------------------------------------------

  void reveal() => _audio.play(lgSfxReveal, volume: lgVolReveal);

  void hammerWindup() =>
      _audio.play(lgSfxHammerWindup, volume: lgVolHammerWindup);

  void hammerImpact() => _audio.play(
    lgSfxHammerImpact,
    volume: lgVolHammerImpact,
    minGap: _sameFrame,
  );

  void bug() => _audio.play(lgSfxBug, volume: lgVolBug);

  void runeHit() =>
      _audio.play(lgSfxRuneHit, volume: lgVolRuneHit, minGap: _sameFrame);

  void runeSolved() => _audio.play(lgSfxRuneSolved, volume: lgVolRuneSolved);

  // for ---------------------------------------------------------------------

  void forTick(int i) => _audio.play(lgSfxForTick(i), volume: lgVolForTick);

  void orbIgnite() =>
      _audio.play(lgSfxOrbIgnite, volume: lgVolOrbIgnite, minGap: _sameFrame);

  void orbExplode() =>
      _audio.play(lgSfxOrbExplode, volume: lgVolOrbExplode, minGap: _sameFrame);

  // while -------------------------------------------------------------------

  void whileWindup() => _audio.play(lgSfxWhileWindup, volume: lgVolWhileWindup);

  void boltShot() =>
      _audio.play(lgSfxBoltShot, volume: lgVolBoltShot, minGap: _sameFrame);

  void boltHit() =>
      _audio.play(lgSfxBoltHit, volume: lgVolBoltHit, minGap: _sameFrame);

  void shieldBreak() =>
      _audio.play(lgSfxShieldBreak, volume: lgVolShieldBreak);

  // Atos, derrota e vitória ---------------------------------------------------

  void enrage() => _audio.play(lgSfxEnrage, volume: lgVolEnrage);

  void deathCrack() =>
      _audio.play(lgSfxDeathCrack, volume: lgVolDeathCrack, minGap: _sameFrame);

  void deathFinal() => _audio.play(lgSfxDeathFinal, volume: lgVolDeathFinal);

  void act(int index) {
    _audio.playChannel(
      _stinger,
      lgStingerAct,
      volume: lgStingerVolume,
      music: true,
    );
    _audio.crossfadeMusic(
      lgMusicActs[index.clamp(0, lgMusicActs.length - 1)],
      volume: lgMusicVolume,
      fadeOut: lgMusicFadeOut,
      fadeIn: lgMusicFadeIn,
    );
    _setAmbience(lgAmbienceFight);
  }

  void defeat() {
    _audio
      ..stopMusic(fadeOut: 0.4)
      ..playChannel(
        _stinger,
        lgStingerDefeat,
        volume: lgStingerVolume,
        music: true,
      );
  }

  void victory() {
    _audio
      ..stopMusic(fadeOut: 1.0)
      ..playChannel(
        _stinger,
        lgStingerVictory,
        volume: lgStingerVolume,
        music: true,
      );
    _setAmbience(lgAmbienceCalm);
  }

  void pause() => _audio.pause();

  void resume() => _audio.resume();

  void dispose() => _audio.dispose();

  void _setAmbience(double volume) {
    if (_audio.isChannelPlaying(_ambience, lgAmbience)) {
      _audio.fadeChannel(_ambience, volume: volume, seconds: 1.5);
    } else {
      _audio.playChannel(
        _ambience,
        lgAmbience,
        volume: volume,
        loop: true,
        fadeIn: 1.5,
      );
    }
  }
}
