// Missões universitárias em pixel art no mesmo estilo visual das Aulas
// (ChalkboardPainter + SpeechBox) e das Provas (DeskPainter + PaperPainter),
// com o protagonista ensinando e revisando algoritmos com os colegas da PUC.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/audio/ui_sounds.dart';
import '../../shared/fx/pixel_pen.dart';
import '../../shared/player/playable_character.dart';
import '../../shared/settings/game_settings.dart';
import '../dialog/npc_dialog.dart';
import '../dialog/speech_widgets.dart';
import '../hub_game.dart';
import '../lesson/chalkboard.dart';
import '../quiz/exam_paper.dart';
import 'hub_quests.dart';

enum UniversityTaskKind {
  /// Monitoria no quadro-negro animado (ChalkboardPainter + SpeechBox + diálogo Protagonista -> Colega).
  chalkboardTutor,

  /// Mesa de estudos e caderno pautado da PUC (DeskPainter + PaperPainter + retrato do colega).
  deskNotebook,
}

/// Recompensa em moedas ao resolver uma missão de ajuda (1 por período).
const int kTutoringRewardCoins = 15;

/// Missão de ajuda (monitoria) dentro de um prédio da PUC — 1 por período,
/// liberada após assistir à aula ou derrotar o boss do respectivo professor.
class TutoringMission {
  const TutoringMission({
    required this.id,
    required this.professorName,
    required this.phaseTier,
    required this.studentName,
    required this.buildingLabel,
    required this.subjectLabel,
    required this.kind,
    required this.askHelpText,
  });

  final String id;
  final String professorName;
  final int phaseTier;
  final String studentName;
  final String buildingLabel;
  final String subjectLabel;
  final UniversityTaskKind kind;
  final String askHelpText;
}

const List<TutoringMission> kTutoringMissions = [
  TutoringMission(
    id: 'tutor_logica',
    professorName: 'Felipe Belém',
    phaseTier: 0,
    studentName: 'Ane Madjarian',
    buildingLabel: 'BIBLIOTECA',
    subjectLabel: 'Lógica',
    kind: UniversityTaskKind.chalkboardTutor,
    askHelpText:
        'Ainda bem que você veio até a Biblioteca! Tô travada na tabela verdade de Lógica '
        'do Prof. Felipe Belém. Pode ir no quadro comigo completar o exemplo?',
  ),
  TutoringMission(
    id: 'tutor_linked_list',
    professorName: 'Ilo',
    phaseTier: 1,
    studentName: 'Daniel Alves',
    buildingLabel: 'PRÉDIO 43',
    subjectLabel: 'Listas Encadeadas',
    kind: UniversityTaskKind.deskNotebook,
    askHelpText:
        'Que bom te ver aqui no Prédio 43! Meu código de Lista Encadeada do Prof. Ilo '
        'entrou em loop infinito. Me ajuda a corrigir no caderno?',
  ),
  TutoringMission(
    id: 'tutor_binary_tree',
    professorName: 'Max',
    phaseTier: 2,
    studentName: 'Kaiky França',
    buildingLabel: 'PRÉDIO 34',
    subjectLabel: 'Árvore Binária',
    kind: UniversityTaskKind.chalkboardTutor,
    askHelpText:
        'Socorro! Tô aqui no Prédio 34 tentando entender Árvore Binária do Prof. Max '
        'e me perdi no percurso Em-Ordem. Me explica no quadro?',
  ),
  TutoringMission(
    id: 'tutor_grafos',
    professorName: 'Silvio',
    phaseTier: 3,
    studentName: 'Hector Braz',
    buildingLabel: 'DCE',
    subjectLabel: 'Grafos',
    kind: UniversityTaskKind.deskNotebook,
    askHelpText:
        'Salve! Tô revisando Grafos do Prof. Silvio aqui no DCE e travei na Busca em Largura. '
        'Dá uma força comigo aqui na mesa de estudos?',
  ),
];

TutoringMission? tutoringMissionForProfessor(String professorName) {
  for (final m in kTutoringMissions) {
    if (m.professorName == professorName) return m;
  }
  return null;
}

/// Escolhe o estilo de missão universitária conforme o item e o progresso do jogador.
UniversityTaskKind taskKindForQuest(HubQuest quest, {int beatenPhaseCount = 0}) {
  final icon = quest.itemIcon;
  if (icon.contains('apostila') || icon.contains('livro') || icon.contains('pendrive')) {
    return UniversityTaskKind.chalkboardTutor;
  }
  if (icon.contains('caderno') || icon.contains('carregador') || icon.contains('fone')) {
    return UniversityTaskKind.deskNotebook;
  }
  return (quest.id.hashCode.abs() + beatenPhaseCount).isEven
      ? UniversityTaskKind.chalkboardTutor
      : UniversityTaskKind.deskNotebook;
}

class UniversityTaskOverlay extends StatelessWidget {
  const UniversityTaskOverlay({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TutoringMission?>(
      valueListenable: game.activeTutoring,
      builder: (context, mission, _) {
        if (mission == null) return const SizedBox.shrink();
        return UniversityTaskDialog.forMission(
          key: ObjectKey(mission),
          mission: mission,
          onCancel: game.closeTutoringMission,
          onCompleted: game.completeTutoringMission,
        );
      },
    );
  }
}

class UniversityTaskDialog extends StatelessWidget {
  const UniversityTaskDialog({
    super.key,
    required this.quest,
    required this.onCancel,
    required this.onCompleted,
    this.kindOverride,
    this.beatenPhaseCount = 0,
  }) : mission = null;

  const UniversityTaskDialog.forMission({
    super.key,
    required TutoringMission this.mission,
    required this.onCancel,
    required this.onCompleted,
    this.kindOverride,
  })  : quest = null,
        beatenPhaseCount = 0;

  final HubQuest? quest;
  final TutoringMission? mission;
  final VoidCallback onCancel;
  final VoidCallback onCompleted;
  final UniversityTaskKind? kindOverride;
  final int beatenPhaseCount;

  @override
  Widget build(BuildContext context) {
    final kind = kindOverride ??
        mission?.kind ??
        taskKindForQuest(quest!, beatenPhaseCount: beatenPhaseCount);
    final studentName = mission?.studentName ?? quest!.target;
    final itemLabel = mission != null
        ? 'MONITORIA DE ${mission!.subjectLabel.toUpperCase()}'
        : quest!.itemName;
    final tier = mission?.phaseTier ?? beatenPhaseCount;

    return switch (kind) {
      UniversityTaskKind.chalkboardTutor => _ChalkboardTutorScene(
          studentName: studentName,
          phaseTier: tier,
          onCancel: onCancel,
          onCompleted: onCompleted,
        ),
      UniversityTaskKind.deskNotebook => _DeskNotebookScene(
          studentName: studentName,
          itemLabel: itemLabel,
          phaseTier: tier,
          onCancel: onCancel,
          onCompleted: onCompleted,
        ),
    };
  }
}

String _npcPortraitPath(String npcName) {
  final script = kNpcDialogs[npcName];
  if (script != null && script.portrait.isNotEmpty) {
    return script.portrait.startsWith('assets/') ? script.portrait : 'assets/hub/${script.portrait}';
  }
  return 'assets/hub/npcs/felipe_belem/felipe_belem_portrait.png';
}

// ===========================================================================
// CENA 1: MONITORIA NO QUADRO-NEGRO (ESTILO LESSON_OVERLAY + CHALKBOARD)
// ===========================================================================

class _ChalkLessonData {
  const _ChalkLessonData({
    required this.title,
    required this.professor,
    required this.introText,
    required this.step1Question,
    required this.step1Options,
    required this.step1Correct,
    required this.step2Question,
    required this.step2Options,
    required this.step2Correct,
    required this.thanksText,
    required this.boardIntro,
    required this.boardAfterStep1,
    required this.boardComplete,
  });

  final String title;
  final String professor;
  final String introText;
  final String step1Question;
  final List<String> step1Options;
  final int step1Correct;
  final String step2Question;
  final List<String> step2Options;
  final int step2Correct;
  final String thanksText;
  final Board boardIntro;
  final Board boardAfterStep1;
  final Board boardComplete;
}

const List<_ChalkLessonData> _kChalkLessons = [
  // 0: Lógica (Prof. Felipe Belém)
  _ChalkLessonData(
    title: 'MONITORIA · TABELA VERDADE (LÓGICA)',
    professor: 'PROF. FELIPE BELÉM',
    introText:
        'Calma! Eu vi isso na aula do Prof. Felipe Belém. Na implicação P -> Q, o único caso FALSO é quando P é V e Q é F. Vem no quadro completar comigo!',
    step1Question: 'Complete a célula [?] no quadro: quando P = V e Q = F, qual o valor de P -> Q?',
    step1Options: ['V (VERDADEIRO)', 'F (FALSO)', 'NULO'],
    step1Correct: 1,
    step2Question: 'Boa! Agora a última linha do quadro: qual o resultado de !(V && F)?',
    step2Options: ['F (FALSO)', 'V (VERDADEIRO)', 'ERRO'],
    step2Correct: 1,
    thanksText:
        'NOSSA, AGORA SIM EU ENTENDI! Ver a tabela verdade desenhada no quadro salvou minha prova. Valeu demais!',
    boardIntro: Board(
      nodes: [
        BoardNode('P', 0.22, 0.24, shape: BoardShape.cell, chalk: Chalk.yellow),
        BoardNode('Q', 0.48, 0.24, shape: BoardShape.cell, chalk: Chalk.yellow),
        BoardNode('P -> Q', 0.76, 0.24, shape: BoardShape.cell, chalk: Chalk.cyan),
        BoardNode('V', 0.22, 0.50, shape: BoardShape.cell),
        BoardNode('F', 0.48, 0.50, shape: BoardShape.cell),
        BoardNode('?', 0.76, 0.50, shape: BoardShape.cell, chalk: Chalk.pink),
        BoardNode('!(V && F)', 0.35, 0.78, shape: BoardShape.label, chalk: Chalk.white),
        BoardNode('?', 0.76, 0.78, shape: BoardShape.cell, chalk: Chalk.dim),
      ],
      walk: [5],
      note: 'CONDICIONAL: V -> F É O ÚNICO CASO FALSO',
    ),
    boardAfterStep1: Board(
      nodes: [
        BoardNode('P', 0.22, 0.24, shape: BoardShape.cell, chalk: Chalk.yellow),
        BoardNode('Q', 0.48, 0.24, shape: BoardShape.cell, chalk: Chalk.yellow),
        BoardNode('P -> Q', 0.76, 0.24, shape: BoardShape.cell, chalk: Chalk.cyan),
        BoardNode('V', 0.22, 0.50, shape: BoardShape.cell),
        BoardNode('F', 0.48, 0.50, shape: BoardShape.cell),
        BoardNode('F', 0.76, 0.50, shape: BoardShape.cell, chalk: Chalk.yellow),
        BoardNode('!(V && F)', 0.35, 0.78, shape: BoardShape.label, chalk: Chalk.white),
        BoardNode('?', 0.76, 0.78, shape: BoardShape.cell, chalk: Chalk.pink),
      ],
      walk: [7],
      note: 'AGORA RESOLVA A NEGAÇÃO !(V && F)',
    ),
    boardComplete: Board(
      nodes: [
        BoardNode('P', 0.22, 0.24, shape: BoardShape.cell, chalk: Chalk.yellow),
        BoardNode('Q', 0.48, 0.24, shape: BoardShape.cell, chalk: Chalk.yellow),
        BoardNode('P -> Q', 0.76, 0.24, shape: BoardShape.cell, chalk: Chalk.cyan),
        BoardNode('V', 0.22, 0.50, shape: BoardShape.cell),
        BoardNode('F', 0.48, 0.50, shape: BoardShape.cell),
        BoardNode('F', 0.76, 0.50, shape: BoardShape.cell, chalk: Chalk.yellow),
        BoardNode('!(V && F)', 0.35, 0.78, shape: BoardShape.label, chalk: Chalk.white),
        BoardNode('V', 0.76, 0.78, shape: BoardShape.cell, chalk: Chalk.cyan),
      ],
      walk: [3, 4, 5, 7],
      note: 'QUADRO COMPLETO · LÓGICA DOMINADA!',
    ),
  ),
  // 1: Listas Encadeadas (Prof. Ilo)
  _ChalkLessonData(
    title: 'MONITORIA · LISTA ENCADEADA',
    professor: 'PROF. ILO',
    introText:
        'O Prof. Ilo explicou isso hoje! Para inserir o nó [15] entre [10] e [20], primeiro ligamos novo->prox para não perder o resto da lista!',
    step1Question: 'No quadro, para onde devemos apontar novo->prox (nó 15) primeiro?',
    step1Options: ['PARA O NÓ 20', 'PARA NULL', 'PARA O NÓ 10'],
    step1Correct: 0,
    step2Question: 'Perfeito! E agora, para onde o ponteiro 10->prox deve apontar?',
    step2Options: ['PARA O NÓ 30', 'PARA O NOVO NÓ 15', 'PARA NULL'],
    step2Correct: 1,
    thanksText:
        'AGORA SIM FEZ SENTIDO! Eu sempre perdia a referência do nó 20. Muito obrigado por desenhar no quadro!',
    boardIntro: Board(
      nodes: [
        BoardNode('10', 0.14, 0.36, shape: BoardShape.box, chalk: Chalk.white),
        BoardNode('20', 0.54, 0.36, shape: BoardShape.box, chalk: Chalk.white),
        BoardNode('30', 0.86, 0.36, shape: BoardShape.box, chalk: Chalk.white),
        BoardNode('15', 0.34, 0.78, shape: BoardShape.box, chalk: Chalk.pink),
      ],
      edges: [
        BoardEdge(0, 1, chalk: Chalk.cyan),
        BoardEdge(1, 2, chalk: Chalk.cyan),
      ],
      walk: [3],
      note: 'PASSO 1: LIGAR NOVO NÓ (15) AO RESTO DA LISTA',
    ),
    boardAfterStep1: Board(
      nodes: [
        BoardNode('10', 0.14, 0.36, shape: BoardShape.box, chalk: Chalk.yellow),
        BoardNode('20', 0.54, 0.36, shape: BoardShape.box, chalk: Chalk.white),
        BoardNode('30', 0.86, 0.36, shape: BoardShape.box, chalk: Chalk.white),
        BoardNode('15', 0.34, 0.78, shape: BoardShape.box, chalk: Chalk.cyan),
      ],
      edges: [
        BoardEdge(3, 1, chalk: Chalk.yellow, label: 'prox'),
        BoardEdge(1, 2, chalk: Chalk.cyan),
      ],
      walk: [0, 3],
      note: 'PASSO 2: ATUALIZAR 10->prox PARA O NOVO NÓ',
    ),
    boardComplete: Board(
      nodes: [
        BoardNode('10', 0.14, 0.36, shape: BoardShape.box, chalk: Chalk.cyan),
        BoardNode('20', 0.54, 0.36, shape: BoardShape.box, chalk: Chalk.cyan),
        BoardNode('30', 0.86, 0.36, shape: BoardShape.box, chalk: Chalk.cyan),
        BoardNode('15', 0.34, 0.78, shape: BoardShape.box, chalk: Chalk.yellow),
      ],
      edges: [
        BoardEdge(0, 3, chalk: Chalk.yellow, label: 'prox'),
        BoardEdge(3, 1, chalk: Chalk.yellow),
        BoardEdge(1, 2, chalk: Chalk.cyan),
      ],
      walk: [0, 3, 1, 2],
      note: 'LISTA ENCADEADA COMPLETA: 10 -> 15 -> 20 -> 30',
    ),
  ),
  // 2: Árvore Binária (Prof. Max)
  _ChalkLessonData(
    title: 'MONITORIA · ÁRVORE BINÁRIA (BST)',
    professor: 'PROF. MAX',
    introText:
        'Na aula do Prof. Max vimos a regra da BST: valores menores que a raiz ficam à esquerda e maiores à direita. Vamos completar a árvore no quadro!',
    step1Question: 'Queremos inserir o valor 35 na árvore com raiz 50 e filho 25. Onde o 35 entra?',
    step1Options: ['À ESQUERDA DO 25', 'À DIREITA DO 25', 'À DIREITA DO 75'],
    step1Correct: 1,
    step2Question: 'Isso! E qual percurso imprime todos os nós em ordem crescente (25, 35, 50, 75)?',
    step2Options: ['PRÉ-ORDEM', 'EM-ORDEM (ESQ-RAIZ-DIR)', 'PÓS-ORDEM'],
    step2Correct: 1,
    thanksText:
        'PERFEITO! Olhando a árvore desenhada no quadro ficou muito fácil lembrar a regra da BST. Valeu!',
    boardIntro: Board(
      nodes: [
        BoardNode('50', 0.50, 0.22, shape: BoardShape.circle, chalk: Chalk.yellow),
        BoardNode('25', 0.28, 0.54, shape: BoardShape.circle, chalk: Chalk.cyan),
        BoardNode('75', 0.72, 0.54, shape: BoardShape.circle, chalk: Chalk.cyan),
        BoardNode('?', 0.40, 0.84, shape: BoardShape.circle, chalk: Chalk.pink),
      ],
      edges: [
        BoardEdge(0, 1),
        BoardEdge(0, 2),
        BoardEdge(1, 3, chalk: Chalk.pink),
      ],
      walk: [0, 1, 3],
      note: 'INSERIR 35: MENOR QUE 50, MAIOR QUE 25',
    ),
    boardAfterStep1: Board(
      nodes: [
        BoardNode('50', 0.50, 0.22, shape: BoardShape.circle, chalk: Chalk.yellow),
        BoardNode('25', 0.28, 0.54, shape: BoardShape.circle, chalk: Chalk.cyan),
        BoardNode('75', 0.72, 0.54, shape: BoardShape.circle, chalk: Chalk.cyan),
        BoardNode('35', 0.40, 0.84, shape: BoardShape.circle, chalk: Chalk.yellow),
      ],
      edges: [
        BoardEdge(0, 1),
        BoardEdge(0, 2),
        BoardEdge(1, 3, chalk: Chalk.yellow),
      ],
      walk: [1, 3, 0, 2],
      note: 'QUAL PERCURSO VISITA: 25 -> 35 -> 50 -> 75?',
    ),
    boardComplete: Board(
      nodes: [
        BoardNode('50', 0.50, 0.22, shape: BoardShape.circle, chalk: Chalk.yellow),
        BoardNode('25', 0.28, 0.54, shape: BoardShape.circle, chalk: Chalk.cyan),
        BoardNode('75', 0.72, 0.54, shape: BoardShape.circle, chalk: Chalk.cyan),
        BoardNode('35', 0.40, 0.84, shape: BoardShape.circle, chalk: Chalk.cyan),
      ],
      edges: [
        BoardEdge(0, 1, chalk: Chalk.cyan),
        BoardEdge(0, 2, chalk: Chalk.cyan),
        BoardEdge(1, 3, chalk: Chalk.yellow),
      ],
      walk: [1, 3, 0, 2],
      note: 'EM-ORDEM CONCLUÍDO: 25, 35, 50, 75!',
    ),
  ),
  // 3: Grafos (Prof. Silvio)
  _ChalkLessonData(
    title: 'MONITORIA · GRAFOS E DIJKSTRA',
    professor: 'PROF. SILVIO',
    introText:
        'O Prof. Silvio ensinou Dijkstra no quadro: sempre comparamos o caminho acumulado dist[u] + peso com dist[v] para achar a menor rota!',
    step1Question: 'No grafo do quadro, qual o custo total do menor caminho de A até D?',
    step1Options: ['9 (DIRETO A -> D)', '7 (A -> B -> D)', '3 (SÓ ATÉ B)'],
    step1Correct: 1,
    step2Question: 'Certo! No relaxamento da aresta (B, D), atualizamos dist[D] quando:',
    step2Options: ['dist[B] + peso < dist[D]', 'dist[B] + peso > dist[D]', 'dist[B] == 0'],
    step2Correct: 0,
    thanksText:
        'SENSACIONAL! Com o grafo desenhado a giz no quadro entendi o relaxamento do Dijkstra na hora. Obrigado!',
    boardIntro: Board(
      nodes: [
        BoardNode('A', 0.16, 0.52, shape: BoardShape.circle, chalk: Chalk.yellow),
        BoardNode('B', 0.50, 0.24, shape: BoardShape.circle, chalk: Chalk.cyan),
        BoardNode('D', 0.84, 0.52, shape: BoardShape.circle, chalk: Chalk.pink),
      ],
      edges: [
        BoardEdge(0, 1, label: '3', chalk: Chalk.cyan),
        BoardEdge(1, 2, label: '4', chalk: Chalk.cyan),
        BoardEdge(0, 2, label: '9', chalk: Chalk.dim, bend: 0.22),
      ],
      walk: [0, 1, 2],
      note: 'QUAL O MENOR CAMINHO DE A ATÉ D?',
    ),
    boardAfterStep1: Board(
      nodes: [
        BoardNode('A:0', 0.16, 0.52, shape: BoardShape.circle, chalk: Chalk.yellow),
        BoardNode('B:3', 0.50, 0.24, shape: BoardShape.circle, chalk: Chalk.yellow),
        BoardNode('D:7', 0.84, 0.52, shape: BoardShape.circle, chalk: Chalk.cyan),
      ],
      edges: [
        BoardEdge(0, 1, label: '3', chalk: Chalk.yellow),
        BoardEdge(1, 2, label: '4', chalk: Chalk.yellow),
        BoardEdge(0, 2, label: '9', chalk: Chalk.dim, bend: 0.22),
      ],
      walk: [0, 1, 2],
      note: 'RELAXAMENTO: 3 + 4 = 7 < 9',
    ),
    boardComplete: Board(
      nodes: [
        BoardNode('A:0', 0.16, 0.52, shape: BoardShape.circle, chalk: Chalk.cyan),
        BoardNode('B:3', 0.50, 0.24, shape: BoardShape.circle, chalk: Chalk.cyan),
        BoardNode('D:7', 0.84, 0.52, shape: BoardShape.circle, chalk: Chalk.yellow),
      ],
      edges: [
        BoardEdge(0, 1, label: '3', chalk: Chalk.yellow),
        BoardEdge(1, 2, label: '4', chalk: Chalk.yellow),
        BoardEdge(0, 2, label: '9', chalk: Chalk.dim, bend: 0.22),
      ],
      walk: [0, 1, 2],
      note: 'DIJKSTRA CONCLUÍDO · MENOR ROTA = 7!',
    ),
  ),
];

class _ChalkboardTutorScene extends StatefulWidget {
  const _ChalkboardTutorScene({
    required this.studentName,
    required this.phaseTier,
    required this.onCancel,
    required this.onCompleted,
  });

  final String studentName;
  final int phaseTier;
  final VoidCallback onCancel;
  final VoidCallback onCompleted;

  @override
  State<_ChalkboardTutorScene> createState() => _ChalkboardTutorSceneState();
}

class _ChalkboardTutorSceneState extends State<_ChalkboardTutorScene> with TickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  )..forward();

  final ValueNotifier<double> _clock = ValueNotifier(0);
  late final Ticker _ticker;

  // 0 = intro protagonista, 1 = passo 1 no quadro, 2 = passo 2 no quadro, 3 = agradecimento colega
  int _stage = 0;
  double _boardShownAt = 0;
  int? _wrongIndex;
  int _hovered = 0;
  Timer? _doneTimer;

  _ChalkLessonData get _data =>
      _kChalkLessons[widget.phaseTier.clamp(0, _kChalkLessons.length - 1)];

  Board get _board => switch (_stage) {
        0 || 1 => _data.boardIntro,
        2 => _data.boardAfterStep1,
        _ => _data.boardComplete,
      };

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) => _clock.value = elapsed.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _doneTimer?.cancel();
    _ticker.dispose();
    _clock.dispose();
    _entry.dispose();
    super.dispose();
  }

  void _advanceIntroOrFinish() {
    if (_stage == 0) {
      UiSounds.instance.play(UiSound.confirm);
      setState(() {
        _stage = 1;
        _boardShownAt = _clock.value;
      });
    } else if (_stage == 3) {
      UiSounds.instance.play(UiSound.confirm);
      widget.onCompleted();
    }
  }

  void _choose(int index) {
    final correct = _stage == 1 ? _data.step1Correct : _data.step2Correct;
    if (index == correct) {
      UiSounds.instance.play(UiSound.confirm);
      setState(() {
        _wrongIndex = null;
        _stage++;
        _boardShownAt = _clock.value;
      });
    } else {
      UiSounds.instance.play(UiSound.error);
      setState(() => _wrongIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hero = SelectedCharacterService.instance.current;
    final classmate = widget.studentName;
    final isClassmateSpeaking = _stage == 3;
    final speaker = isClassmateSpeaking ? classmate.toUpperCase() : hero.name.toUpperCase();
    final role = isClassmateSpeaking
        ? 'COLEGA DA PUC'
        : 'ENSINANDO ${classmate.toUpperCase()}';
    final portrait = isClassmateSpeaking
        ? _npcPortraitPath(classmate)
        : (hero.portraitAsset ?? _npcPortraitPath(classmate));

    final speechText = switch (_stage) {
      0 => _data.introText,
      1 => _wrongIndex != null
          ? 'Quase! Releia o quadro e tente outra opção para completar o giz.'
          : _data.step1Question,
      2 => _wrongIndex != null
          ? 'Hmm, não é essa ainda! Olhe a dica no pé do quadro e tente de novo.'
          : _data.step2Question,
      _ => _data.thanksText,
    };

    final options = switch (_stage) {
      1 => _data.step1Options,
      2 => _data.step2Options,
      _ => const <String>[],
    };

    return Material(
      color: Colors.transparent,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final h = box.maxHeight;
          final s = math.min(w / 1280, h / 720);
          final margin = 24 * s;
          final boxH = 196 * s;
          final boardW = math.min(860 * s, w - margin * 2);
          final boardH = math.min(460 * s, h - boxH - margin * 2 - 40 * s);
          final boardLeft = margin + 16 * s;
          final boardTop = 28 * s;
          final optionsW = 450 * s;

          return AnimatedBuilder(
            animation: _entry,
            builder: (context, _) {
              final t = Curves.easeOutCubic.transform(_entry.value);
              return Stack(
                key: const Key('university-task-dialog'),
                children: [
                  Positioned.fill(
                    child: Opacity(
                      opacity: t,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xCC050B18), Color(0xF0050B18)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: margin + 24 * s + (1 - t) * 240 * s,
                    bottom: margin + boxH * 0.42,
                    height: h * 0.48,
                    child: Opacity(
                      opacity: t,
                      child: Image.asset(
                        portrait,
                        key: Key('chalk-portrait-${isClassmateSpeaking ? 'npc' : 'hero'}'),
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.none,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  Positioned(
                    left: boardLeft,
                    top: boardTop - (1 - t) * 60 * s,
                    width: boardW,
                    height: boardH,
                    child: Opacity(
                      opacity: t,
                      child: CustomPaint(
                        key: const Key('task-chalkboard-canvas'),
                        painter: ChalkboardPainter(
                          board: _board,
                          title: _data.title,
                          step: _stage.clamp(0, 3),
                          steps: 4,
                          clock: _clock,
                          shownAt: _boardShownAt,
                        ),
                      ),
                    ),
                  ),
                  if (_stage == 3)
                    Positioned(
                      left: boardLeft + boardW - 220 * s,
                      top: boardTop + 42 * s,
                      child: Transform.rotate(
                        angle: -0.14,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 8 * s),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFF4ADE80), width: math.max(2, 3 * s)),
                            color: const Color(0x334ADE80),
                          ),
                          child: Text(
                            'ENSINADO!',
                            style: pixelText(math.max(11, 16 * s), const Color(0xFF4ADE80)),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: margin,
                    right: margin,
                    bottom: margin - (1 - t) * (boxH + margin),
                    height: boxH,
                    child: SpeechBox(
                      key: const Key('chalk-speech-box'),
                      speaker: speaker,
                      role: role,
                      text: speechText,
                      visibleChars: speechText.length,
                      s: s,
                      onTap: options.isEmpty ? _advanceIntroOrFinish : () {},
                      hints: SpeechHints(
                        s: s,
                        onClose: widget.onCancel,
                        touchHint: options.isNotEmpty
                            ? 'TOQUE NA RESPOSTA NO QUADRO'
                            : (_stage == 3 ? 'TOQUE PARA CONCLUIR' : 'TOQUE PARA IR AO QUADRO'),
                        labels: [
                          if (options.isNotEmpty) ('CLIQUE', 'COMPLETAR QUADRO')
                          else ('CLIQUE', _stage == 3 ? 'CONCLUIR' : 'IR AO QUADRO'),
                        ],
                      ),
                      sideWidth: options.isEmpty ? 260 * s : optionsW,
                      side: options.isEmpty
                          ? Center(
                              child: ChoiceTile(
                                key: Key(_stage == 0 ? 'chalk-start-btn' : 'chalk-finish-btn'),
                                index: 0,
                                label: _stage == 0 ? 'IR AO QUADRO' : 'CONCLUIR (+$kTutoringRewardCoins MOEDAS)',
                                selected: true,
                                height: 42,
                                s: s,
                                onHover: () {},
                                onTap: _advanceIntroOrFinish,
                              ),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                for (var i = 0; i < options.length; i++) ...[
                                  if (i > 0) SizedBox(height: 6 * s),
                                  ChoiceTile(
                                    key: Key('chalk-opt-$_stage-$i'),
                                    index: i,
                                    label: options[i],
                                    selected: _hovered == i,
                                    mark: _wrongIndex == i ? ChoiceMark.wrong : ChoiceMark.none,
                                    height: 36,
                                    s: s,
                                    onHover: () => setState(() => _hovered = i),
                                    onTap: () => _choose(i),
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

// ===========================================================================
// CENA 2: MESA DE ESTUDOS & CADERNO DA PUC (ESTILO QUIZ_OVERLAY + EXAM_PAPER)
// ===========================================================================

class _NotebookExercise {
  const _NotebookExercise({
    required this.subject,
    required this.professor,
    required this.heroHint,
    required this.prompt,
    required this.codeBlock,
    required this.options,
    required this.correctIndex,
    required this.npcReaction,
  });

  final String subject;
  final String professor;
  final String heroHint;
  final String prompt;
  final String codeBlock;
  final List<String> options;
  final int correctIndex;
  final String npcReaction;
}

const List<_NotebookExercise> _kNotebookExercises = [
  _NotebookExercise(
    subject: 'LÓGICA PROPOSICIONAL',
    professor: 'PROF. FELIPE BELÉM',
    heroHint: 'Lembra da aula do Felipe Belém: para aprovar precisa de nota E frequência!',
    prompt: 'Corrija o operador lógico no algoritmo de aprovação da PUC:',
    codeBlock: 'if (nota >= 60 || freq >= 75) {\n  aprovado = true;\n}',
    options: [
      'Trocar || por && na condição',
      'Trocar >= por < na nota',
      'Remover o bloco if inteiro',
    ],
    correctIndex: 0,
    npcReaction: 'BOA! Com && passou em todos os testes do caderno. Valeu demais!',
  ),
  _NotebookExercise(
    subject: 'LISTAS ENCADEADAS',
    professor: 'PROF. ILO',
    heroHint: 'Sem avançar o ponteiro p dentro do while, a lista entra em loop infinito!',
    prompt: 'Complete a linha que falta para percorrer todos os nós da lista:',
    codeBlock: 'while (p != NULL) {\n  imprimir(p->valor);\n  // [ ??? ]\n}',
    options: [
      'p = NULL;',
      'p = p->prox;',
      'p = cabeca;',
    ],
    correctIndex: 1,
    npcReaction: 'AGORA SIM! O laço percorre a lista inteira sem travar. Obrigado!',
  ),
  _NotebookExercise(
    subject: 'ÁRVORE BINÁRIA (BST)',
    professor: 'PROF. MAX',
    heroHint: 'Na recursão em árvores, sempre teste se o nó é NULL antes de acessar valor!',
    prompt: 'Qual caso base evita erro de memória ao buscar na Árvore Binária?',
    codeBlock: 'bool buscar(No* no, int x) {\n  // [ ??? ]\n  if (no->valor == x) return true;\n}',
    options: [
      'if (no == NULL) return false;',
      'if (no != NULL) return true;',
      'no = no->esq;',
    ],
    correctIndex: 0,
    npcReaction: 'GENIAL! O caso base no topo eliminou o crash na hora. Valeu!',
  ),
  _NotebookExercise(
    subject: 'GRAFOS & BUSCA',
    professor: 'PROF. SILVIO',
    heroHint: 'Na Busca em Largura (BFS) visitamos camada por camada usando uma FILA!',
    prompt: 'Qual estrutura garante a ordem por camadas na BFS ensinada pelo Prof. Silvio?',
    codeBlock: 'while (!estrutura.vazia()) {\n  u = /* remover próximo */;\n}',
    options: [
      'Fila (FIFO · desenfileirar)',
      'Pilha (LIFO · desempilhar)',
      'Vetor sem ordenação',
    ],
    correctIndex: 0,
    npcReaction: 'PERFEITO! Trocando para fila a BFS achou o menor caminho em saltos!',
  ),
];

class _DeskNotebookScene extends StatefulWidget {
  const _DeskNotebookScene({
    required this.studentName,
    required this.itemLabel,
    required this.phaseTier,
    required this.onCancel,
    required this.onCompleted,
  });

  final String studentName;
  final String itemLabel;
  final int phaseTier;
  final VoidCallback onCancel;
  final VoidCallback onCompleted;

  @override
  State<_DeskNotebookScene> createState() => _DeskNotebookSceneState();
}

class _DeskNotebookSceneState extends State<_DeskNotebookScene> with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..forward();

  int? _picked;
  bool _solved = false;

  _NotebookExercise get _ex =>
      _kNotebookExercises[widget.phaseTier.clamp(0, _kNotebookExercises.length - 1)];

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  TextStyle _ink(double size, {Color color = ExamColors.ink, double height = 1.45}) =>
      TextStyle(fontFamily: 'PressStart2P', fontSize: size, color: color, height: height);

  void _selectOption(int index) {
    if (_solved) return;
    setState(() => _picked = index);
    if (index == _ex.correctIndex) {
      UiSounds.instance.play(UiSound.confirm);
      setState(() => _solved = true);
    } else {
      UiSounds.instance.play(UiSound.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hero = SelectedCharacterService.instance.current;
    final classmate = widget.studentName;
    final portrait = _npcPortraitPath(classmate);
    final bubbleText = _solved
        ? _ex.npcReaction
        : (_picked != null && _picked != _ex.correctIndex
            ? 'Hmm, acho que não é essa... tenta olhar a dica de novo!'
            : '${hero.name}: "${_ex.heroHint}"');

    return Material(
      color: Colors.transparent,
      child: LayoutBuilder(
        builder: (context, box) {
          final s = math.min(box.maxWidth / 1280, box.maxHeight / 720);
          final u = 3 * s;
          final origin = Offset((box.maxWidth - 1280 * s) / 2, (box.maxHeight - 720 * s) / 2);
          Rect at(double x, double y, double w, double h) =>
              Rect.fromLTWH(origin.dx + x * s, origin.dy + y * s, w * s, h * s);

          final sheet = at(100, 24, 780, 632);
          final bubble = at(910, 120, 320, 165);
          final actionBtn = at(910, 310, 320, 66);

          return AnimatedBuilder(
            animation: _entry,
            builder: (context, _) {
              final t = Curves.easeOutCubic.transform(_entry.value);
              final rise = (1 - t) * 140 * s;
              return Opacity(
                opacity: t,
                child: Stack(
                  key: const Key('university-task-dialog'),
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        key: const Key('task-desk-canvas'),
                        painter: DeskPainter(u: u, origin: origin),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: sheet.translate(0, rise),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: PaperPainter(u: u, marginX: 56 * s)),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(76 * s, 26 * s, 44 * s, 22 * s),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'PUC MINAS · CADERNO DE ESTUDOS',
                                  style: _ink(8 * s, color: ExamColors.inkMuted),
                                ),
                                SizedBox(height: 8 * s),
                                Text(
                                  'MISSÃO · ${_ex.subject}',
                                  style: _ink(14 * s),
                                ),
                                SizedBox(height: 8 * s),
                                Wrap(
                                  spacing: 20 * s,
                                  children: [
                                    Text('COLEGA: ${classmate.toUpperCase()}', style: _ink(8 * s, color: ExamColors.inkMuted)),
                                    Text('REF.: ${_ex.professor}', style: _ink(8 * s, color: ExamColors.inkMuted)),
                                  ],
                                ),
                                SizedBox(height: 10 * s),
                                Container(height: u, color: ExamColors.ink),
                                SizedBox(height: u),
                                Container(height: u, color: ExamColors.ink),
                                SizedBox(height: 16 * s),
                                Text(_ex.prompt, style: _ink(11 * s, height: 1.7)),
                                SizedBox(height: 14 * s),
                                Container(
                                  padding: EdgeInsets.all(14 * s),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE7DEC4),
                                    border: Border.all(color: ExamColors.paperEdge, width: u),
                                  ),
                                  child: Text(
                                    _ex.codeBlock,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: math.max(10, 16 * s),
                                      fontWeight: FontWeight.bold,
                                      color: ExamColors.ink,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                                SizedBox(height: 18 * s),
                                for (var i = 0; i < _ex.options.length; i++) ...[
                                  if (i > 0) SizedBox(height: 10 * s),
                                  _DeskChoiceRow(
                                    key: Key('desk-opt-$i'),
                                    letter: const ['A', 'B', 'C'][i],
                                    text: _ex.options[i],
                                    marked: _picked == i,
                                    correct: _solved && i == _ex.correctIndex,
                                    wrong: _picked == i && i != _ex.correctIndex,
                                    s: s,
                                    u: u,
                                    onTap: () => _selectOption(i),
                                  ),
                                ],
                                const Spacer(),
                                Row(
                                  children: [
                                    Text(
                                      widget.itemLabel.toUpperCase(),
                                      style: _ink(8 * s, color: ExamColors.inkMuted),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: widget.onCancel,
                                      child: Text(
                                        GameSettings.instance.touchControlsVisible ? 'SAIR' : 'ESC SAIR',
                                        key: const Key('university-task-close'),
                                        style: _ink(9 * s, color: ExamColors.red),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (_solved)
                            Positioned(
                              right: 36 * s,
                              top: 26 * s,
                              child: Transform.rotate(
                                angle: -0.16,
                                child: Container(
                                  padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 8 * s),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: ExamColors.cardInk, width: u * 1.2),
                                    color: const Color(0x333E7A55),
                                  ),
                                  child: Text(
                                    'FEITO!',
                                    style: _ink(15 * s, color: ExamColors.cardInk),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Positioned.fromRect(
                      rect: bubble,
                      child: _DeskSpeechBubble(
                        speaker: _solved ? classmate.toUpperCase() : hero.name.toUpperCase(),
                        text: bubbleText,
                        s: s,
                        u: u,
                      ),
                    ),
                    if (_solved)
                      Positioned.fromRect(
                        rect: actionBtn,
                        child: GestureDetector(
                          onTap: () {
                            UiSounds.instance.play(UiSound.confirm);
                            widget.onCompleted();
                          },
                          child: Container(
                            key: const Key('desk-finish-btn'),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: ExamColors.card,
                              border: Border.all(color: ExamColors.cardInk, width: u * 1.2),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0x66000000),
                                  offset: Offset(u * 2, u * 2),
                                ),
                              ],
                            ),
                            child: Text(
                              'ENTREGAR (+$kTutoringRewardCoins MOEDAS)',
                              style: _ink(9.5 * s, color: ExamColors.cardInk),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      right: origin.dx + 28 * s - (1 - t) * 180 * s,
                      bottom: origin.dy - 20 * s,
                      height: 290 * s,
                      child: Image.asset(
                        portrait,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.none,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _DeskChoiceRow extends StatelessWidget {
  const _DeskChoiceRow({
    super.key,
    required this.letter,
    required this.text,
    required this.marked,
    required this.correct,
    required this.wrong,
    required this.s,
    required this.u,
    required this.onTap,
  });

  final String letter;
  final String text;
  final bool marked;
  final bool correct;
  final bool wrong;
  final double s;
  final double u;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = correct
        ? const Color(0x553E7A55)
        : wrong
            ? const Color(0x33C8323C)
            : marked
                ? ExamColors.highlight
                : Colors.transparent;
    final borderColor = correct
        ? ExamColors.cardInk
        : wrong
            ? ExamColors.red
            : ExamColors.paperEdge;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 10 * s),
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: borderColor, width: u),
          ),
          child: Row(
            children: [
              Container(
                width: 26 * s,
                height: 26 * s,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: marked ? ExamColors.ink : ExamColors.paperShade,
                  border: Border.all(color: ExamColors.ink, width: u * 0.8),
                ),
                child: Text(
                  letter,
                  style: TextStyle(
                    fontFamily: 'PressStart2P',
                    fontSize: 9.5 * s,
                    color: marked ? ExamColors.paper : ExamColors.ink,
                  ),
                ),
              ),
              SizedBox(width: 12 * s),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontFamily: 'PressStart2P',
                    fontSize: 9.5 * s,
                    color: wrong ? ExamColors.red : ExamColors.ink,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeskSpeechBubble extends StatelessWidget {
  const _DeskSpeechBubble({
    required this.speaker,
    required this.text,
    required this.s,
    required this.u,
  });

  final String speaker;
  final String text;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PixelBubblePainter(u: u),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16 * s, 14 * s, 16 * s, 20 * s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              speaker,
              style: TextStyle(
                fontFamily: 'PressStart2P',
                fontSize: 8.5 * s,
                color: ExamColors.cardInk,
              ),
            ),
            SizedBox(height: 8 * s),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: 8.5 * s,
                  color: ExamColors.ink,
                  height: 1.6,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PixelBubblePainter extends CustomPainter {
  const _PixelBubblePainter({required this.u});

  final double u;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = PixelPen(u);
    final body = Rect.fromLTWH(0, 0, size.width, size.height - u * 4);
    canvas.drawRect(body.translate(u * 2, u * 2), Paint()..color = const Color(0x55000000));
    canvas.drawRect(body, Paint()..color = ExamColors.paper);
    pen.rect(Rect.fromLTWH(body.left, body.top, body.width, u));
    pen.rect(Rect.fromLTWH(body.left, body.bottom - u, body.width, u));
    pen.rect(Rect.fromLTWH(body.left, body.top, u, body.height));
    pen.rect(Rect.fromLTWH(body.right - u, body.top, u, body.height));
    // Rabicho do balão apontando para o retrato abaixo.
    pen.rect(Rect.fromLTWH(body.right - u * 16, body.bottom, u * 4, u * 3));
    pen.flush(canvas, Paint()..color = ExamColors.ink);
  }

  @override
  bool shouldRepaint(covariant _PixelBubblePainter old) => old.u != u;
}
