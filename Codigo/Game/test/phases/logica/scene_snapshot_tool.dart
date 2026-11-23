import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/boss/sentinel_acts.dart';
import 'package:linked_list_first_phase/phases/logica/boss/sentinel_director.dart';
import 'package:linked_list_first_phase/phases/logica/logica_game.dart';
import 'package:linked_list_first_phase/phases/logica/world/bridge_arena.dart';

/// Renderiza um quadro da fase de Lógica num PNG, para revisar o visual sem
/// abrir janela (mesmo caminho de render do jogo). Não confere nada.
///
///   flutter test test/phases/logica/scene_snapshot_tool.dart
///     `--dart-define=SNAPSHOT_OUT=saida.png`
///
/// Opções:
///  * `SNAPSHOT_ACT=0|1|2`: leva a luta até esse ato;
///  * `SNAPSHOT_ATTACK=ifElse|forLoop|whileCrystal|whileCounter|fury`: o
///    próximo ataque;
///  * `SNAPSHOT_FRAMES=<n>`: quadros (60/s) depois do começo do ataque;
///  * `SNAPSHOT_OPENING=true`: a vinheta de abertura (sem pular o cartão);
///  * `SNAPSHOT_REFUGE=1|2`: o refúgio onde o jogador fica.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outPath = String.fromEnvironment('SNAPSHOT_OUT');
  const act = int.fromEnvironment('SNAPSHOT_ACT');
  const attack = String.fromEnvironment('SNAPSHOT_ATTACK');
  const frames = int.fromEnvironment('SNAPSHOT_FRAMES', defaultValue: 60);
  const opening = bool.fromEnvironment('SNAPSHOT_OPENING');
  const refuge = int.fromEnvironment('SNAPSHOT_REFUGE', defaultValue: 1);

  test('render one Lógica frame to a png', () async {
    if (outPath.isEmpty) {
      markTestSkipped('pass --dart-define=SNAPSHOT_OUT=<path> to render');
      return;
    }
    final font = FontLoader('PressStart2P')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File(
              'assets/fonts/press_start_2p/PressStart2P-Regular.ttf',
            ).readAsBytesSync(),
          ),
        ),
      );
    await font.load();
    Flame.images.prefix = 'assets/';
    final size = Vector2(1672, 941);
    final game = LogicaGame(random: math.Random(7));
    game.onGameResize(size);
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();

    Future<void> pump(int n) async {
      for (var i = 0; i < n; i++) {
        game.update(1 / 60);
        await Future<void>.delayed(Duration.zero);
      }
    }

    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 60 * 60 && !done(); i++) {
        await pump(1);
      }
    }

    final director = game.director;
    if (!opening) {
      await pump(40);
      director.skipCard();
      await until(() => director.stage == SentinelStage.attack);
      while (director.actIndex < act) {
        final from = director.actIndex;
        director.skipAct();
        if (from == 0) {
          await until(() => director.inFinale && director.attack != null);
          await pump(2);
          director.onSwordContact((director.attack! as dynamic).rune);
        }
        await until(() => director.actIndex > from);
        await pump(40);
        director.skipCard();
        await until(() => director.stage == SentinelStage.attack);
      }
      if (attack == 'bug') {
        director.skipAct();
        await until(() => director.inFinale && director.attack != null);
      } else if (attack.isNotEmpty) {
        final kind = SentinelAttack.values.byName(attack);
        director.debugNextAttack(kind);
        if (kind == SentinelAttack.fury) director.hp = 6;
        // O ataque em andamento termina sozinho (o while do cristal, com
        // o cristal golpeado) e o pedido vem em seguida.
        director.onSwordContact(game.arena.orangeCrystal);
        await until(() => director.attackKind == kind);
      }
      // O jogador no refúgio 1, longe dos golpes (e sem morrer).
      game.player.position.setFrom(LogicBridgeArena.spawnFor(refuge) - Vector2(0, 12));
      game.player.hp = 99;
    }
    await pump(frames);

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    game.render(canvas);
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.x.round(), size.y.round());
    final bytes = await image.toByteData(format: ImageByteFormat.png);
    File(outPath).writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
