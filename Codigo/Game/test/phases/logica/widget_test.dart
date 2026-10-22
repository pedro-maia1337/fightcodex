import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/logic_app.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_duel_game.dart';

void main() {
  testWidgets('abre diretamente na fase sem prévia ou HUD', (tester) async {
    await tester.pumpWidget(const LogicApp());
    expect(find.byType(GameWidget<LogicDuelGame>), findsOneWidget);
    expect(find.text('Jogar'), findsNothing);
    expect(find.textContaining('GUARDIÃO'), findsNothing);
    expect(find.textContaining('ENERGIA'), findsNothing);
  });
}
