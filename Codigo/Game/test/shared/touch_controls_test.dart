// Testes do controle na tela: estado, leitura pelo player e widgets.

import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';
import 'package:linked_list_first_phase/shared/input/touch_controls.dart';
import 'package:linked_list_first_phase/shared/input/touch_input.dart';
import 'package:linked_list_first_phase/shared/settings/game_settings.dart';

class _Target extends FlameGame implements TouchActionTarget {
  final List<GameAction> actions = [];

  @override
  void onTouchAction(GameAction action) => actions.add(action);
}

void main() {
  final settings = GameSettings.instance;
  final touch = TouchInput.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    settings.debugReset();
    touch.releaseAll();
  });

  group('TouchInput', () {
    test('ignores the dead zone and keeps a minimum platform speed', () {
      touch.setStick(const Offset(0.1, 0));
      expect(touch.horizontal, 0);
      expect(touch.stickDirection, Offset.zero);

      touch.setStick(const Offset(0.3, 0));
      expect(touch.horizontal, greaterThanOrEqualTo(TouchInput.minPlatformSpeed));
      expect(touch.horizontal, lessThan(0.5));

      touch.setStick(const Offset(-3, 0));
      expect(touch.stick.distance, closeTo(1, 1e-9));
      expect(touch.horizontal, closeTo(-1, 1e-9));
      expect(touch.stickDirection.dx, closeTo(-1, 1e-9));
    });
  });

  group('Player reads the touch controls', () {
    setUpAll(() => Flame.images.prefix = 'assets/');
    TestWidgetsFlutterBinding.ensureInitialized();

    Future<VagoneiroArenaGame> bootGrounded() async {
      final game = VagoneiroArenaGame();
      game.onGameResize(Vector2(1672, 941));
      // ignore: invalid_use_of_internal_member
      await game.load();
      // ignore: invalid_use_of_internal_member
      game.mount();
      await game.ready();
      // The arena's opening locks the controls; these tests drive the player.
      game.cinematics.skipIntro();
      // The boss would start attacking 1.2s in; not what these tests are about.
      game.attackDirector.autoSchedule = false;
      for (var i = 0; i < 90; i++) {
        game.update(1 / 60);
        await Future<void>.delayed(Duration.zero);
      }
      expect(game.player.isOnGround, isTrue);
      return game;
    }

    Future<double> walk(VagoneiroArenaGame game, int frames) async {
      final start = game.player.position.x;
      for (var i = 0; i < frames; i++) {
        game.update(1 / 60);
        await Future<void>.delayed(Duration.zero);
      }
      return game.player.position.x - start;
    }

    test('buttons walk at full speed and the stick scales it', () async {
      final game = await bootGrounded();

      touch.press(GameAction.moveRight);
      final full = await walk(game, 10);
      touch.releaseAll();
      expect(full, greaterThan(0));

      touch.setStick(const Offset(-0.5, 0));
      final half = await walk(game, 10);
      touch.releaseAll();
      expect(half, lessThan(0));
      expect(half.abs(), lessThan(full * 0.8));
    });

    test('the jump button jumps', () async {
      final game = await bootGrounded();

      touch.press(GameAction.jump);
      game.update(1 / 60);
      touch.release(GameAction.jump);
      for (var i = 0; i < 5; i++) {
        game.update(1 / 60);
      }

      expect(game.player.isOnGround, isFalse);
    });

    test('reaper taps trigger jump and double jump, swipe triggers directional dash', () async {
      final game = await bootGrounded();

      touch.triggerJump();
      game.update(1 / 60);
      expect(game.player.isOnGround, isFalse);
      expect(game.player.jumpsRemaining, 1);

      touch.triggerJump();
      game.update(1 / 60);
      expect(game.player.jumpsRemaining, 0);

      touch.triggerDash(direction: -1);
      game.update(1 / 60);
      expect(game.player.dash.isDashing, isTrue);
      expect(game.player.dash.direction, -1);
    });
  });

  group('TouchControls', () {
    Future<_Target> pumpControls(
      WidgetTester tester, {
      TouchLayout layout = TouchLayout.platformer,
      ValueNotifier<bool>? hidden,
    }) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final game = _Target();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned.fill(
                  child: TouchControls(
                    game: game,
                    layout: layout,
                    hidden: hidden,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return game;
    }

    testWidgets('stay off on desktop until the player turns them on', (
      tester,
    ) async {
      await pumpControls(tester);
      expect(find.byKey(const Key('touch-attack')), findsNothing);

      settings.setTouchEnabled(true);
      await tester.pump();
      expect(find.byKey(const Key('touch-dpad')), findsOneWidget);
      expect(find.byKey(const Key('touch-attack')), findsOneWidget);
      expect(find.byKey(const Key('touch-jump')), findsOneWidget);
      expect(find.byKey(const Key('touch-platformer-gestures')), findsOneWidget);
      expect(find.byKey(const Key('touch-dash')), findsNothing);
    });

    testWidgets('are always there on a phone', (tester) async {
      settings.debugTouchRequired = true;
      await pumpControls(tester);
      expect(find.byKey(const Key('touch-attack')), findsOneWidget);
      expect(find.byKey(const Key('touch-jump')), findsOneWidget);
      expect(find.byKey(const Key('touch-dpad')), findsOneWidget);
    });

    testWidgets('attack button, jump button, and swipe dash reach the game', (
      tester,
    ) async {
      settings.setTouchEnabled(true);
      final game = await pumpControls(tester);

      final attack = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('touch-attack'))),
        pointer: 7,
      );
      await tester.pump();
      expect(touch.isHeld(GameAction.attack), isTrue);
      await attack.up();
      await tester.pump();
      expect(touch.isHeld(GameAction.attack), isFalse);

      // Botão de pulo (1 toque pula, 2 toques dão double jump no Player)
      final jump = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('touch-jump'))),
        pointer: 8,
      );
      await tester.pump();
      expect(touch.isHeld(GameAction.jump), isTrue);
      await jump.up();
      await tester.pump();
      expect(touch.isHeld(GameAction.jump), isFalse);

      // Puxar o dedo para o lado -> dash
      final swipe = await tester.startGesture(const Offset(640, 260));
      await swipe.moveTo(const Offset(720, 260));
      await swipe.up();
      await tester.pump();
      expect(touch.consumeDash(), (true, 1));

      expect(game.actions, [
        GameAction.attack,
        GameAction.jump,
        GameAction.dash,
      ]);
    });

    testWidgets('a finger can slide from ◀ to ▶', (tester) async {
      settings.setTouchEnabled(true);
      await pumpControls(tester);

      final pad = find.byKey(const Key('touch-dpad'));
      final rect = tester.getRect(pad);
      final finger = await tester.startGesture(
        rect.centerLeft + const Offset(10, 0),
      );
      await tester.pump();
      expect(touch.isHeld(GameAction.moveLeft), isTrue);

      await finger.moveTo(rect.centerRight - const Offset(10, 0));
      await tester.pump();
      expect(touch.isHeld(GameAction.moveLeft), isFalse);
      expect(touch.isHeld(GameAction.moveRight), isTrue);

      await finger.up();
      await tester.pump();
      expect(touch.isHeld(GameAction.moveRight), isFalse);
    });

    testWidgets('the stick only steers sideways in the phases', (
      tester,
    ) async {
      settings
        ..setTouchEnabled(true)
        ..setTouchStyle(TouchMoveStyle.stick);
      await pumpControls(tester);
      expect(find.byKey(const Key('touch-dpad')), findsNothing);

      final center = tester.getCenter(find.byKey(const Key('touch-stick')));
      final finger = await tester.startGesture(center);
      await finger.moveTo(center + const Offset(200, -200));
      await tester.pump();
      expect(touch.horizontal, closeTo(1, 1e-9));
      expect(touch.stick.dy, 0);

      await finger.up();
      expect(touch.stick, Offset.zero);
    });

    testWidgets('the hub always uses the free stick', (tester) async {
      settings.setTouchEnabled(true);
      await pumpControls(tester, layout: TouchLayout.hub);

      expect(find.byKey(const Key('touch-dpad')), findsNothing);
      expect(find.byKey(const Key('touch-jump')), findsNothing);
      expect(find.byKey(const Key('touch-interact')), findsNothing);

      final center = tester.getCenter(find.byKey(const Key('touch-stick')));
      final finger = await tester.startGesture(center);
      await finger.moveTo(center + const Offset(0, -200));
      await tester.pump();
      expect(touch.stickDirection.dy, closeTo(-1, 1e-9));
      expect(touch.stickDirection.dx, closeTo(0, 1e-9));
      await finger.up();
    });

    testWidgets('hiding the controls lets go of every finger', (tester) async {
      settings.setTouchEnabled(true);
      final hidden = ValueNotifier(false);
      await pumpControls(tester, hidden: hidden);

      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('touch-attack'))),
      );
      await tester.pump();
      expect(touch.isHeld(GameAction.attack), isTrue);

      hidden.value = true;
      await tester.pump();
      expect(find.byKey(const Key('touch-attack')), findsNothing);
      expect(touch.isHeld(GameAction.attack), isFalse);
      await finger.up();
    });

    testWidgets('reaper layout has no arrows/jump/dash buttons, moves on left, jumps/double-jumps/dashes on right, attacks on button', (
      tester,
    ) async {
      settings.setTouchEnabled(true);
      final game = await pumpControls(tester, layout: TouchLayout.reaper);

      expect(find.byKey(const Key('touch-dpad')), findsNothing);
      expect(find.byKey(const Key('touch-stick')), findsNothing);
      expect(find.byKey(const Key('touch-jump')), findsNothing);
      expect(find.byKey(const Key('touch-dash')), findsNothing);
      expect(find.byKey(const Key('touch-attack')), findsOneWidget);
      expect(find.byKey(const Key('touch-reaper-move')), findsOneWidget);
      expect(find.byKey(const Key('touch-reaper-actions')), findsOneWidget);

      // Left half: touch left to move left, slide right to move right.
      final moveRect = tester.getRect(find.byKey(const Key('touch-reaper-move')));
      final moveFinger = await tester.startGesture(
        Offset(moveRect.left + moveRect.width * 0.2, moveRect.center.dy),
      );
      await tester.pump();
      expect(touch.isHeld(GameAction.moveLeft), isTrue);
      expect(touch.isHeld(GameAction.moveRight), isFalse);

      await moveFinger.moveTo(
        Offset(moveRect.left + moveRect.width * 0.8, moveRect.center.dy),
      );
      await tester.pump();
      expect(touch.isHeld(GameAction.moveLeft), isFalse);
      expect(touch.isHeld(GameAction.moveRight), isTrue);
      await moveFinger.up();
      await tester.pump();
      expect(touch.isHeld(GameAction.moveRight), isFalse);

      // Right half: 1 tap = jump, 2 taps = 2 queued jumps (jump + double jump).
      final actionRect = tester.getRect(find.byKey(const Key('touch-reaper-actions')));
      final tapPoint = Offset(actionRect.center.dx, actionRect.top + 120);
      await tester.tapAt(tapPoint);
      await tester.tapAt(tapPoint);
      await tester.pump();
      expect(touch.consumeJump(), isTrue);
      expect(touch.consumeJump(), isTrue);
      expect(touch.consumeJump(), isFalse);

      // Right half: horizontal swipe triggers dash without jumping.
      final swipe = await tester.startGesture(tapPoint);
      await swipe.moveTo(tapPoint + const Offset(80, 0));
      await swipe.up();
      await tester.pump();
      expect(touch.consumeJump(), isFalse);
      expect(touch.consumeDash(), (true, 1));

      // Attack button on the right triggers attack.
      final attackFinger = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('touch-attack'))),
      );
      await tester.pump();
      expect(touch.isHeld(GameAction.attack), isTrue);
      await attackFinger.up();
      await tester.pump();
      expect(touch.isHeld(GameAction.attack), isFalse);

      expect(game.actions, [
        GameAction.jump,
        GameAction.jump,
        GameAction.dash,
        GameAction.attack,
      ]);
    });
  });
}
