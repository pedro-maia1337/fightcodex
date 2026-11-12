// Roteiro e estado da conversa com um NPC do hub.

import 'package:flutter/foundation.dart';

import '../../shared/audio/ui_sounds.dart';
import 'typewriter.dart';

enum DialogAction {
  /// Aula com o professor (o hub resolve sozinho).
  learn,

  /// Prova do professor (o hub resolve sozinho).
  quiz,
  fightBinaryTreeBoss,
  fightLinkedListBoss,
  fightGraphsBoss,
  fightLogicBoss,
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
        'Quero uma aula de árvores binárias',
        DialogAction.learn,
      ),
      DialogOption(
        'Quero fazer a prova para ver se aprendi',
        DialogAction.quiz,
      ),
      DialogOption(
        'Quero enfrentar o boss da árvore binária',
        DialogAction.fightBinaryTreeBoss,
      ),
    ],
  ),
  'Theldo': NpcDialogScript(
    speaker: 'THELDO',
    role: 'PROFESSOR DE FUNDAMENTOS',
    portrait: 'assets/hub/npcs/theldo/theldo_portrait.png',
    text:
        'Olá! Eu sou o Theldo, professor de fundamentos de programação. Antes '
        'das estruturas de dados vem a base: if/else, for e while. '
        'Depois de passar na prova com nota 6, você pode enfrentar a Sentinela do Fluxo. '
        'O que você quer fazer?',
    options: [
      DialogOption(
        'Quero uma aula de fundamentos',
        DialogAction.learn,
      ),
      DialogOption(
        'Quero fazer a prova e enfrentar a Sentinela',
        DialogAction.quiz,
      ),
    ],
  ),
  'Ilo': NpcDialogScript(
    speaker: 'ILO',
    role: 'PROFESSOR DE LISTAS',
    portrait: 'assets/hub/npcs/ilo/ilo_portrait.png',
    text:
        'Olá! Eu sou o Ilo. Hoje o assunto é lista encadeada: cada nó '
        'guarda um valor e aponta para o próximo da fila. O que você quer fazer?',
    options: [
      DialogOption(
        'Quero uma aula de listas encadeadas',
        DialogAction.learn,
      ),
      DialogOption(
        'Quero fazer a prova para ver se aprendi',
        DialogAction.quiz,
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
        'Quero uma aula de grafos',
        DialogAction.learn,
      ),
      DialogOption(
        'Quero fazer a prova para ver se aprendi',
        DialogAction.quiz,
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

  final NpcDialogScript script;
  final void Function(DialogOption option) onChoose;

  late final Typewriter _typewriter = Typewriter(script.text);
  int selected;

  static int _firstEnabled(List<DialogOption> options) {
    final i = options.indexWhere((o) => o.enabled);
    return i < 0 ? 0 : i;
  }

  int get visibleChars => _typewriter.visibleChars;

  bool get typing => _typewriter.typing;

  void tick(double dt) {
    if (_typewriter.tick(dt)) notifyListeners();
  }

  void skip() {
    if (_typewriter.skip()) notifyListeners();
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
