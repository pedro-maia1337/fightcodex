// Estado da aula: em que passo está, o texto digitando e as perguntas rápidas.

import 'package:flutter/foundation.dart';

import '../../shared/audio/ui_sounds.dart';
import '../dialog/npc_dialog.dart';
import '../dialog/speech_widgets.dart';
import '../dialog/typewriter.dart';
import 'chalkboard.dart';
import 'lessons.dart';

/// O que o jogador escolheu no fim da aula.
enum LessonEnd { boss, quiz, close }

class LessonController extends ChangeNotifier {
  LessonController(
    this.lesson,
    this.teacher, {
    required this.onFinish,
    this.bossAlreadyBeaten = false,
  }) {
    _typewriter.restart(current.text);
  }

  static const List<String> endOptionsBeforeBoss = [
    'Enfrentar a Sentinela agora',
    'Rever a aula do começo',
    'Voltar para o campus',
  ];

  static const List<String> endOptionsAfterBoss = [
    'Fazer a prova agora',
    'Rever a aula do começo',
    'Voltar para o campus',
  ];

  final Lesson lesson;
  final NpcDialogScript teacher;
  final void Function(LessonEnd end) onFinish;
  final bool bossAlreadyBeaten;

  List<String> get endOptions =>
      bossAlreadyBeaten ? endOptionsAfterBoss : endOptionsBeforeBoss;

  final Typewriter _typewriter = Typewriter();

  int _step = 0;
  String? _feedback;
  bool _solved = false;
  final Set<int> _wrong = {};
  int selected = 0;

  /// Muda a cada resposta de pergunta rápida, para a tela animar o carimbo.
  int feedbackSerial = 0;
  bool lastAnswerRight = false;

  int get step => _step;

  LessonStep get current => lesson.steps[_step];

  bool get isLast => _step == lesson.steps.length - 1;

  String get text => _feedback ?? current.text;

  int get visibleChars => _typewriter.visibleChars;

  bool get typing => _typewriter.typing;

  /// Passo cujo desenho está no quadro (o último com desenho até aqui).
  int get boardStep {
    for (var i = _step; i >= 0; i--) {
      if (lesson.steps[i].board != null) return i;
    }
    return 0;
  }

  Board get board => lesson.steps[boardStep].board ?? const Board(nodes: []);

  bool get _checking => current.check != null && !_solved;

  /// O passo termina com opções (pergunta rápida ou menu final), mesmo que
  /// elas só apareçam quando o texto acabar de digitar.
  bool get asking => _checking || isLast;

  /// Opções na tela agora (vazio enquanto o texto digita ou sem pergunta).
  List<String> get options {
    if (typing) return const [];
    if (_checking) return current.check!.options;
    if (isLast) return endOptions;
    return const [];
  }

  ChoiceMark markOf(int index) {
    if (!_checking) return ChoiceMark.none;
    return _wrong.contains(index) ? ChoiceMark.wrong : ChoiceMark.none;
  }

  void tick(double dt) {
    if (_typewriter.tick(dt)) notifyListeners();
  }

  void skip() {
    if (_typewriter.skip()) notifyListeners();
  }

  /// Tecla de interagir: pula a digitação, confirma a opção ou avança.
  void advance() {
    if (typing) {
      skip();
    } else if (options.isNotEmpty) {
      choose(selected);
    } else {
      next();
    }
  }

  void next() {
    if (typing || _checking || isLast) return;
    _go(_step + 1);
  }

  void back() {
    if (_step == 0) return;
    _go(_step - 1);
  }

  void _go(int step) {
    _step = step;
    _feedback = null;
    _solved = false;
    _wrong.clear();
    selected = 0;
    _typewriter.restart(current.text);
    UiSounds.instance.play(UiSound.tab);
    notifyListeners();
  }

  void moveSelection(int delta) {
    final count = options.length;
    if (count == 0) return;
    var next = selected;
    for (var i = 0; i < count; i++) {
      next = (next + delta) % count;
      if (markOf(next) == ChoiceMark.none) break;
    }
    highlight(next);
  }

  void highlight(int index) {
    if (index == selected || index < 0 || index >= options.length) return;
    selected = index;
    UiSounds.instance.play(UiSound.move);
    notifyListeners();
  }

  void choose(int index) {
    if (typing) {
      skip();
      return;
    }
    if (index < 0 || index >= options.length) return;
    selected = index;
    final check = current.check;
    if (_checking && check != null) {
      if (_wrong.contains(index)) {
        UiSounds.instance.play(UiSound.error);
        return;
      }
      lastAnswerRight = index == check.answer;
      feedbackSerial++;
      if (lastAnswerRight) {
        _solved = true;
        _feedback = check.right;
        UiSounds.instance.play(UiSound.confirm);
      } else {
        _wrong.add(index);
        _feedback = check.wrong;
        selected = _firstOpen();
        UiSounds.instance.play(UiSound.error);
      }
      _typewriter.restart(_feedback!);
      notifyListeners();
      return;
    }
    if (!isLast) return;
    UiSounds.instance.play(UiSound.confirm);
    switch (index) {
      case 0:
        onFinish(bossAlreadyBeaten ? LessonEnd.quiz : LessonEnd.boss);
      case 1:
        _go(0);
      default:
        onFinish(LessonEnd.close);
    }
  }

  int _firstOpen() {
    for (var i = 0; i < options.length; i++) {
      if (!_wrong.contains(i)) return i;
    }
    return 0;
  }
}
