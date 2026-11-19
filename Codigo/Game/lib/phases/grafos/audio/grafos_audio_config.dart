// Arquivos, volumes e vozes simultâneas do áudio da fase.
//
// Tudo é gerado por `tools/grafos/gen_audio.py` (SFX em WAV, trilha em MP3).

library;

import '../grafos_assets.dart';

const String grafosAudioPrefix = 'assets/${grafosAssetRoot}audio/';

/// Uma trilha por ato, todas no mesmo tom e andamento crescente, para o
/// crossfade soar como a mesma música ficando mais tensa.
const List<String> grMusicActs = [
  'music/act1_vertices.mp3',
  'music/act2_mao_unica.mp3',
  'music/act3_peso.mp3',
];
const String grStingerAct = 'music/stinger_act.mp3';
const String grStingerVictory = 'music/stinger_victory.mp3';
const String grStingerDefeat = 'music/stinger_defeat.mp3';
const String grWindAmbience = 'sfx/wind_ambience.wav';

const String grSfxJump = 'sfx/jump.wav';
const String grSfxDoubleJump = 'sfx/double_jump.wav';
const String grSfxLand = 'sfx/land.wav';
const String grSfxDash = 'sfx/dash.wav';
const String grSfxSwing1 = 'sfx/sword_swing_1.wav';
const String grSfxSwing2 = 'sfx/sword_swing_2.wav';
const String grSfxSwordHit = 'sfx/sword_hit.wav';
const String grSfxDeflect = 'sfx/deflect.wav';
const String grSfxPlayerHurt = 'sfx/player_hurt.wav';

const String grSfxInkThrow = 'sfx/ink_throw.wav';
const String grSfxInkPop = 'sfx/ink_pop.wav';
const String grSfxMapFreeze = 'sfx/map_freeze.wav';
const String grSfxFound = 'sfx/found.wav';
const String grSfxTeleport = 'sfx/teleport.wav';
const String grSfxEscape = 'sfx/escape.wav';
const String grSfxBossBreak = 'sfx/boss_break.wav';
const String grSfxCritical = 'sfx/critical.wav';
const String grSfxAnnounce = 'sfx/announce.wav';

/// Um "ping" por passo da busca, mais agudo quanto mais fundo o vértice.
const int grSearchPings = 4;
String grSfxSearchPing(int depth) =>
    'sfx/search_ping_${depth.clamp(0, grSearchPings - 1)}.wav';

const String grSfxStainWarning = 'sfx/stain_warning.wav';
const String grSfxStainRain = 'sfx/stain_rain.wav';
const String grSfxGust = 'sfx/gust.wav';
const String grSfxPrompt = 'sfx/anticipate_prompt.wav';
const String grSfxRight = 'sfx/anticipate_right.wav';
const String grSfxWrong = 'sfx/anticipate_wrong.wav';
const String grSfxLightningCharge = 'sfx/lightning_charge.wav';
const String grSfxLightningStrike = 'sfx/lightning_strike.wav';
const String grSfxCrumble = 'sfx/crumble.wav';
const String grSfxStrikeCharge = 'sfx/strike_charge.wav';
const String grSfxGeyser = 'sfx/geyser.wav';
const String grSfxDiveDash = 'sfx/dive_dash.wav';
const String grSfxShock = 'sfx/shock.wav';
const String grSfxEdgeCut = 'sfx/edge_cut.wav';
const String grSfxGo = 'sfx/go.wav';
const String grSfxShardFire = 'sfx/shard_fire.wav';
const String grSfxBombWhistle = 'sfx/bomb_whistle.wav';
const String grSfxRouteStep = 'sfx/route_step.wav';
const String grSfxRecalc = 'sfx/recalc.wav';

final Map<String, int> grSfxVoices = {
  grSfxJump: 2,
  grSfxDoubleJump: 2,
  grSfxLand: 3,
  grSfxDash: 2,
  grSfxSwing1: 2,
  grSfxSwing2: 2,
  grSfxSwordHit: 3,
  grSfxDeflect: 2,
  grSfxPlayerHurt: 2,
  grSfxInkThrow: 3,
  grSfxInkPop: 3,
  grSfxMapFreeze: 1,
  grSfxFound: 1,
  grSfxTeleport: 2,
  grSfxEscape: 1,
  grSfxBossBreak: 1,
  grSfxCritical: 2,
  grSfxAnnounce: 1,
  for (var d = 0; d < grSearchPings; d++) grSfxSearchPing(d): 2,
  grSfxStainWarning: 1,
  grSfxStainRain: 1,
  grSfxGust: 2,
  grSfxPrompt: 1,
  grSfxRight: 1,
  grSfxWrong: 1,
  grSfxLightningCharge: 2,
  grSfxLightningStrike: 2,
  grSfxCrumble: 2,
  grSfxStrikeCharge: 1,
  grSfxGeyser: 4,
  grSfxDiveDash: 2,
  grSfxShock: 1,
  grSfxEdgeCut: 1,
  grSfxGo: 1,
  grSfxShardFire: 4,
  grSfxBombWhistle: 4,
  grSfxRouteStep: 2,
  grSfxRecalc: 1,
};

const List<String> grAudioStreams = [
  ...grMusicActs,
  grStingerAct,
  grStingerVictory,
  grStingerDefeat,
  grWindAmbience,
];

const double grMusicVolume = 0.36;
const double grMusicFadeIn = 2.0;
const double grMusicFadeOut = 0.8;
const double grStingerVolume = 0.8;

/// O vento de fundo cresce a cada ato (no Ato II ele é mecânica).
const List<double> grWindByAct = [0.12, 0.3, 0.22];

const double grVolJump = 0.45;
const double grVolDoubleJump = 0.5;
const double grVolLand = 0.4;
const double grVolDash = 0.55;
const double grVolSwing = 0.6;
const double grVolSwordHit = 0.85;
const double grVolDeflect = 0.5;
const double grVolPlayerHurt = 0.9;
const double grVolInkThrow = 0.45;
const double grVolInkPop = 0.55;
const double grVolMapFreeze = 0.7;
const double grVolFound = 0.85;
const double grVolTeleport = 0.5;
const double grVolEscape = 0.7;
const double grVolBossBreak = 0.85;
const double grVolCritical = 0.8;
const double grVolAnnounce = 0.3;
const double grVolSearchPing = 0.45;
const double grVolStainWarning = 0.6;
const double grVolStainRain = 0.7;
const double grVolGust = 0.7;
const double grVolPrompt = 0.6;
const double grVolRight = 0.75;
const double grVolWrong = 0.55;
const double grVolLightningCharge = 0.55;
const double grVolLightningStrike = 0.9;
const double grVolCrumble = 0.7;
const double grVolStrikeCharge = 0.75;
const double grVolGeyser = 0.6;
const double grVolDiveDash = 0.6;
const double grVolShock = 0.9;
const double grVolEdgeCut = 0.75;
const double grVolGo = 0.7;
const double grVolShardFire = 0.45;
const double grVolBombWhistle = 0.5;
const double grVolRouteStep = 0.55;
const double grVolRecalc = 0.55;
