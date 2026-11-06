import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/combat/for_orb_combat.dart';
import 'package:linked_list_first_phase/phases/logica/combat/if_else_attack.dart';
import 'package:linked_list_first_phase/phases/logica/combat/logic_attack_hud.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_duel_game.dart';
import 'package:linked_list_first_phase/phases/logica/traversal/temple_arches_layer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('PressStart2P')
      ..addFont(
        rootBundle.load('assets/fonts/press_start_2p/PressStart2P-Regular.ttf'),
      );
    await font.load();
  });

  Future<LogicDuelGame> boot() async {
    final game = LogicDuelGame(
      withBridgeArena: true,
      checkpoint: 1,
      playIntro: false,
    );
    game.onGameResize(Vector2(1672, 941));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.player.hp = 100;
    addTearDown(() {
      // ignore: invalid_use_of_internal_member
      game.finalizeRemoval();
    });
    return game;
  }

  test('contagem permanece visível até a janela de contra-ataque', () async {
    final game = await boot();
    final combat = game.forCombat!;
    until(game, () => combat.litCount == 3);
    final hud = game.camera.viewport.children
        .whereType<LogicAttackHud>()
        .single;
    expect(hud.visible, isTrue);
    expect(combat.orbs.map((o) => o.ordinal), [1, 2, 3]);
    expect(game.world.children.whereType<TempleArchesLayer>(), hasLength(1));
    await capture(game, 'for');
    until(game, () => combat.state == ForOrbState.exhausted);
    expect(hud.visible, isTrue);
    await capture(game, 'counter');
  });

  test(
    'HUD acompanha escaneamento e os dois ramos, inclusive em tela estreita',
    () async {
      final game = await boot();
      until(game, () => game.forCombat!.state == ForOrbState.ifElse);
      final attack = game.forCombat!.ifElse!;
      await capture(game, 'scan');
      game.player.position.setValues(710, 658);
      until(game, () => attack.state == IfElseState.warning);
      expect(attack.lowBranch, isTrue);
      await capture(game, 'if-low');
      game.onGameResize(Vector2(480, 720));
      await capture(game, 'narrow', width: 480, height: 720);
    },
  );

  test('HUD alto destaca tiro e desaparece no WHILE', () async {
    final game = await boot();
    until(game, () => game.forCombat!.state == ForOrbState.ifElse);
    final attack = game.forCombat!.ifElse!;
    for (var i = 0; i < 120 && attack.state == IfElseState.scanning; i++) {
      game.player.position.setValues(930, 553);
      game.update(1 / 60);
    }
    expect(attack.lowBranch, isFalse);
    await capture(game, 'else-high');
    until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
    final hud = game.camera.viewport.children
        .whereType<LogicAttackHud>()
        .single;
    expect(hud.visible, isFalse);
  });
}

void until(LogicDuelGame game, bool Function() condition) {
  for (var i = 0; i < 3600 && !condition(); i++) {
    game.update(1 / 60);
  }
  expect(condition(), isTrue);
}

Future<void> capture(
  LogicDuelGame game,
  String name, {
  int width = 1672,
  int height = 941,
}) async {
  final recorder = ui.PictureRecorder();
  game.render(ui.Canvas(recorder));
  final picture = recorder.endRecording();
  if (const bool.fromEnvironment('LOGIC_VISUAL_REVIEW')) {
    final image = await picture.toImage(width, height);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final output = File('build/logic-review-$name.png');
    await output.parent.create(recursive: true);
    await output.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  }
  picture.dispose();
}
