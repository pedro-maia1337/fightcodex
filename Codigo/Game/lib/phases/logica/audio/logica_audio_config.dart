// Arquivos, volumes e vozes simultâneas do áudio da fase de Lógica.
//
// Tudo é gerado por `tools/logica/gen_audio.py` (SFX em WAV, trilha em MP3).

library;

import '../logica_assets.dart';

const String logicaAudioPrefix = 'assets/${logicaAssetRoot}audio/';

/// Uma trilha por ato, no mesmo tom (ré dórico) e andamento crescente,
/// para o crossfade soar como a mesma música ficando mais tensa.
const List<String> lgMusicActs = [
  'music/act1_condicao.mp3',
  'music/act2_repeticao.mp3',
  'music/act3_laco.mp3',
];
const String lgStingerAct = 'music/stinger_act.mp3';
const String lgStingerVictory = 'music/stinger_victory.mp3';
const String lgStingerDefeat = 'music/stinger_defeat.mp3';

/// Ambiente do templo (loop), mais alto depois da luta.
const String lgAmbience = 'sfx/temple_ambience.wav';

const String lgSfxJump = 'sfx/jump.wav';
const String lgSfxDoubleJump = 'sfx/double_jump.wav';
const String lgSfxLand = 'sfx/land.wav';
const String lgSfxDash = 'sfx/dash.wav';
const String lgSfxSwing1 = 'sfx/sword_swing_1.wav';
const String lgSfxSwing2 = 'sfx/sword_swing_2.wav';
const String lgSfxSwordHit = 'sfx/sword_hit.wav';
const String lgSfxDeflect = 'sfx/deflect.wav';
const String lgSfxPlayerHurt = 'sfx/player_hurt.wav';
const String lgSfxAnnounce = 'sfx/announce.wav';
const String lgSfxCrystal = 'sfx/crystal.wav';

/// O código aparece no Terminal (bipe de teclado).
const String lgSfxCode = 'sfx/code_type.wav';

/// O lado do `if` acende.
const String lgSfxReveal = 'sfx/side_reveal.wav';
const String lgSfxHammerWindup = 'sfx/hammer_windup.wav';
const String lgSfxHammerImpact = 'sfx/hammer_impact.wav';

/// O bug do `=` (erro de compilação) e a runa resolvida.
const String lgSfxBug = 'sfx/equals_bug.wav';
const String lgSfxRuneHit = 'sfx/rune_hit.wav';
const String lgSfxRuneSolved = 'sfx/rune_solved.wav';

/// Uma nota por volta do `for`, mais aguda a cada `i`.
const int lgForTicks = 5;
String lgSfxForTick(int i) => 'sfx/for_tick_${i.clamp(0, lgForTicks - 1)}.wav';
const String lgSfxOrbIgnite = 'sfx/orb_ignite.wav';
const String lgSfxOrbExplode = 'sfx/orb_explode.wav';

const String lgSfxWhileWindup = 'sfx/while_windup.wav';
const String lgSfxBoltShot = 'sfx/bolt_shot.wav';
const String lgSfxBoltHit = 'sfx/bolt_hit.wav';
const String lgSfxShieldBreak = 'sfx/shield_break.wav';

/// A janela de contra-ataque abriu.
const String lgSfxExposed = 'sfx/exposed.wav';
const String lgSfxEnrage = 'sfx/enrage.wav';
const String lgSfxDeathCrack = 'sfx/death_crack.wav';
const String lgSfxDeathFinal = 'sfx/death_final.wav';

final Map<String, int> lgSfxVoices = {
  lgSfxJump: 2,
  lgSfxDoubleJump: 2,
  lgSfxLand: 3,
  lgSfxDash: 2,
  lgSfxSwing1: 2,
  lgSfxSwing2: 2,
  lgSfxSwordHit: 3,
  lgSfxDeflect: 2,
  lgSfxPlayerHurt: 2,
  lgSfxAnnounce: 1,
  lgSfxCrystal: 2,
  lgSfxCode: 2,
  lgSfxReveal: 1,
  lgSfxHammerWindup: 1,
  lgSfxHammerImpact: 2,
  lgSfxBug: 1,
  lgSfxRuneHit: 2,
  lgSfxRuneSolved: 1,
  for (var i = 0; i < lgForTicks; i++) lgSfxForTick(i): 1,
  lgSfxOrbIgnite: 3,
  lgSfxOrbExplode: 3,
  lgSfxWhileWindup: 1,
  lgSfxBoltShot: 3,
  lgSfxBoltHit: 2,
  lgSfxShieldBreak: 1,
  lgSfxExposed: 1,
  lgSfxEnrage: 1,
  lgSfxDeathCrack: 2,
  lgSfxDeathFinal: 1,
};

final List<String> lgAudioStreams = [
  ...lgMusicActs,
  lgStingerAct,
  lgStingerVictory,
  lgStingerDefeat,
  lgAmbience,
];

const double lgMusicVolume = 0.5;
const double lgMusicFadeIn = 1.2;
const double lgMusicFadeOut = 0.8;
const double lgStingerVolume = 0.7;
const double lgAmbienceCalm = 0.45;
const double lgAmbienceFight = 0.2;

const double lgVolJump = 0.55;
const double lgVolDoubleJump = 0.55;
const double lgVolLand = 0.45;
const double lgVolDash = 0.6;
const double lgVolSwing = 0.6;
const double lgVolSwordHit = 0.85;
const double lgVolDeflect = 0.6;
const double lgVolPlayerHurt = 0.8;
const double lgVolAnnounce = 0.6;
const double lgVolCrystal = 0.75;
const double lgVolCode = 0.35;
const double lgVolReveal = 0.55;
const double lgVolHammerWindup = 0.6;
const double lgVolHammerImpact = 0.85;
const double lgVolBug = 0.7;
const double lgVolRuneHit = 0.7;
const double lgVolRuneSolved = 0.75;
const double lgVolForTick = 0.6;
const double lgVolOrbIgnite = 0.5;
const double lgVolOrbExplode = 0.75;
const double lgVolWhileWindup = 0.6;
const double lgVolBoltShot = 0.55;
const double lgVolBoltHit = 0.7;
const double lgVolShieldBreak = 0.85;
const double lgVolExposed = 0.7;
const double lgVolEnrage = 0.8;
const double lgVolDeathCrack = 0.6;
const double lgVolDeathFinal = 0.9;
