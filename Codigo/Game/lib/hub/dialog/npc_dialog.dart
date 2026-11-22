// Roteiro e estado da conversa com um NPC do hub.

import 'package:flutter/foundation.dart';

import '../../shared/audio/ui_sounds.dart';
import '../quests/hub_quests.dart';
import '../time/hub_time.dart';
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

  /// Aceita uma mini-missão oferecida por um aluno.
  acceptQuest,

  /// Coleta o item de uma mini-missão com o NPC responsável (ex.: professor Silvio).
  collectQuestItem,

  /// Conclui a entrega de uma mini-missão e recebe moedas.
  completeQuest,

  /// Apenas encerra a conversa (NPCs alunos ou professor ainda bloqueado).
  close,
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
    this.itemIcon,
    this.itemLabel,
  });

  final String speaker;
  final String role;

  final String portrait;
  final String text;
  final List<DialogOption> options;
  final String? itemIcon;
  final String? itemLabel;
}

const Map<String, NpcDialogScript> kNpcDialogs = {
  'Max': NpcDialogScript(
    speaker: 'MAX',
    role: 'PROFESSOR DE AEDS II',
    portrait: 'assets/hub/npcs/max/max_portrait.png',
    text:
        'Olá! Eu sou o Max, professor de AEDS II. Por aqui a gente '
        'aprende estruturas de dados na prática, e hoje o assunto é '
        'árvore binária. Depois de passar na prova com nota 6, você enfrenta o boss. '
        'O que você quer fazer?',
    options: [
      DialogOption(
        'Quero uma aula de árvores binárias',
        DialogAction.learn,
      ),
      DialogOption(
        'Quero fazer a prova e enfrentar o boss da árvore',
        DialogAction.quiz,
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
        'guarda um valor e aponta para o próximo da fila. Depois de passar '
        'na prova com nota 6, você pode enfrentar o Vagoneiro. O que você quer fazer?',
    options: [
      DialogOption(
        'Quero uma aula de listas encadeadas',
        DialogAction.learn,
      ),
      DialogOption(
        'Quero fazer a prova e enfrentar o Vagoneiro',
        DialogAction.quiz,
      ),
    ],
  ),
  'Silvio': NpcDialogScript(
    speaker: 'SILVIO',
    role: 'PROFESSOR DE GRAFOS',
    portrait: 'assets/hub/npcs/silvio/silvio_portrait.png',
    text:
        'Olá! Eu sou o Silvio, professor de grafos. Vértices ligados por '
        'arestas modelam mapas, redes e até este campus. Depois de passar na '
        'prova com nota 6, você enfrenta o boss dos grafos. O que você quer fazer?',
    options: [
      DialogOption(
        'Quero uma aula de grafos',
        DialogAction.learn,
      ),
      DialogOption(
        'Quero fazer a prova e enfrentar o boss dos grafos',
        DialogAction.quiz,
      ),
    ],
  ),
  'Ane': NpcDialogScript(
    speaker: 'ANE',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/ane/ane_portrait.png',
    text:
        'Oi! Eu sou a Ane. Tô circulando pelo campus entre as aulas e a cantina. '
        'Boa sorte com os professores — cada um só libera a matéria depois que '
        'você passa no anterior!',
    options: [
      DialogOption('Até mais, Ane!', DialogAction.close),
    ],
  ),
  'Bruno': NpcDialogScript(
    speaker: 'BRUNO',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/bruno/bruno_portrait.png',
    text: 'E aí! Eu sou o Bruno. Se precisar de café ou de alguém pra revisar código, tô sempre por aqui.',
    options: [DialogOption('Valeu, Bruno!', DialogAction.close)],
  ),
  'Camila': NpcDialogScript(
    speaker: 'CAMILA',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/camila/camila_portrait.png',
    text: 'Oi! Eu sou a Camila. Minhas anotações de AEDS já ocupam dois cadernos inteiros!',
    options: [DialogOption('Bons estudos, Camila!', DialogAction.close)],
  ),
  'Daniel Alves': NpcDialogScript(
    speaker: 'DANIEL ALVES',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/daniel_alves/daniel_alves_portrait.png',
    text: 'Fala! Sou o Daniel Alves. Já deu uma passada no Theldo pra garantir a base de fundamentos?',
    options: [DialogOption('Valeu, Daniel!', DialogAction.close)],
  ),
  'Daniel Lacerda': NpcDialogScript(
    speaker: 'DANIEL LACERDA',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/daniel_lacerda/daniel_lacerda_portrait.png',
    text: 'Opa! Daniel Lacerda aqui. O campus tá movimentado hoje, bora resolver os desafios!',
    options: [DialogOption('Até mais, Daniel!', DialogAction.close)],
  ),
  'Felipe Guerzoni': NpcDialogScript(
    speaker: 'FELIPE GUERZONI',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/felipe_guerzoni/felipe_guerzoni_portrait.png',
    text: 'E aí, beleza? Sou o Felipe. Passando o dia caçando bug e tomando salgado na cantina.',
    options: [DialogOption('Boa sorte nos bugs, Felipe!', DialogAction.close)],
  ),
  'Gabriel Nogueira': NpcDialogScript(
    speaker: 'GABRIEL NOGUEIRA',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/gabriel_nogueira/gabriel_nogueira_portrait.png',
    text: 'Salve! Gabriel Nogueira na área. Tô trabalhando pesado no projeto de TI4 hoje!',
    options: [DialogOption('Mandou bem, Gabriel!', DialogAction.close)],
  ),
  'Guilherme': NpcDialogScript(
    speaker: 'GUILHERME',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/guilherme/guilherme_portrait.png',
    text: 'Opa! Eu sou o Guilherme. Entre uma aula e outra sempre dou uma revisada em árvores e grafos.',
    options: [DialogOption('Valeu, Guilherme!', DialogAction.close)],
  ),
  'Hector': NpcDialogScript(
    speaker: 'HECTOR',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/hector/hector_portrait.png',
    text: 'Fala! Eu sou o Hector. Tô focado em dominar cada estrutura de dados antes das provas!',
    options: [DialogOption('Boa, Hector!', DialogAction.close)],
  ),
  'Izabel': NpcDialogScript(
    speaker: 'IZABEL',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/izabel/izabel_portrait.png',
    text: 'Oi! Sou a Izabel. Adoro estudar em grupo no campus — fica bem mais leve encarar as provas!',
    options: [DialogOption('Até logo, Izabel!', DialogAction.close)],
  ),
  'Izadora': NpcDialogScript(
    speaker: 'IZADORA',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/izadora/izadora_portrait.png',
    text: 'Oiê! Eu sou a Izadora. Sem um café reforçado de manhã não tem algoritmo que compile!',
    options: [DialogOption('Concordo, Izadora!', DialogAction.close)],
  ),
  'Kaiky': NpcDialogScript(
    speaker: 'KAIKY',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/kaiky/kaiky_portrait.png',
    text:
        'Ei... você tem certeza que quer encarar essas matérias? Dizem que quem '
        'entra na prova do Theldo ou do Max sem dominar tudo nunca mais sai do laboratório!',
    options: [DialogOption('Credo, Kaiky! Vou me preparar...', DialogAction.close)],
  ),
  'Kayky': NpcDialogScript(
    speaker: 'KAYKY',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/kayky/kayky_portrait.png',
    text: 'E aí! Eu sou o Kayky. Ponteiros, recursão e listas encadeadas ficam tranquilos depois que você pega o jeito.',
    options: [DialogOption('Valeu pela dica, Kayky!', DialogAction.close)],
  ),
  'Marcos': NpcDialogScript(
    speaker: 'MARCOS',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/marcos/marcos_portrait.png',
    text: 'Salve! Marcos aqui. Se precisar testar alguma ideia nova no laboratório, só chamar.',
    options: [DialogOption('Fechado, Marcos!', DialogAction.close)],
  ),
  'Mateus Procopio': NpcDialogScript(
    speaker: 'MATEUS PROCOPIO',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/mateus_procopio/mateus_procopio_portrait.png',
    text: 'Opa! Sou o Mateus Procopio. A prova de grafos do Silvio é puxada, mas vale muito a pena!',
    options: [DialogOption('Valeu, Mateus!', DialogAction.close)],
  ),
  'Pedro Augusto': NpcDialogScript(
    speaker: 'PEDRO AUGUSTO',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/pedro_augusto/pedro_augusto_portrait.png',
    text: 'Opa! Pedro Augusto na área. Tô alternando entre o laboratório e a cantina hoje!',
    options: [DialogOption('Valeu, Pedro Augusto!', DialogAction.close)],
  ),
  'Pedro Italo': NpcDialogScript(
    speaker: 'PEDRO ITALO',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/pedro_italo/pedro_italo_portrait.png',
    text: 'E aí! Eu sou o Pedro Italo. Tô rodando o campus inteiro hoje entre o Santander, o Prédio 43 e o DCE.',
    options: [DialogOption('Até mais, Pedro Italo!', DialogAction.close)],
  ),
  'Rafael': NpcDialogScript(
    speaker: 'RAFAEL',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/rafael/rafael_portrait.png',
    text: 'Fala! Sou o Rafael. Acabei de sair do laboratório depois de finalmente corrigir um bug chato.',
    options: [DialogOption('Boa, Rafael!', DialogAction.close)],
  ),
  'Raphael Jamil': NpcDialogScript(
    speaker: 'RAPHAEL JAMIL',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/raphael_jamil/raphael_jamil_portrait.png',
    text: 'Fala! Sou o Raphael Jamil. Sempre pronto pra encarar código pesado, provas e os desafios da PUC!',
    options: [DialogOption('Valeu, Raphael Jamil!', DialogAction.close)],
  ),
  'Lucas Coelho': NpcDialogScript(
    speaker: 'LUCAS COELHO',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/lucas_coelho/lucas_coelho_portrait.png',
    text: 'E aí! Sou o Lucas Coelho. Tô sempre ligado nos horários do campus e pronto pra mandar bem nas provas!',
    options: [DialogOption('Boa, Lucas Coelho!', DialogAction.close)],
  ),
  'Vitin': NpcDialogScript(
    speaker: 'VITIN',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/vitin/vitin_portrait.png',
    text: 'Salve! Vitin na área. Bora zerar todas as fases dos professores e dominar o FightCodex!',
    options: [DialogOption('Bora, Vitin!', DialogAction.close)],
  ),
};

/// Falas da Ane de acordo com o período do dia no campus.
NpcDialogScript aneDialogFor(HubPeriod period) {
  final base = kNpcDialogs['Ane']!;
  final text = switch (period) {
    HubPeriod.morning =>
      'Bom dia! Tô correndo pro primeiro horário no Prédio 43 antes que o '
          'professor feche a chamada. Já falou com o Theldo hoje?',
    HubPeriod.lunch =>
      'Nossa, a fila da cantina tá enorme hoje! Pelo menos dá pra recarregar '
          'as energias antes das aulas da tarde.',
    HubPeriod.afternoon =>
      'Tô revisando algoritmos e estruturas de dados na biblioteca. '
          'Lista encadeada, árvore binária e grafos dão um nó na cabeça, né?',
    HubPeriod.sunset =>
      'Fim de tarde no campus é a melhor hora! Tô indo pro DCE encontrar o '
          'pessoal pra descansar um pouco depois de tanto código.',
    HubPeriod.night =>
      'Ainda pelo campus essa hora? Vim dar uma respirada no DCE depois da '
          'aula. Como tá seu progresso nas provas dos professores?',
  };
  return NpcDialogScript(
    speaker: base.speaker,
    role: base.role,
    portrait: base.portrait,
    text: text,
    options: base.options,
  );
}

/// Fala do professor quando o jogador ainda não venceu a fase anterior.
NpcDialogScript lockedProfessorDialog(NpcDialogScript teacher, String requirement) {
  return NpcDialogScript(
    speaker: teacher.speaker,
    role: teacher.role,
    portrait: teacher.portrait,
    text:
        'Calma aí! Antes de fazer a minha matéria, você precisa passar '
        'primeiro em $requirement. Volte aqui assim que concluir!',
    options: const [
      DialogOption('Entendi, vou lá primeiro!', DialogAction.close),
    ],
  );
}

/// Oferta de mini-missão por um aluno do campus.
NpcDialogScript questOfferDialog(NpcDialogScript base, HubQuest quest) {
  return NpcDialogScript(
    speaker: base.speaker,
    role: '${base.role} • MISSÃO',
    portrait: base.portrait,
    text: quest.offerText,
    itemIcon: quest.itemIcon,
    itemLabel: 'ITEM: ${quest.itemName.toUpperCase()}',
    options: [
      DialogOption(quest.acceptLabel, DialogAction.acceptQuest),
      const DialogOption('Agora não', DialogAction.close),
    ],
  );
}

/// Coleta do item de mini-missão com um NPC do campus (ex.: Silvio).
NpcDialogScript questPickupDialog(NpcDialogScript base, HubQuest quest) {
  return NpcDialogScript(
    speaker: base.speaker,
    role: '${base.role} • MISSÃO',
    portrait: base.portrait,
    text: quest.pickupText ?? 'Aqui está o item ${quest.itemName}. Pode levar para ${quest.target}!',
    itemIcon: quest.itemIcon,
    itemLabel: 'PEGAR: ${quest.itemName.toUpperCase()}',
    options: [
      DialogOption(quest.pickupLabel ?? 'Pegar ${quest.itemName}', DialogAction.collectQuestItem),
    ],
  );
}

/// Entrega de mini-missão com recompensa em moedas.
NpcDialogScript questDeliveryDialog(NpcDialogScript base, HubQuest quest) {
  return NpcDialogScript(
    speaker: base.speaker,
    role: '${base.role} • MISSÃO',
    portrait: base.portrait,
    text: quest.deliveryText,
    itemIcon: quest.itemIcon,
    itemLabel: 'ENTREGAR: ${quest.itemName.toUpperCase()}',
    options: [
      DialogOption(quest.deliverLabel, DialogAction.completeQuest),
    ],
  );
}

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
