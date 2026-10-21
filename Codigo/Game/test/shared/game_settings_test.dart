import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:linked_list_first_phase/shared/settings/game_settings.dart';

void main() {
  final settings = GameSettings.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    settings.debugReset();
  });

  test('defaults keep the original controls', () {
    expect(settings.keysFor(GameAction.moveLeft), [
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.arrowLeft,
    ]);
    expect(settings.keysFor(GameAction.jump).first, LogicalKeyboardKey.space);
    expect(settings.keysFor(GameAction.dash).first, LogicalKeyboardKey.keyC);
    expect(settings.keysFor(GameAction.attack).first, LogicalKeyboardKey.keyJ);
    expect(
      settings.keysFor(GameAction.interact).first,
      LogicalKeyboardKey.keyE,
    );
    expect(settings.musicGain, 1);
    expect(settings.sfxGain, 1);
  });

  test('binding a used key swaps it with the other action', () {
    final result = settings.bind(GameAction.attack, 0, LogicalKeyboardKey.keyC);

    expect(result, isA<BindSwapped>());
    expect((result as BindSwapped).other, GameAction.dash);
    expect(settings.keysFor(GameAction.attack).first, LogicalKeyboardKey.keyC);
    expect(settings.keysFor(GameAction.dash).first, LogicalKeyboardKey.keyJ);
  });

  test('an action never loses its only key', () {
    // Slot 2 of ATAQUE is empty, so DASH would be left without keys.
    final result = settings.bind(GameAction.attack, 1, LogicalKeyboardKey.keyC);

    expect(result, isA<BindRejected>());
    expect(settings.keysFor(GameAction.dash).first, LogicalKeyboardKey.keyC);
    expect(settings.clear(GameAction.dash, 0), isFalse);
    expect(settings.clear(GameAction.moveLeft, 1), isTrue);
    expect(settings.keysFor(GameAction.moveLeft), [
      LogicalKeyboardKey.keyA,
      null,
    ]);
  });

  test('isPressed follows the current binding', () {
    settings.bind(GameAction.jump, 0, LogicalKeyboardKey.keyK);

    expect(
      settings.isPressed(GameAction.jump, {LogicalKeyboardKey.keyK}),
      isTrue,
    );
    expect(
      settings.isPressed(GameAction.jump, {LogicalKeyboardKey.space}),
      isFalse,
    );
    expect(settings.isBound(LogicalKeyboardKey.keyK), isTrue);
    expect(settings.isBound(LogicalKeyboardKey.keyM), isFalse);
  });

  test('volumes snap to 10% steps and combine with the master volume', () {
    settings.setVolume(VolumeChannel.master, 0.5);
    settings.setVolume(VolumeChannel.music, 0.84);
    settings.stepVolume(VolumeChannel.sfx, -3);

    expect(settings.volume(VolumeChannel.music), closeTo(0.8, 1e-9));
    expect(settings.musicGain, closeTo(0.4, 1e-9));
    expect(settings.sfxGain, closeTo(0.35, 1e-9));

    settings.stepVolume(VolumeChannel.sfx, -20);
    expect(settings.volume(VolumeChannel.sfx), 0);
  });

  test('settings are saved and loaded back from shared preferences', () async {
    await settings.load();
    settings.setVolume(VolumeChannel.music, 0.3);
    settings.bind(GameAction.attack, 0, LogicalKeyboardKey.keyK);
    await pumpEventQueue();

    settings.debugReset();
    expect(settings.volume(VolumeChannel.music), 1);

    await settings.load();
    expect(settings.volume(VolumeChannel.music), closeTo(0.3, 1e-9));
    expect(settings.keysFor(GameAction.attack).first, LogicalKeyboardKey.keyK);
  });

  test('corrupted key data falls back to the defaults', () async {
    final j = LogicalKeyboardKey.keyJ.keyId.toString();
    SharedPreferences.setMockInitialValues({
      'settings.keys.dash': [j, ''],
      'settings.keys.attack': [j, ''],
    });

    await settings.load();

    expect(settings.keysFor(GameAction.dash).first, LogicalKeyboardKey.keyC);
    expect(settings.keysFor(GameAction.attack).first, LogicalKeyboardKey.keyJ);
  });

  test('touch controls are optional on desktop, saved and reset', () async {
    await settings.load();
    expect(settings.touchRequired, isFalse);
    expect(settings.touchControlsVisible, isFalse);
    expect(settings.touchStyle, TouchMoveStyle.buttons);

    settings.setTouchEnabled(true);
    settings.setTouchStyle(TouchMoveStyle.stick);
    await pumpEventQueue();
    settings.debugReset();
    expect(settings.touchControlsVisible, isFalse);

    await settings.load();
    expect(settings.touchEnabled, isTrue);
    expect(settings.touchControlsVisible, isTrue);
    expect(settings.touchStyle, TouchMoveStyle.stick);

    settings.resetTouch();
    expect(settings.touchEnabled, isFalse);
    expect(settings.touchStyle, TouchMoveStyle.buttons);
  });

  test('phones always show the touch controls', () {
    settings.debugTouchRequired = true;
    settings.setTouchEnabled(false);

    expect(settings.touchControlsVisible, isTrue);
  });
}
