import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_dialog.dart';
import 'package:linked_list_first_phase/hub/dialog/speech_widgets.dart';
import 'package:linked_list_first_phase/hub/lesson/lesson_controller.dart';
import 'package:linked_list_first_phase/hub/lesson/lessons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('todo professor tem aula com desenhos e perguntas válidas', () {
    for (final MapEntry(key: name, value: script) in kNpcDialogs.entries) {
      if (!script.options.any((o) => o.action == DialogAction.learn)) continue;
      final lesson = kLessons[name];
      expect(lesson, isNotNull, reason: name);
      expect(lesson!.steps.first.board, isNotNull, reason: '$name: o primeiro passo precisa de desenho');
      expect(lesson.steps.last.check, isNull, reason: '$name: o último passo mostra o menu final');
      for (final step in lesson.steps) {
        final board = step.board;
        if (board != null) {
          final n = board.nodes.length;
          for (final e in board.edges) {
            expect(e.from, inInclusiveRange(0, n - 1), reason: step.text);
            expect(e.to, inInclusiveRange(0, n - 1), reason: step.text);
          }
          for (final w in board.walk) {
            expect(w, inInclusiveRange(0, n - 1), reason: step.text);
          }
        }
        final check = step.check;
        if (check != null) {
          expect(check.answer, inInclusiveRange(0, check.options.length - 1), reason: step.text);
        }
      }
    }
  });

  test('pergunta rápida: erro deixa tentar de novo, acerto libera o próximo passo', () {
    final lesson = kLessons['Felipe Belém']!;
    final checkStep = lesson.steps.indexWhere((s) => s.check != null);
    LessonEnd? end;
    final c = LessonController(lesson, kNpcDialogs['Felipe Belém']!, onFinish: (e) => end = e);

    for (var i = 0; i < checkStep; i++) {
      c.advance(); // pula a digitação
      c.advance(); // próximo passo
    }
    expect(c.step, checkStep);
    c.skip();

    final check = lesson.steps[checkStep].check!;
    final wrong = (check.answer + 1) % check.options.length;
    c.choose(wrong);
    expect(c.text, check.wrong);
    expect(c.markOf(wrong), ChoiceMark.wrong);
    c.next();
    expect(c.step, checkStep, reason: 'não avança sem acertar');

    c.skip();
    c.choose(check.answer);
    expect(c.text, check.right);
    c.skip();
    c.advance();
    expect(c.step, checkStep + 1);
    expect(c.boardStep, lessThanOrEqualTo(c.step));
    expect(end, isNull);
  });

  test('no fim da aula dá para ir direto enfrentar a Sentinela (e fazer a prova após vencer o boss)', () {
    final lesson = kLessons['Silvio']!;
    LessonEnd? end;
    final c = LessonController(lesson, kNpcDialogs['Silvio']!, onFinish: (e) => end = e);
    for (var guard = 0; guard < 200 && !c.isLast; guard++) {
      c.skip();
      final check = c.current.check;
      if (check != null && c.options.isNotEmpty && c.text == c.current.text) {
        c.choose(check.answer);
        c.skip();
      }
      c.advance();
    }
    expect(c.isLast, isTrue);
    c.skip();
    expect(c.options, LessonController.endOptionsBeforeBoss);
    c.choose(0);
    expect(end, LessonEnd.boss);

    LessonEnd? afterBossEnd;
    final review = LessonController(
      lesson,
      kNpcDialogs['Silvio']!,
      bossAlreadyBeaten: true,
      onFinish: (e) => afterBossEnd = e,
    );
    for (var guard = 0; guard < 200 && !review.isLast; guard++) {
      review.skip();
      final check = review.current.check;
      if (check != null && review.options.isNotEmpty && review.text == review.current.text) {
        review.choose(check.answer);
        review.skip();
      }
      review.advance();
    }
    review.skip();
    expect(review.options, LessonController.endOptionsAfterBoss);
    review.choose(0);
    expect(afterBossEnd, LessonEnd.quiz);
  });
}
