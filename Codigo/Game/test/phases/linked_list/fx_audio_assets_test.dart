import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/linked_list/audio/linked_list_audio_config.dart';
import 'package:linked_list_first_phase/phases/linked_list/boss/boss_combat.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/linked_list_effects.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/list_plaques.dart';

/// Largura e altura lidas do cabeçalho IHDR do PNG.
(int, int) _pngSize(String assetPath) {
  final bytes = File('assets/$assetPath').readAsBytesSync();
  int u32(int at) =>
      bytes[at] << 24 | bytes[at + 1] << 16 | bytes[at + 2] << 8 | bytes[at + 3];
  return (u32(16), u32(20));
}

/// Os áudios e spritesheets novos da fase existem no disco com o formato
/// que o código espera — um caminho errado aqui só falharia em silêncio no
/// jogo (o `GameAudio` engole erro de carregamento).
void main() {
  test('every linked_list sound referenced by the config exists', () {
    for (final path in [...llSfxVoices.keys, ...llAudioStreams]) {
      expect(
        File('$linkedListAudioPrefix$path').existsSync(),
        isTrue,
        reason: path,
      );
    }
  });

  test('the fight has one music loop per boss phase', () {
    expect(llMusicPhases, hasLength(BossPhase.values.length));
    for (final path in llMusicPhases) {
      expect(llAudioStreams, contains(path), reason: 'preloaded as a stream');
      expect(path, endsWith('.mp3'));
    }
  });

  test('effect sheets are 6 square frames in one row', () {
    for (final path in [
      fxLavaSplashAssetPath,
      fxChainShatterAssetPath,
      fxWhistleRingAssetPath,
      fxImpactStarAssetPath,
      fxSteamPuffAssetPath,
    ]) {
      final (width, height) = _pngSize(path);
      expect(width, height * 6, reason: path);
    }
  });

  // Saídas de tools/linked_list/process_new_assets.py: as tiras do boss
  // seguem a grade de 300px do sprite.png, e as duas docas dividem o
  // mesmo canvas para a troca normal/superaquecida não deslocar nada.
  test('processed new assets keep the grids the code relies on', () {
    const root = 'phases/linked_list/';
    expect(_pngSize('${root}boss/derrota.png'), (1800, 300));
    expect(_pngSize('${root}boss/provocacao.png'), (1200, 300));
    expect(
      _pngSize('${root}boss/doca-v2.png'),
      _pngSize('${root}boss/doca-v2-heated.png'),
    );
    final (chainsWidth, chainsHeight) =
        _pngSize('${root}wagons/spritesheets/chains-v2.png');
    expect(chainsWidth, chainsHeight * 2); // grade 4x2 de células quadradas
    final (_, lavaHeight) = _pngSize('${root}effects/lava-floor.png');
    expect(lavaHeight % 6, 0); // 6 quadros iguais empilhados
  });

  test('list plaques sheet holds two 64x40 plaques', () {
    final (width, height) = _pngSize(listPlaquesAssetPath);
    expect(width, 128);
    expect(height, 40);
  });
}
