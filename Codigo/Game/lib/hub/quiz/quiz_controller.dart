// Estado da prova: respostas marcadas, entrega, correção e revisão.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../shared/audio/ui_sounds.dart';
import '../../shared/database/quiz_repository.dart';
import '../dialog/npc_dialog.dart';

enum QuizPhase {
  /// Marcando as alternativas.
  answering,

  /// Entregando com questões em branco: pede confirmação.
  confirming,

  /// O professor corrige questão por questão.
  grading,

  /// Prova corrigida, com nota e comentários.
  review,
}

/// Pergunta com as alternativas já embaralhadas para esta tentativa.
class QuizQuestion {
  QuizQuestion(this.pergunta, math.Random random)
      : options = List.of(pergunta.alternativas)..shuffle(random);

  final Pergunta pergunta;
  final List<Alternativa> options;

  int get correct => options.indexWhere((a) => a.correta);
}

class QuizController extends ChangeNotifier {
  QuizController(
    this.quiz, {
    required this.teacher,
    required this.student,
    required this.onGraded,
    required this.onExit,
    this.onContinue,
    this.continueLabel = 'CONCLUIR PERÍODO',
    this.previousScore,
    math.Random? random,
    DateTime? date,
  })  : _random = random ?? math.Random(),
        date = date ?? DateTime.now() {
    _shuffle();
  }

  static const List<String> letters = ['A', 'B', 'C', 'D', 'E', 'F'];

  /// Pontos de cada questão (a prova vale 10).
  double get pointsEach => 10 / questions.length;

  static const double _advanceDelay = 0.55;
  static const double _gradeStart = 0.6;
  static const double _gradeStep = 0.85;

  final Quiz quiz;
  final NpcDialogScript teacher;
  final String student;
  final DateTime date;

  /// Acertos da última tentativa salva, se houver.
  final int? previousScore;

  /// Chamado na entrega com a alternativa de cada pergunta respondida.
  final void Function(Map<String, String> answers) onGraded;
  final VoidCallback onExit;
  final VoidCallback? onContinue;
  final String continueLabel;

  bool get canContinue => phase == QuizPhase.review && passed && onContinue != null;

  void continueOrExit() {
    if (canContinue) {
      UiSounds.instance.play(UiSound.confirm);
      onContinue!();
    } else {
      exit();
    }
  }

  final math.Random _random;

  late List<QuizQuestion> questions;
  final Map<int, int> answers = {};

  QuizPhase phase = QuizPhase.answering;

  /// Questão aberta na folha.
  int current = 0;

  /// Alternativa sob o cursor. Na resposta, o valor igual ao número de
  /// alternativas é o botão de entregar. Na revisão e na confirmação, 0 e 1
  /// são os dois botões.
  int cursor = 0;

  /// Questões já corrigidas (só cresce durante a correção).
  int revealed = 0;
  bool gradeShown = false;

  double _timer = 0;
  double? _advanceIn;

  QuizQuestion get question => questions[current];

  int get submitSlot => question.options.length;

  int get answeredCount => answers.length;

  int get blanks => questions.length - answers.length;

  bool isCorrect(int i) => answers[i] == questions[i].correct;

  int get score => [for (var i = 0; i < questions.length; i++) i].where(isCorrect).length;

  /// Nota de 0 a 10, com vírgula: "8,0".
  static String formatGrade(double grade) => grade.toStringAsFixed(1).replaceAll('.', ',');

  String get grade => formatGrade(score * pointsEach);

  String? get previousGrade => previousScore == null ? null : formatGrade(previousScore! * pointsEach);

  bool get passed => score * pointsEach >= 6;

  /// A correção dessa questão já aparece na folha.
  bool isRevealed(int i) => phase == QuizPhase.review || (phase == QuizPhase.grading && i < revealed);

  String get teacherLine => switch (phase) {
        QuizPhase.answering when answers.isEmpty => 'Boa prova! Leia cada questão com calma.',
        QuizPhase.answering when blanks == 0 => 'Terminou? Revise e pode entregar.',
        QuizPhase.answering => 'Silêncio... prova em andamento.',
        QuizPhase.confirming => 'Ainda tem questão em branco aí, hein?',
        QuizPhase.grading => 'Hmm... deixa eu corrigir...',
        QuizPhase.review when score == questions.length => 'Nota máxima! Parabéns, você dominou a matéria!',
        QuizPhase.review when passed => 'Aprovado! Dá uma olhada nos comentários.',
        QuizPhase.review when score * pointsEach >= 4 => 'Quase lá! Vem na minha aula revisar.',
        QuizPhase.review => 'Precisa estudar mais. Venha para a aula!',
      };

  void _shuffle() {
    questions = [for (final p in quiz.perguntas) QuizQuestion(p, _random)];
  }

  // -------------------------------------------------------------------------
  // Teclado

  void up() => _moveCursor(-1);

  void down() => _moveCursor(1);

  void left() {
    if (phase == QuizPhase.confirming) return _moveCursor(-1);
    goTo(current - 1);
  }

  void right() {
    if (phase == QuizPhase.confirming) return _moveCursor(1);
    goTo(current + 1);
  }

  void interact() {
    switch (phase) {
      case QuizPhase.answering:
        if (cursor == submitSlot) {
          submit();
        } else {
          mark(cursor);
        }
      case QuizPhase.confirming:
        confirmSubmit(cursor == 0);
      case QuizPhase.grading:
        _finishGrading();
      case QuizPhase.review:
        if (cursor == 0) {
          retry();
        } else {
          continueOrExit();
        }
    }
  }

  /// Esc: fecha a confirmação. Devolve false se não havia o que cancelar.
  bool cancel() {
    if (phase != QuizPhase.confirming) return false;
    confirmSubmit(false);
    return true;
  }

  void _moveCursor(int delta) {
    final count = switch (phase) {
      QuizPhase.answering => submitSlot + 1,
      QuizPhase.confirming || QuizPhase.review => 2,
      QuizPhase.grading => 0,
    };
    if (count == 0) return;
    hover((cursor + delta) % count);
  }

  /// Mouse ou teclado em cima de uma alternativa ou botão.
  void hover(int index) {
    if (index == cursor) return;
    cursor = index;
    UiSounds.instance.play(UiSound.move);
    notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Ações

  void goTo(int index) {
    if (phase == QuizPhase.grading || phase == QuizPhase.confirming) return;
    if (index < 0 || index >= questions.length || index == current) return;
    current = index;
    _advanceIn = null;
    if (phase == QuizPhase.answering) cursor = answers[index] ?? 0;
    UiSounds.instance.play(UiSound.tab);
    notifyListeners();
  }

  /// Marca a alternativa [option] da questão aberta, a lápis.
  void mark(int option) {
    if (phase != QuizPhase.answering) return;
    if (option < 0 || option >= question.options.length) return;
    cursor = option;
    answers[current] = option;
    _advanceIn = _advanceDelay;
    UiSounds.instance.play(UiSound.select);
    notifyListeners();
  }

  void submit() {
    if (phase != QuizPhase.answering) return;
    _advanceIn = null;
    if (blanks > 0) {
      phase = QuizPhase.confirming;
      cursor = 1;
      UiSounds.instance.play(UiSound.open);
      notifyListeners();
      return;
    }
    _startGrading();
  }

  void confirmSubmit(bool yes) {
    if (phase != QuizPhase.confirming) return;
    if (yes) {
      _startGrading();
      return;
    }
    phase = QuizPhase.answering;
    cursor = answers[current] ?? 0;
    UiSounds.instance.play(UiSound.close);
    notifyListeners();
  }

  void _startGrading() {
    phase = QuizPhase.grading;
    revealed = 0;
    gradeShown = false;
    _timer = 0;
    current = 0;
    UiSounds.instance.play(UiSound.confirm);
    onGraded({
      for (final MapEntry(key: i, value: option) in answers.entries)
        questions[i].pergunta.id: questions[i].options[option].id,
    });
    notifyListeners();
  }

  void _finishGrading() {
    if (phase != QuizPhase.grading) return;
    revealed = questions.length;
    if (!gradeShown) {
      gradeShown = true;
      UiSounds.instance.play(UiSound.capture);
    }
    phase = QuizPhase.review;
    final firstWrong = [for (var i = 0; i < questions.length; i++) i].where((i) => !isCorrect(i)).firstOrNull;
    current = firstWrong ?? 0;
    cursor = 0;
    notifyListeners();
  }

  /// Nova tentativa, com as alternativas embaralhadas de novo.
  void retry() {
    _shuffle();
    answers.clear();
    phase = QuizPhase.answering;
    current = 0;
    cursor = 0;
    revealed = 0;
    gradeShown = false;
    UiSounds.instance.play(UiSound.tab);
    notifyListeners();
  }

  void exit() {
    UiSounds.instance.play(UiSound.close);
    onExit();
  }

  // -------------------------------------------------------------------------
  // Tempo

  void tick(double dt) {
    switch (phase) {
      case QuizPhase.answering:
        _tickAdvance(dt);
      case QuizPhase.grading:
        _tickGrading(dt);
      case QuizPhase.confirming:
      case QuizPhase.review:
        break;
    }
  }

  /// Depois de marcar, vira a folha para a próxima questão em branco.
  void _tickAdvance(double dt) {
    final left = _advanceIn;
    if (left == null) return;
    if (left > dt) {
      _advanceIn = left - dt;
      return;
    }
    _advanceIn = null;
    for (var k = 1; k < questions.length; k++) {
      final i = (current + k) % questions.length;
      if (!answers.containsKey(i)) {
        current = i;
        cursor = 0;
        UiSounds.instance.play(UiSound.tab);
        notifyListeners();
        return;
      }
    }
    if (blanks == 0) {
      cursor = submitSlot;
      notifyListeners();
    }
  }

  void _tickGrading(double dt) {
    _timer += dt;
    final due = ((_timer - _gradeStart) / _gradeStep).floor() + 1;
    final next = due.clamp(0, questions.length);
    if (next > revealed) {
      revealed = next;
      current = revealed - 1;
      UiSounds.instance.play(isCorrect(current) ? UiSound.select : UiSound.error);
      notifyListeners();
    }
    final gradeAt = _gradeStart + questions.length * _gradeStep;
    if (!gradeShown && _timer >= gradeAt) {
      gradeShown = true;
      UiSounds.instance.play(UiSound.capture);
      notifyListeners();
    }
    if (_timer >= gradeAt + 1.2) _finishGrading();
  }
}
