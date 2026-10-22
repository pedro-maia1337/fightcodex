import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:linked_list_first_phase/main.dart';
import 'package:linked_list_first_phase/settings/settings_overlay.dart';
import 'package:linked_list_first_phase/settings/settings_screen.dart';
import 'package:linked_list_first_phase/shared/settings/game_settings.dart';

void main() {
  final settings = GameSettings.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings.debugReset();
    await settings.load();
  });

  // The night background animates forever: pump fixed durations instead of
  // pumpAndSettle.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> openFromMenu(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1672, 941));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const FightCodexApp());
    await tester.tap(find.byKey(const Key('menu-settings')));
    await settle(tester);
  }

  testWidgets('CONFIGURAÇÕES opens from the menu and Esc closes it', (
    tester,
  ) async {
    await openFromMenu(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('CONFIGURAÇÕES'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(SettingsScreen), findsNothing);
  });

  testWidgets('volume arrows change and save the volume', (tester) async {
    await openFromMenu(tester);

    await tester.tap(find.byKey(const Key('settings-volume-music-down')));
    await tester.tap(find.byKey(const Key('settings-volume-music-down')));
    await tester.pump();

    expect(settings.volume(VolumeChannel.music), closeTo(0.8, 1e-9));
    expect(find.text('80%'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('settings.volume.music'), closeTo(0.8, 1e-9));
  });

  testWidgets('a key cap captures the next key pressed', (tester) async {
    await openFromMenu(tester);
    await tester.tap(find.byKey(const Key('settings-tab-controls')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('settings-key-attack-0')));
    await tester.pump();
    expect(find.textContaining('APERTE A TECLA PARA ATAQUE'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.pump();
    expect(settings.keysFor(GameAction.attack).first, LogicalKeyboardKey.keyK);
    expect(find.byType(SettingsScreen), findsOneWidget);

    // Esc during a capture cancels it instead of closing the screen.
    await tester.tap(find.byKey(const Key('settings-key-dash-0')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(settings.keysFor(GameAction.dash).first, LogicalKeyboardKey.keyC);
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-reset')));
    await tester.pump();
    expect(settings.keysFor(GameAction.attack).first, LogicalKeyboardKey.keyJ);
  });

  testWidgets('TOQUE turns the on-screen controls on and picks the style', (
    tester,
  ) async {
    await openFromMenu(tester);
    await tester.tap(find.byKey(const Key('settings-tab-touch')));
    await tester.pump();
    expect(find.byKey(const Key('settings-touch-always')), findsNothing);

    await tester.tap(find.byKey(const Key('settings-touch-on')));
    await tester.tap(find.byKey(const Key('settings-touch-style-stick')));
    await tester.pump();
    expect(settings.touchControlsVisible, isTrue);
    expect(settings.touchStyle, TouchMoveStyle.stick);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('settings.touch.enabled'), isTrue);
    expect(prefs.getString('settings.touch.style'), 'stick');

    await tester.tap(find.byKey(const Key('settings-reset')));
    await tester.pump();
    expect(settings.touchControlsVisible, isFalse);
    expect(settings.touchStyle, TouchMoveStyle.buttons);
  });

  testWidgets('on a phone TOQUE cannot turn the controls off', (
    tester,
  ) async {
    settings.debugTouchRequired = true;
    await openFromMenu(tester);
    await tester.tap(find.byKey(const Key('settings-tab-touch')));
    await tester.pump();

    expect(find.byKey(const Key('settings-touch-always')), findsOneWidget);
    expect(find.byKey(const Key('settings-touch-off')), findsNothing);
  });

  testWidgets('the game shows the controls and hides them under the panel', (
    tester,
  ) async {
    settings.setTouchEnabled(true);
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GameSettingsHost(game: FlameGame())),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('touch-jump')), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-open')));
    await tester.pump();
    expect(find.byKey(const Key('touch-jump')), findsNothing);
  });

  testWidgets('in game, Esc pauses the game and opens the panel', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final game = FlameGame();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GameSettingsHost(game: game)),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('settings-open')));
    await tester.pump();
    expect(find.text('CONFIGURAÇÕES'), findsOneWidget);
    expect(game.paused, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('CONFIGURAÇÕES'), findsNothing);
    expect(game.paused, isFalse);
  });

  testWidgets('IR AO HUB only shows inside a phase and leaves it', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var exits = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameSettingsHost(game: FlameGame(), onExitToHub: () => exits++),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('settings-open')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('settings-exit-hub')));
    await tester.pump();
    expect(exits, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameSettingsHost(key: const ValueKey('hub'), game: FlameGame()),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('settings-open')));
    await tester.pump();
    expect(find.byKey(const Key('settings-exit-hub')), findsNothing);
  });

  testWidgets('closing the panel gives the keyboard back to the game', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final game = _KeyRecorderGame();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GameSettingsHost(game: game)),
      ),
    );
    await tester.pump();

    for (final close in ['esc', 'back']) {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('CONFIGURAÇÕES'), findsOneWidget);

      if (close == 'esc') {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else {
        await tester.tap(find.byKey(const Key('settings-back')));
      }
      await tester.pump();
      expect(find.text('CONFIGURAÇÕES'), findsNothing);

      game.received.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
      expect(game.received, contains(LogicalKeyboardKey.keyW), reason: close);
    }
  });

  for (final size in const [Size(1672, 941), Size(780, 360), Size(1024, 768)]) {
    for (final tab in const ['audio', 'controls', 'touch', 'account']) {
      testWidgets('settings lay out without overflow at $size ($tab)', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
        await settle(tester);
        await tester.tap(find.byKey(Key('settings-tab-$tab')));
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('settings-back')), findsOneWidget);

        final game = FlameGame();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: GameSettingsHost(game: game, onExitToHub: () {}),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('settings-open')));
        await tester.pump();
        await tester.tap(find.byKey(Key('settings-tab-$tab')));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  }
}

class _KeyRecorderGame extends FlameGame with KeyboardEvents {
  final List<LogicalKeyboardKey> received = [];

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) received.add(event.logicalKey);
    return KeyEventResult.handled;
  }
}
