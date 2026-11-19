// Trilha e efeitos da fase: um método por acontecimento do jogo.

import '../../../shared/audio/game_audio.dart';
import '../../../shared/player/player.dart';
import 'grafos_audio_config.dart';

class GrafosAudio {
  GrafosAudio({GameAudio? audio})
    : _audio = audio ?? GameAudio(prefix: grafosAudioPrefix);

  final GameAudio _audio;

  static const String _stinger = 'stinger';
  static const String _ambience = 'ambience';
  static const Duration _sameFrame = Duration(milliseconds: 90);

  Future<void> load() => _audio.load(sfx: grSfxVoices, streams: grAudioStreams);

  // Player ------------------------------------------------------------------

  void jump({required bool air}) => air
      ? _audio.play(grSfxDoubleJump, volume: grVolDoubleJump)
      : _audio.play(grSfxJump, volume: grVolJump);

  void land(double impactSpeed) {
    final k = (impactSpeed / playerJumpVelocity.abs()).clamp(0.3, 1.0);
    _audio.play(grSfxLand, volume: grVolLand * k, minGap: _sameFrame);
  }

  void dash() => _audio.play(grSfxDash, volume: grVolDash);

  void swing(SwordSwing swing) => _audio.play(
    swing == SwordSwing.first ? grSfxSwing1 : grSfxSwing2,
    volume: grVolSwing,
  );

  void playerHurt() =>
      _audio.play(grSfxPlayerHurt, volume: grVolPlayerHurt, minGap: _sameFrame);

  // Combate -----------------------------------------------------------------

  void bossHit({required bool critical}) {
    _audio.play(grSfxSwordHit, volume: grVolSwordHit, minGap: _sameFrame);
    if (critical) _audio.play(grSfxCritical, volume: grVolCritical);
  }

  void deflect() =>
      _audio.play(grSfxDeflect, volume: grVolDeflect, minGap: _sameFrame);

  void bossBreak() => _audio.play(grSfxBossBreak, volume: grVolBossBreak);

  void inkThrow() =>
      _audio.play(grSfxInkThrow, volume: grVolInkThrow, minGap: _sameFrame);

  void inkPop() =>
      _audio.play(grSfxInkPop, volume: grVolInkPop, minGap: _sameFrame);

  // A busca -----------------------------------------------------------------

  void mapFreeze() => _audio.play(grSfxMapFreeze, volume: grVolMapFreeze);

  void searchStep(int depth) => _audio.play(
    grSfxSearchPing(depth),
    volume: grVolSearchPing,
    minGap: _sameFrame,
  );

  void found() => _audio.play(grSfxFound, volume: grVolFound);

  void teleport() =>
      _audio.play(grSfxTeleport, volume: grVolTeleport, minGap: _sameFrame);

  void escape() => _audio.play(grSfxEscape, volume: grVolEscape);

  void announce() =>
      _audio.play(grSfxAnnounce, volume: grVolAnnounce, minGap: _sameFrame);

  void prompt() => _audio.play(grSfxPrompt, volume: grVolPrompt);

  void anticipated({required bool right}) => right
      ? _audio.play(grSfxRight, volume: grVolRight)
      : _audio.play(grSfxWrong, volume: grVolWrong);

  // Perigos -----------------------------------------------------------------

  void stainWarning() =>
      _audio.play(grSfxStainWarning, volume: grVolStainWarning);

  void stainRain() => _audio.play(grSfxStainRain, volume: grVolStainRain);

  void gust() => _audio.play(grSfxGust, volume: grVolGust, minGap: _sameFrame);

  void lightningCharge() => _audio.play(
    grSfxLightningCharge,
    volume: grVolLightningCharge,
    minGap: _sameFrame,
  );

  void lightningStrike() => _audio.play(
    grSfxLightningStrike,
    volume: grVolLightningStrike,
    minGap: _sameFrame,
  );

  void crumble() =>
      _audio.play(grSfxCrumble, volume: grVolCrumble, minGap: _sameFrame);

  // Golpes -----------------------------------------------------------------

  void strikeCharge() =>
      _audio.play(grSfxStrikeCharge, volume: grVolStrikeCharge);

  void geyser() =>
      _audio.play(grSfxGeyser, volume: grVolGeyser, minGap: _sameFrame);

  void diveDash() =>
      _audio.play(grSfxDiveDash, volume: grVolDiveDash, minGap: _sameFrame);

  void shock() => _audio.play(grSfxShock, volume: grVolShock);

  void edgeCut() => _audio.play(grSfxEdgeCut, volume: grVolEdgeCut);

  void go() => _audio.play(grSfxGo, volume: grVolGo);

  /// Espada aparando o mergulho: o choque do crítico com o eco da
  /// deflexão.
  void parry() {
    _audio
      ..play(grSfxCritical, volume: grVolCritical)
      ..play(grSfxDeflect, volume: grVolDeflect);
  }

  /// Estilhaço de tinta disparado.
  void shardFire() =>
      _audio.play(grSfxShardFire, volume: grVolShardFire, minGap: _sameFrame);

  /// Bomba de tempestade lançada (o assobio dura a queda).
  void bombWhistle() => _audio.play(
    grSfxBombWhistle,
    volume: grVolBombWhistle,
    minGap: _sameFrame,
  );

  /// Perseguição: pisou na próxima ilha da rota, ou saiu dela e a rota
  /// foi refeita.
  void routeStep() =>
      _audio.play(grSfxRouteStep, volume: grVolRouteStep, minGap: _sameFrame);

  void recalc() => _audio.play(grSfxRecalc, volume: grVolRecalc);

  // Trilha ------------------------------------------------------------------

  void act(int index) {
    _audio.playChannel(
      _stinger,
      grStingerAct,
      volume: grStingerVolume,
      music: true,
    );
    _audio.crossfadeMusic(
      grMusicActs[index.clamp(0, grMusicActs.length - 1)],
      volume: grMusicVolume,
      fadeOut: grMusicFadeOut,
      fadeIn: grMusicFadeIn,
    );
    _setAmbience(grWindByAct[index.clamp(0, grWindByAct.length - 1)]);
  }

  void defeat() {
    _audio
      ..stopMusic(fadeOut: 0.4)
      ..playChannel(
        _stinger,
        grStingerDefeat,
        volume: grStingerVolume,
        music: true,
      );
    _setAmbience(grWindByAct.first * 0.5);
  }

  void victory() {
    _audio
      ..stopMusic(fadeOut: 1.0)
      ..playChannel(
        _stinger,
        grStingerVictory,
        volume: grStingerVolume,
        music: true,
      )
      ..stopChannel(_ambience, fadeOut: 3.0);
  }

  void pause() => _audio.pause();

  void resume() => _audio.resume();

  void dispose() => _audio.dispose();

  void _setAmbience(double volume) {
    if (_audio.isChannelPlaying(_ambience, grWindAmbience)) {
      _audio.fadeChannel(_ambience, volume: volume, seconds: 1.5);
    } else {
      _audio.playChannel(
        _ambience,
        grWindAmbience,
        volume: volume,
        loop: true,
        fadeIn: 1.5,
      );
    }
  }
}
