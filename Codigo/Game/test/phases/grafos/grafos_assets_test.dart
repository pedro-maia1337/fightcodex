import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/grafos/audio/grafos_audio_config.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_acts.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_boss.dart';
import 'package:linked_list_first_phase/phases/grafos/fx/grafos_clips.dart';
import 'package:linked_list_first_phase/phases/grafos/grafos_assets.dart';

/// Largura e altura lidas do cabeçalho IHDR do PNG.
(int, int) _pngSize(String assetPath) {
  final bytes = File('assets/$assetPath').readAsBytesSync();
  int u32(int at) =>
      bytes[at] << 24 | bytes[at + 1] << 16 | bytes[at + 2] << 8 | bytes[at + 3];
  return (u32(16), u32(20));
}

/// Os áudios, a vinheta e as folhas de efeito da fase existem no disco com
/// o formato que o código espera — um caminho errado aqui só falharia em
/// silêncio no jogo (o `GameAudio` engole erro de carregamento).
void main() {
  test('effect sheets hold their frames in one row', () {
    for (final clip in GrafosClip.values) {
      final (w, h) = _pngSize(clip.assetPath);
      expect(w, clip.width * clip.frames, reason: clip.path);
      expect(h, clip.height, reason: clip.path);
    }
  });

  test('the hunt boss sheets hold 4 frames of the size the code expects', () {
    for (final (path, sheet) in [
      (grafosBossWarpAssetPath, cartographerWarpSheet),
      (grafosBossSlashAssetPath, cartographerSlashSheet),
      (grafosBossCastAssetPath, cartographerCastSheet),
      (grafosBossDazedAssetPath, cartographerDazedSheet),
    ]) {
      final (w, h) = _pngSize(path);
      expect(w, sheet.width * 4, reason: path);
      expect(h, sheet.height, reason: path);
      expect(sheet.baseRow, lessThanOrEqualTo(sheet.height), reason: path);
    }
  });

  test('every grafos sound referenced by the config exists', () {
    for (final path in [...grSfxVoices.keys, ...grAudioStreams]) {
      expect(
        File('$grafosAudioPrefix$path').existsSync(),
        isTrue,
        reason: path,
      );
    }
  });

  test('the fight has one music loop per act', () {
    expect(grMusicActs, hasLength(cartographerActs.length));
    expect(grWindByAct, hasLength(cartographerActs.length));
    for (final path in grMusicActs) {
      expect(grAudioStreams, contains(path), reason: 'preloaded as a stream');
      expect(path, endsWith('.mp3'));
    }
  });

  test('the vignette exists', () {
    expect(File('assets/$grafosVignetteAssetPath').existsSync(), isTrue);
  });

  test('the last act ends the fight at zero life', () {
    expect(cartographerActs.last.hpFloor, 0);
    for (var i = 1; i < cartographerActs.length; i++) {
      expect(
        cartographerActs[i].hpFloor,
        lessThan(cartographerActs[i - 1].hpFloor),
      );
    }
  });
}
