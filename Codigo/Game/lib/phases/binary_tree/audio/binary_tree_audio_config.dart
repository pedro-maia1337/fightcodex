// Arquivos, volumes e vozes simultâneas do áudio da fase.

library;

import '../binary_tree_assets.dart';

const String binaryTreeAudioPrefix = 'assets/${binaryTreeAssetRoot}audio/';

const List<String> btMusicActs = [
  'music/act1_despertar.mp3',
  'music/act2_furia.mp3',
  'music/act3_colapso.mp3',
];
const String btStingerAct = 'music/stinger_act.mp3';
const String btStingerVictory = 'music/stinger_victory.mp3';
const String btStingerDefeat = 'music/stinger_defeat.mp3';
const String btFireAmbience = 'sfx/fire_ambience.mp3';

const String btSfxJump = 'sfx/jump.mp3';
const String btSfxDoubleJump = 'sfx/double_jump.mp3';
const String btSfxLand = 'sfx/land.mp3';
const String btSfxDash = 'sfx/dash.mp3';
const String btSfxSwing1 = 'sfx/sword_swing_1.mp3';
const String btSfxSwing2 = 'sfx/sword_swing_2.mp3';
const String btSfxSwordHit = 'sfx/sword_hit.mp3';
const String btSfxPlayerHurt = 'sfx/player_hurt.mp3';

const String btSfxStrikeCharge = 'sfx/strike_charge.mp3';
const String btSfxStrikeRelease = 'sfx/strike_release.mp3';
const String btSfxFireball = 'sfx/fireball.mp3';
const String btSfxStrikeImpact = 'sfx/strike_impact.mp3';

const int btTreeLevels = 4;
String btSfxNodeHit(int depth) =>
    'sfx/node_hit_${depth.clamp(0, btTreeLevels - 1)}.mp3';
String btSfxTelegraphPing(int depth) =>
    'sfx/telegraph_ping_${depth.clamp(0, btTreeLevels - 1)}.mp3';

const String btSfxNodeWarning = 'sfx/node_warning.mp3';
const String btSfxNodeIgnite = 'sfx/node_ignite.mp3';
const String btSfxWispSpawn = 'sfx/wisp_spawn.mp3';
const String btSfxWispAim = 'sfx/wisp_aim.mp3';
const String btSfxWispDive = 'sfx/wisp_dive.mp3';
const String btSfxEruptionRumble = 'sfx/eruption_rumble.mp3';
const String btSfxEruptionBurst = 'sfx/eruption_burst.mp3';
const String btSfxAnnounce = 'sfx/announce.mp3';

final Map<String, int> btSfxVoices = {
  btSfxJump: 2,
  btSfxDoubleJump: 2,
  btSfxLand: 3,
  btSfxDash: 2,
  btSfxSwing1: 2,
  btSfxSwing2: 2,
  btSfxSwordHit: 3,
  btSfxPlayerHurt: 2,
  btSfxStrikeCharge: 1,
  btSfxStrikeRelease: 1,
  btSfxFireball: 1,
  btSfxStrikeImpact: 1,
  for (var d = 0; d < btTreeLevels; d++) btSfxNodeHit(d): 1,
  for (var d = 0; d < btTreeLevels; d++) btSfxTelegraphPing(d): 1,
  btSfxNodeWarning: 2,
  btSfxNodeIgnite: 3,
  btSfxWispSpawn: 2,
  btSfxWispAim: 3,
  btSfxWispDive: 3,
  btSfxEruptionRumble: 1,
  btSfxEruptionBurst: 4,
  btSfxAnnounce: 1,
};

const List<String> btAudioStreams = [
  ...btMusicActs,
  btStingerAct,
  btStingerVictory,
  btStingerDefeat,
  btFireAmbience,
];

const double btMusicVolume = 0.38;
const double btMusicFadeIn = 2.0;
const double btMusicFadeOut = 0.8;
const double btStingerVolume = 0.85;

const double btAmbienceBase = 0.10;
const double btAmbienceByIntensity = 0.30;

const double btVolJump = 0.45;
const double btVolDoubleJump = 0.5;
const double btVolLand = 0.4;
const double btVolDash = 0.55;
const double btVolSwing = 0.6;
const double btVolSwordHit = 0.85;
const double btVolPlayerHurt = 0.9;
const double btVolStrikeCharge = 0.75;
const double btVolTelegraphPing = 0.5;
const double btVolStrikeRelease = 0.95;
const double btVolFireball = 0.6;
const double btVolNodeHit = 0.75;
const double btVolStrikeImpact = 1.0;
const double btVolNodeWarning = 0.55;
const double btVolNodeIgnite = 0.7;
const double btVolWispSpawn = 0.6;
const double btVolWispAim = 0.45;
const double btVolWispDive = 0.55;
const double btVolEruptionRumble = 0.8;
const double btVolEruptionBurstNear = 0.7;
const double btVolEruptionBurstFar = 0.35;
const double btVolAnnounce = 0.3;
const double btVolBossHeavy = 0.55;
const double btVolSwordDeflect = 0.3;
const double btVolBossExposed = 0.7;
const double btVolBossBreak = 0.8;
