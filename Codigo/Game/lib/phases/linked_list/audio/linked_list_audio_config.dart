// Arquivos, volumes e vozes simultâneas do áudio da fase do Vagoneiro.
//
// Os efeitos da fase são sintetizados por `tools/linked_list/gen_sfx.py` e
// a trilha por `tools/linked_list/gen_music.py` (rode de novo para
// regenerar). Os sons do player são os mesmos da fase
// binary_tree, referenciados pelo caminho de lá.

library;

import '../linked_list_assets.dart';

/// Prefixo comum: os caminhos abaixo são relativos a `assets/`, porque a
/// fase toca arquivos de duas pastas (os próprios e os do player).
const String linkedListAudioPrefix = 'assets/';

const String _ll = '${linkedListAssetRoot}audio/';
const String _player = 'phases/binary_tree/audio/sfx/';

// --- Trilha -----------------------------------------------------------------

/// Uma faixa por fase do boss (1, 2, 3), compostas e sintetizadas por
/// `tools/linked_list/gen_music.py`: a mesma música (ré menor, o tema do
/// apito) acelerando — caldeira (104 BPM), pressão (120), descarrilho
/// (136) —, então o crossfade entre fases soa como o trem ganhando
/// velocidade. Loops sem emenda, na loudness da trilha da Árvore.
const List<String> llMusicPhases = [
  '${_ll}music/phase1_caldeira.mp3',
  '${_ll}music/phase2_pressao.mp3',
  '${_ll}music/phase3_descarrilho.mp3',
];

const String llStingerPhase = '${_ll}music/stinger_phase.wav';
const String llStingerVictory = '${_ll}music/stinger_victory.wav';
const String llStingerDefeat = '${_ll}music/stinger_defeat.wav';
const String llCaveAmbience = '${_ll}sfx/cave_ambience.wav';

// --- Efeitos da fase ----------------------------------------------------------

const String llSfxWhistle = '${_ll}sfx/whistle.wav';
const String llSfxAim = '${_ll}sfx/aim.wav';
const String llSfxWagonTremor = '${_ll}sfx/wagon_tremor.wav';
const String llSfxChainSnap = '${_ll}sfx/chain_snap.wav';
const String llSfxWagonFall = '${_ll}sfx/wagon_fall.wav';
const String llSfxWagonSpawn = '${_ll}sfx/wagon_spawn.wav';
const String llSfxTrainShove = '${_ll}sfx/train_shove.wav';
const String llSfxBossHit = '${_ll}sfx/boss_hit.wav';
const String llSfxDeflect = '${_ll}sfx/deflect.wav';
const String llSfxBoilerHiss = '${_ll}sfx/boiler_hiss.wav';
const String llSfxLavaSplash = '${_ll}sfx/lava_splash.wav';

// --- Player (compartilhados com binary_tree) ----------------------------------

const String llSfxJump = '${_player}jump.mp3';
const String llSfxDoubleJump = '${_player}double_jump.mp3';
const String llSfxLand = '${_player}land.mp3';
const String llSfxDash = '${_player}dash.mp3';
const String llSfxSwing1 = '${_player}sword_swing_1.mp3';
const String llSfxSwing2 = '${_player}sword_swing_2.mp3';
const String llSfxPlayerHurt = '${_player}player_hurt.mp3';

// --- Volumes ------------------------------------------------------------------

const double llMusicVolume = 0.55;
const double llMusicFadeOut = 1.2;
const double llMusicFadeIn = 1.5;
const double llStingerVolume = 0.8;

/// Ambiente de caverna: sobe um pouco a cada fase do boss.
const double llAmbienceBase = 0.32;
const double llAmbienceByPhase = 0.12;

const double llVolWhistle = 0.75;
const double llVolAim = 0.5;
const double llVolWagonTremor = 0.55;
const double llVolChainSnap = 0.8;
const double llVolWagonFall = 0.6;
const double llVolWagonSpawn = 0.45;
const double llVolTrainShove = 0.9;
const double llVolBossHit = 0.9;
const double llVolDeflect = 0.5;
const double llVolBoilerHiss = 0.6;
const double llVolLavaSplash = 0.8;

/// Brasa da Locomotiva pousando no teto do vagão: o mesmo chiado da lava,
/// bem mais baixo.
const double llVolEmberLand = 0.3;

const double llVolJump = 0.5;
const double llVolDoubleJump = 0.55;
const double llVolLand = 0.5;
const double llVolDash = 0.55;
const double llVolSwing = 0.6;
const double llVolPlayerHurt = 0.8;

/// Vozes simultâneas por efeito (tamanho do `AudioPool`).
final Map<String, int> llSfxVoices = {
  llSfxWhistle: 1,
  llSfxAim: 2,
  llSfxWagonTremor: 2,
  llSfxChainSnap: 3,
  llSfxWagonFall: 3,
  llSfxWagonSpawn: 3,
  llSfxTrainShove: 1,
  llSfxBossHit: 2,
  llSfxDeflect: 2,
  llSfxBoilerHiss: 1,
  llSfxLavaSplash: 1,
  llSfxJump: 2,
  llSfxDoubleJump: 2,
  llSfxLand: 3,
  llSfxDash: 2,
  llSfxSwing1: 2,
  llSfxSwing2: 2,
  llSfxPlayerHurt: 2,
};

const List<String> llAudioStreams = [
  ...llMusicPhases,
  llStingerPhase,
  llStingerVictory,
  llStingerDefeat,
  llCaveAmbience,
];
