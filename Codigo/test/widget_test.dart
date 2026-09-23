import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:linked_list_first_phase/main.dart';
import 'package:linked_list_first_phase/menu/menu_screen.dart';

void main() {
  testWidgets('app starts on the initial menu', (tester) async {
    await tester.pumpWidget(const FightCodexApp());

    expect(find.byType(MenuScreen), findsOneWidget);
    expect(find.byKey(const Key('menu-play')), findsOneWidget);
    expect(find.byKey(const Key('menu-how-to-play')), findsOneWidget);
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
}
