import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/audio/logica_audio_config.dart';
import 'package:linked_list_first_phase/phases/logica/fx/logica_clips.dart';
import 'package:linked_list_first_phase/phases/logica/logica_assets.dart';

/// Largura e altura lidas do cabeçalho IHDR do PNG.
(int, int) _pngSize(String assetPath) {
  final bytes = File('assets/$assetPath').readAsBytesSync();
  int u32(int at) =>
      bytes[at] << 24 | bytes[at + 1] << 16 | bytes[at + 2] << 8 | bytes[at + 3];
  return (u32(16), u32(20));
}

/// As folhas e os áudios da fase existem com o formato que o código
/// espera — um caminho errado só falharia em silêncio no jogo.
void main() {
  test('todas as folhas da Sentinela têm o mesmo quadro', () {
    for (final sheet in SentinelSheet.values) {
      final (w, h) = _pngSize(sheet.assetPath);
      expect(w, sentinelFrameWidth * sheet.frames, reason: sheet.file);
      expect(h, sentinelFrameHeight, reason: sheet.file);
    }
  });

  test('as folhas de efeito têm os quadros que os clipes leem', () {
    for (final clip in LogicaClip.values) {
      final (w, h) = _pngSize(clip.assetPath);
      expect(w, clip.width * clip.frames, reason: clip.path);
      expect(h, greaterThanOrEqualTo(clip.height * (clip.row + 1)), reason: clip.path);
    }
  });

  test('pontes, placas, cristais, runas e painel têm as medidas do código', () {
    expect(_pngSize(bridgeUpperArt.path), (bridgeUpperArt.width, bridgeUpperArt.height));
    expect(_pngSize(bridgeLowerArt.path), (bridgeLowerArt.width, bridgeLowerArt.height));
    expect(_pngSize(bridgeNumbersAssetPath), (bridgeNumberWidth * 5, bridgeNumberHeight));
    expect(_pngSize(crystalCyanAssetPath), (crystalCyanWidth * 4, crystalCyanHeight));
    expect(_pngSize(crystalOrangeAssetPath), (crystalOrangeWidth * 4, crystalOrangeHeight));
    expect(_pngSize(codeRunesAssetPath), (codeRuneWidth * 3, codeRuneHeight));
    final (pw, ph) = _pngSize(logicaPanelAssetPath);
    expect(pw, greaterThan(logicaPanelBorder * 2));
    expect(ph, greaterThan(logicaPanelBorder * 2));
  });

  test('cenário, vinheta e emblema existem', () {
    for (final path in [
      logicaSkyAssetPath,
      logicaCityAssetPath,
      logicaArchesAssetPath,
      logicaGroundAssetPath,
      logicaSkyAct3AssetPath,
      logicaVignetteAssetPath,
    ]) {
      expect(File('assets/$path').existsSync(), isTrue, reason: path);
    }
    expect(File('assets/achievements/conquista_lg.png').existsSync(), isTrue);
  });

  test('todo áudio da configuração existe no disco', () {
    for (final file in [...lgSfxVoices.keys, ...lgAudioStreams]) {
      expect(File('$logicaAudioPrefix$file').existsSync(), isTrue, reason: file);
    }
  });

  test('as artes originais ficam fora do pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, isNot(contains('assets/phases/logica/source')));
    for (final folder in [
      'boss',
      'platforms',
      'world',
      'effects',
      'ui',
      'background',
      'audio/sfx',
      'audio/music',
    ]) {
      expect(pubspec, contains('- assets/phases/logica/$folder/'), reason: folder);
    }
  });

  test('a conquista está registrada no banco local e no backend', () {
    final local = File(
      'assets/database/migrations/V36__insert_conquista_logica.sql',
    ).readAsStringSync();
    expect(local, contains('assets/achievements/conquista_lg.png'));
    final backend = File(
      '../Backend/fightcodex/src/main/resources/db/migration/V24__insert_conquista_logica.sql',
    );
    // Os dois ignoram a conquista se ela já existir (cada um no seu SQL:
    // SQLite no jogo, Postgres no backend).
    expect(local, contains('INSERT OR IGNORE'));
    final remote = backend.readAsStringSync();
    expect(remote, contains('bbb67014-0e21-4c85-aa1f-1e97c2ca0164'));
    expect(remote, contains('ON CONFLICT (id) DO NOTHING'));
  });
}
