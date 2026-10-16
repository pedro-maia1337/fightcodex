import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:linked_list_first_phase/main.dart';
import 'package:linked_list_first_phase/menu/menu_screen.dart';
import 'package:linked_list_first_phase/sobre/sobre_data.dart';
import 'package:linked_list_first_phase/sobre/sobre_screen.dart';

void main() {
  testWidgets('app starts on the initial menu', (tester) async {
    await tester.pumpWidget(const FightCodexApp());

    expect(find.byType(MenuScreen), findsOneWidget);
    expect(find.byKey(const Key('menu-play')), findsOneWidget);
    expect(find.byKey(const Key('menu-how-to-play')), findsOneWidget);
    expect(find.byKey(const Key('menu-settings')), findsOneWidget);
    expect(find.byKey(const Key('menu-about')), findsOneWidget);
    expect(find.byKey(const Key('menu-exit')), findsOneWidget);
  });

  testWidgets('menu actions are connected', (tester) async {
    var played = false;
    var exited = false;
    await tester.pumpWidget(
      MaterialApp(
        home: MenuScreen(
          onPlay: () => played = true,
          onExit: () => exited = true,
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('menu-play')));
    await tester.tap(find.byKey(const Key('menu-exit')));
    expect(played, isTrue);
    expect(exited, isTrue);

    await tester.tap(find.byKey(const Key('menu-how-to-play')));
    await tester.pumpAndSettle();
    expect(find.text('Como jogar'), findsOneWidget);
    expect(find.text('Entendi'), findsOneWidget);
  });

  // The "Sobre" background animates forever, so these tests pump fixed
  // durations instead of pumpAndSettle.
  Future<void> openAbout(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1672, 941));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const FightCodexApp());
    await tester.tap(find.byKey(const Key('menu-about')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  bool aboutFocused(WidgetTester tester) {
    final focus = Focus.of(
      tester.element(
        find
            .descendant(
              of: find.byKey(const Key('menu-about')),
              matching: find.byType(Stack),
            )
            .first,
      ),
    );
    return focus.hasPrimaryFocus;
  }

  testWidgets('SOBRE opens the about screen with every member', (tester) async {
    await openAbout(tester);

    expect(find.byType(SobreScreen), findsOneWidget);
    for (final member in integrantes) {
      expect(find.byKey(Key('sobre-member-${member.id}')), findsOneWidget);
    }
    expect(find.byKey(const Key('sobre-back')), findsOneWidget);
  });

  testWidgets('VOLTAR returns to the menu with SOBRE selected', (tester) async {
    await openAbout(tester);
    await tester.tap(find.byKey(const Key('sobre-back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(SobreScreen), findsNothing);
    expect(aboutFocused(tester), isTrue);
  });

  testWidgets('Esc returns to the menu', (tester) async {
    await openAbout(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(SobreScreen), findsNothing);
    expect(aboutFocused(tester), isTrue);
  });

  for (final size in const [Size(1672, 941), Size(780, 360), Size(1024, 768)]) {
    testWidgets('about screen lays out without overflow at $size', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: SobreScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('sobre-back')), findsOneWidget);
    });
  }
}
