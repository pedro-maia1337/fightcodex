import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_dialog.dart';
import 'package:linked_list_first_phase/hub/quiz/quiz_controller.dart';
import 'package:linked_list_first_phase/shared/database/quiz_repository.dart';

Quiz _quiz() => Quiz(
      id: 'q',
      nome: 'Teste',
      perguntas: [
        for (var i = 0; i < 5; i++)
          Pergunta(
            id: 'p$i',
            conteudo: 'Pergunta $i',
            explicacao: 'Porque sim',
            alternativas: [
              Alternativa(id: 'p$i-certa', texto: 'Certa', correta: true),
              for (var j = 0; j < 3; j++) Alternativa(id: 'p$i-errada$j', texto: 'Errada $j', correta: false),
            ],
          ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, String>? saved;
  late bool exited;

  QuizController build() => QuizController(
        _quiz(),
        teacher: kNpcDialogs['Silvio']!,
        student: 'Jogador',
        random: Random(1),
        onGraded: (answers) => saved = answers,
        onExit: () => exited = true,
      );

  setUp(() {
    saved = null;
    exited = false;
  });

  void runUntilReview(QuizController c) {
    for (var i = 0; i < 200 && c.phase != QuizPhase.review; i++) {
      c.tick(0.1);
    }
  }

  test('marca, vira a folha sozinho e corrige com a nota certa', () {
    final c = build();
    for (var i = 0; i < 5; i++) {
      expect(c.current, i);
      final q = c.question;
      // Acerta as três primeiras e erra as duas últimas.
      c.mark(i < 3 ? q.correct : (q.correct + 1) % q.options.length);
      c.tick(1);
    }
    expect(c.blanks, 0);
    expect(c.cursor, c.submitSlot);

    c.interact();
    expect(c.phase, QuizPhase.grading);
    expect(saved, hasLength(5));
    expect(saved!['p0'], 'p0-certa');
    expect(saved!['p4'], isNot('p4-certa'));

    runUntilReview(c);
    expect(c.gradeShown, isTrue);
    expect(c.score, 3);
    expect(c.grade, '6,0');
    expect(c.passed, isTrue);
    expect(c.current, 3, reason: 'a revisão abre na primeira questão errada');
  });

  test('entregar com questão em branco pede confirmação', () {
    final c = build();
    c.mark(c.question.correct);
    c.submit();
    expect(c.phase, QuizPhase.confirming);
    expect(c.cancel(), isTrue);
    expect(c.phase, QuizPhase.answering);

    c.submit();
    c.left();
    c.interact();
    expect(c.phase, QuizPhase.grading);
    expect(saved, hasLength(1));
    runUntilReview(c);
    expect(c.grade, '2,0');
    expect(c.passed, isFalse);
  });

  test('refazer limpa as respostas e sair avisa o hub', () {
    final c = build();
    c.submit();
    c.confirmSubmit(true);
    c.interact();
    expect(c.phase, QuizPhase.review);

    c.interact();
    expect(c.phase, QuizPhase.answering);
    expect(c.answers, isEmpty);

    c.submit();
    c.confirmSubmit(true);
    runUntilReview(c);
    c.down();
    c.interact();
    expect(exited, isTrue);
  });

  test('alternativas embaralhadas mantêm a correta', () {
    final c = build();
    for (final q in c.questions) {
      expect(q.options[q.correct].correta, isTrue);
      expect(q.options, hasLength(4));
    }
  });
}
