// Roteiro e estado da conversa com um NPC do hub.

import 'package:flutter/foundation.dart';

import '../../shared/audio/ui_sounds.dart';

enum DialogAction {
  learnBinaryTree,
  binaryTreeQuiz,
  fightBinaryTreeBoss,
  learnLinkedList,
  linkedListQuiz,
  fightLinkedListBoss,
  learnGraphs,
  graphsQuiz,
  fightGraphsBoss,
}

class DialogOption {
  const DialogOption(this.label, this.action, {this.enabled = true});

  final String label;
  final DialogAction action;

  final bool enabled;
}

class NpcDialogScript {
  const NpcDialogScript({
    required this.speaker,
    this.role = '',
    required this.portrait,
    required this.text,
    required this.options,
  });

  final String speaker;
  final String role;

  final String portrait;
  final String text;
  final List<DialogOption> options;
}

const Map<String, NpcDialogScript> kNpcDialogs = {
  'Max': NpcDialogScript(
    speaker: 'MAX',
    role: 'PROFESSOR DE AEDS II',
    portrait: 'assets/hub/npcs/max/max_portrait.png',
    text:
        'Olá! Eu sou o Max, professor de AEDS II. Por aqui a gente '
        'aprende estruturas de dados na prática, e hoje o assunto é '
        'árvore binária. O que você quer fazer?',
    options: [
      DialogOption(
        'Quero aprender árvores binárias',
        DialogAction.learnBinaryTree,
        enabled: false,
      ),
      DialogOption(
        'Quero fazer um quiz para ver se eu aprendi',
        DialogAction.binaryTreeQuiz,
        enabled: false,
      ),
      DialogOption(
        'Quero enfrentar o boss da árvore binária',
        DialogAction.fightBinaryTreeBoss,
      ),
    ],
  ),
  'Theldo': NpcDialogScript(
    speaker: 'THELDO',
    portrait: 'assets/hub/npcs/theldo/theldo_portrait.png',
    text:
        'Olá! Eu sou o Theldo. Hoje o assunto é lista encadeada: cada nó '
        'guarda um valor e aponta para o próximo da fila. O que você quer fazer?',
    options: [
      DialogOption(
        'Quero aprender listas encadeadas',
        DialogAction.learnLinkedList,
        enabled: false,
      ),
      DialogOption(
        'Quero fazer um quiz para ver se eu aprendi',
        DialogAction.linkedListQuiz,
        enabled: false,
      ),
      DialogOption(
        'Quero enfrentar o boss da lista encadeada',
        DialogAction.fightLinkedListBoss,
      ),
    ],
  ),
  'Silvio': NpcDialogScript(
    speaker: 'SILVIO',
    role: 'PROFESSOR DE GRAFOS',
    portrait: 'assets/hub/npcs/silvio/silvio_portrait.png',
    text:
        'Olá! Eu sou o Silvio, professor de grafos. Vértices ligados por '
        'arestas modelam mapas, redes e até este campus. O que você quer fazer?',
    options: [
      DialogOption(
        'Quero aprender grafos',
        DialogAction.learnGraphs,
        enabled: false,
      ),
      DialogOption(
        'Quero fazer um quiz para ver se eu aprendi',
        DialogAction.graphsQuiz,
        enabled: false,
      ),
      DialogOption(
        'Quero enfrentar o boss dos grafos',
        DialogAction.fightGraphsBoss,
      ),
    ],
  ),
};

class NpcDialogController extends ChangeNotifier {
  NpcDialogController(this.script, {required this.onChoose})
      : selected = _firstEnabled(script.options);

  static const double charsPerSecond = 40;

  static const double _blipInterval = 0.1;

  final NpcDialogScript script;
  final void Function(DialogOption option) onChoose;

  double _typed = 0;
  double _sinceBlip = _blipInterval;
  int selected;

  static int _firstEnabled(List<DialogOption> options) {
    final i = options.indexWhere((o) => o.enabled);
    return i < 0 ? 0 : i;
  }

  int get visibleChars => _typed.floor().clamp(0, script.text.length);

  bool get typing => visibleChars < script.text.length;

  void tick(double dt) {
    if (!typing) return;
    final before = visibleChars;
    _typed += dt * charsPerSecond;
    _sinceBlip += dt;
    final now = visibleChars;
    if (now == before) return;
    if (_sinceBlip >= _blipInterval && script.text[now - 1] != ' ') {
      _sinceBlip = 0;
      UiSounds.instance.play(UiSound.tick);
    }
    notifyListeners();
  }

  void skip() {
    if (!typing) return;
    _typed = script.text.length.toDouble();
    notifyListeners();
  }

  void moveSelection(int delta) => highlight((selected + delta) % script.options.length);

  void highlight(int index) {
    if (typing || index == selected) return;
    selected = index;
    UiSounds.instance.play(UiSound.move);
    notifyListeners();
  }

  void confirm([int? index]) {
    if (typing) {
      skip();
      return;
    }
    if (index != null) {
      if (index < 0 || index >= script.options.length) return;
      selected = index;
      notifyListeners();
    }
    final option = script.options[selected];
    if (!option.enabled) {
      UiSounds.instance.play(UiSound.error);
      return;
    }
    UiSounds.instance.play(UiSound.confirm);
    onChoose(option);
  }
}
