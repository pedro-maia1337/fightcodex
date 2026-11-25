import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:linked_list_first_phase/menu/ending_credits_screen.dart';

void main() {
  testWidgets('displays authors and characters, fades to thank-you, and completes to menu', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: EndingCreditsScreen(
          scrollSpeed: 1200,
          blackoutDuration: const Duration(milliseconds: 200),
          thankYouDuration: const Duration(milliseconds: 400),
          exitFadeDuration: const Duration(milliseconds: 200),
          onComplete: () => completed = true,
        ),
      ),
    );
    await tester.pump();

    // Autores e agradecimentos aos professores/colegas aparecem nos créditos
    // (sem heróis jogáveis nem bosses).
    expect(find.text('AUTORES & DESENVOLVIMENTO'), findsOneWidget);
    expect(find.text('GABRIEL MASSARA'), findsOneWidget);
    expect(find.text('AGRADECIMENTO ESPECIAL'), findsOneWidget);
    expect(find.text('FELIPE BELÉM'), findsOneWidget);
    expect(find.text('ANE MADJARIAN'), findsOneWidget);
    expect(find.text('HERÓIS JOGÁVEIS'), findsNothing);
    expect(find.text('SENTINELA DO FLUXO'), findsNothing);
    expect(find.text('OBRIGADO POR JOGAR O'), findsNothing);

    // Deixa os nomes subirem completamente até o apagão e a mensagem final.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('AUTORES & DESENVOLVIMENTO'), findsNothing);
    expect(find.text('OBRIGADO POR JOGAR O'), findsOneWidget);
    expect(find.text('FIGHTCODEX'), findsOneWidget);

    // Após o tempo da mensagem final e fade, encerra e chama o retorno ao menu.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(completed, isTrue);
  });
}
