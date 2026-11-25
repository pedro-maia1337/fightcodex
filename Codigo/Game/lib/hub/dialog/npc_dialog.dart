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

  /// Abre a monitoria em pixel art (quadro-negro ou caderno) com um colega dentro de um prédio.
  startTutoring,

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
        'Olá! Eu sou o Max, professor de AEDS II. Você pode assistir à aula de '
        'árvore binária ou ir direto enfrentar o Guardião da Raiz. Depois de '
        'passar da fase, a prova é liberada!',
    options: [
      DialogOption(
        'Assistir à aula de árvores binárias',
        DialogAction.learn,
      ),
      DialogOption(
        'Enfrentar o Guardião da Raiz',
        DialogAction.fightBinaryTreeBoss,
      ),
    ],
  ),
  'Felipe Belém': NpcDialogScript(
    speaker: 'FELIPE BELÉM',
    role: 'PROFESSOR DE FUNDAMENTOS',
    portrait: 'assets/hub/npcs/felipe_belem/felipe_belem_portrait.png',
    text:
        'Olá! Eu sou o Felipe Belém, professor de fundamentos de programação. Você '
        'pode assistir à aula sobre if/else, for e while ou ir direto enfrentar '
        'a Sentinela do Fluxo. Depois de passar da fase, a prova é liberada!',
    options: [
      DialogOption(
        'Assistir à aula de fundamentos',
        DialogAction.learn,
      ),
      DialogOption(
        'Enfrentar a Sentinela do Fluxo',
        DialogAction.fightLogicBoss,
      ),
    ],
  ),
  'Ilo': NpcDialogScript(
    speaker: 'ILO',
    role: 'PROFESSOR DE LISTAS',
    portrait: 'assets/hub/npcs/ilo/ilo_portrait.png',
    text:
        'Olá! Eu sou o Ilo. Você pode assistir à aula de lista encadeada ou ir '
        'direto enfrentar o Vagoneiro. Depois de passar da fase, a prova da '
        'disciplina é liberada!',
    options: [
      DialogOption(
        'Assistir à aula de listas encadeadas',
        DialogAction.learn,
      ),
      DialogOption(
        'Enfrentar o Vagoneiro',
        DialogAction.fightLinkedListBoss,
      ),
    ],
  ),
  'Silvio': NpcDialogScript(
    speaker: 'SILVIO',
    role: 'PROFESSOR DE GRAFOS',
    portrait: 'assets/hub/npcs/silvio/silvio_portrait.png',
    text:
        'Olá! Eu sou o Silvio, professor de grafos. Você pode assistir à aula de '
        'grafos ou ir direto enfrentar o Cartógrafo Perdido. Depois de passar da '
        'fase, a prova final é liberada!',
    options: [
      DialogOption(
        'Assistir à aula de grafos',
        DialogAction.learn,
      ),
      DialogOption(
        'Enfrentar o Cartógrafo Perdido',
        DialogAction.fightGraphsBoss,
      ),
    ],
  ),
  'Ane Madjarian': NpcDialogScript(
    speaker: 'ANE MADJARIAN',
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
  'Bruno Mesquita': NpcDialogScript(
    speaker: 'BRUNO MESQUITA',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/bruno/bruno_portrait.png',
    text: 'E aí! Eu sou o Bruno. Se precisar de café ou de alguém pra revisar código, tô sempre por aqui.',
    options: [DialogOption('Valeu, Bruno!', DialogAction.close)],
  ),
  'Camila Menezes': NpcDialogScript(
    speaker: 'CAMILA MENEZES',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/camila/camila_portrait.png',
    text: 'Oi! Eu sou a Camila. Minhas anotações de AEDS já ocupam dois cadernos inteiros!',
    options: [DialogOption('Bons estudos, Camila!', DialogAction.close)],
  ),
  'Daniel Alves': NpcDialogScript(
    speaker: 'DANIEL ALVES',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/daniel_alves/daniel_alves_portrait.png',
    text: 'Fala! Sou o Daniel Alves. Já deu uma passada no Felipe Belém pra garantir a base de fundamentos?',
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
  'Guilherme Zuim': NpcDialogScript(
    speaker: 'GUILHERME ZUIM',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/guilherme/guilherme_portrait.png',
    text: 'Opa! Eu sou o Guilherme. Entre uma aula e outra sempre dou uma revisada em árvores e grafos.',
    options: [DialogOption('Valeu, Guilherme!', DialogAction.close)],
  ),
  'Hector Braz': NpcDialogScript(
    speaker: 'HECTOR BRAZ',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/hector/hector_portrait.png',
    text: 'Fala! Eu sou o Hector. Tô focado em dominar cada estrutura de dados antes das provas!',
    options: [DialogOption('Boa, Hector!', DialogAction.close)],
  ),
  'Isabel Cristina': NpcDialogScript(
    speaker: 'ISABEL CRISTINA',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/izabel/izabel_portrait.png',
    text: 'Oi! Sou a Izabel. Adoro estudar em grupo no campus — fica bem mais leve encarar as provas!',
    options: [DialogOption('Até logo, Izabel!', DialogAction.close)],
  ),
  'Izadora Galarza': NpcDialogScript(
    speaker: 'IZADORA GALARZA',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/izadora/izadora_portrait.png',
    text: 'Oiê! Eu sou a Izadora. Sem um café reforçado de manhã não tem algoritmo que compile!',
    options: [DialogOption('Concordo, Izadora!', DialogAction.close)],
  ),
  'Kaiky França': NpcDialogScript(
    speaker: 'KAIKY FRANÇA',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/kaiky/kaiky_portrait.png',
    text:
        'Ei... você tem certeza que quer encarar essas matérias? Dizem que quem '
        'entra na prova do Felipe Belém ou do Max sem dominar tudo nunca mais sai do laboratório!',
    options: [DialogOption('Credo, Kaiky! Vou me preparar...', DialogAction.close)],
  ),
  'Kayky Marques': NpcDialogScript(
    speaker: 'KAYKY MARQUES',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/kayky/kayky_portrait.png',
    text: 'E aí! Eu sou o Kayky. Ponteiros, recursão e listas encadeadas ficam tranquilos depois que você pega o jeito.',
    options: [DialogOption('Valeu pela dica, Kayky!', DialogAction.close)],
  ),
  'Marcos Paulo': NpcDialogScript(
    speaker: 'MARCOS PAULO',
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
  'Rafael Jardim': NpcDialogScript(
    speaker: 'RAFAEL JARDIM',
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
  'Vitor Hugo': NpcDialogScript(
    speaker: 'VITOR HUGO',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/vitin/vitin_portrait.png',
    text: 'Salve! Vitin na área. Bora zerar todas as fases dos professores e dominar o FightCodex!',
    options: [DialogOption('Bora, Vitin!', DialogAction.close)],
  ),
  'Arthur Victor': NpcDialogScript(
    speaker: 'ARTHUR VICTOR',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/arthur_victor/arthur_victor_portrait.png',
    text: 'E aí! Sou o Arthur Victor. Já deu uma passada no laboratório do Prédio 43 hoje? O código não compila sozinho!',
    options: [DialogOption('Bora codar, Arthur!', DialogAction.close)],
  ),
  'Clarisse Assis': NpcDialogScript(
    speaker: 'CLARISSE ASSIS',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/clarisse_assis/clarisse_assis_portrait.png',
    text: 'Oi! Eu sou a Clarisse Assis. Adoro revisar a matéria na Biblioteca antes de encarar os chefes do campus!',
    options: [DialogOption('Boa revisão, Clarisse!', DialogAction.close)],
  ),
  'Daniel Gomes': NpcDialogScript(
    speaker: 'DANIEL GOMES',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/daniel_gomes/daniel_gomes_portrait.png',
    text: 'Fala! Daniel Gomes por aqui. Entre um café e um exercício de lógica, a gente vai vencendo o semestre!',
    options: [DialogOption('Tamo junto, Daniel!', DialogAction.close)],
  ),
  'Davi Martins': NpcDialogScript(
    speaker: 'DAVI MARTINS',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/davi_martins/davi_martins_portrait.png',
    text: 'Opa! Sou o Davi Martins. Se precisar de umas moedas extras pra comprar espada nova, conversa com a galera do campus!',
    options: [DialogOption('Valeu pela dica, Davi!', DialogAction.close)],
  ),
  'Julia Batista': NpcDialogScript(
    speaker: 'JULIA BATISTA',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/julia_batista/julia_batista_portrait.png',
    text: 'Oiê! Eu sou a Julia Batista. Hoje o dia tá super animado aqui na PUC — bora passar nas provas!',
    options: [DialogOption('Vamos nessa, Julia!', DialogAction.close)],
  ),
  'Daniel Rocha': NpcDialogScript(
    speaker: 'DANIEL ROCHA',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/daniel_rocha/daniel_rocha_portrait.png',
    text: 'Salve! Daniel Rocha na área. Depois da Sentinela, o desafio das Listas Encadeadas fica bem mais intenso!',
    options: [DialogOption('Valeu, Daniel Rocha!', DialogAction.close)],
  ),
  'Daniel Santos': NpcDialogScript(
    speaker: 'DANIEL SANTOS',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/daniel_santos/daniel_santos_portrait.png',
    text: 'E aí! Sou o Daniel Santos — sim, mais um Daniel na turma! A gente domina Ciência da Computação!',
    options: [DialogOption('Haha, valeu Daniel!', DialogAction.close)],
  ),
  'Diogo Cesario': NpcDialogScript(
    speaker: 'DIOGO CESARIO',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/diogo_cesario/diogo_cesario_portrait.png',
    text: 'Fala! Sou o Diogo Cesario. Tô de olho nos ponteiros de lista encadeada pra não perder nenhum nó!',
    options: [DialogOption('Boa sorte, Diogo!', DialogAction.close)],
  ),
  'Eduardo Borges': NpcDialogScript(
    speaker: 'EDUARDO BORGES',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/eduardo_borges/eduardo_borges_portrait.png',
    text: 'Opa! Eduardo Borges por aqui. Dica de ouro: leva sempre poção de vida na mochila antes de entrar no boss!',
    options: [DialogOption('Anotado, Eduardo!', DialogAction.close)],
  ),
  'Marcella Belchior': NpcDialogScript(
    speaker: 'MARCELLA BELCHIOR',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/marcella_belchior/marcella_belchior_portrait.png',
    text: 'Oi! Sou a Marcella Belchior. Adorei ver a turma crescendo no campus — cada período traz gente nova!',
    options: [DialogOption('Verdade, Marcella!', DialogAction.close)],
  ),
  'Matheus Assis': NpcDialogScript(
    speaker: 'MATHEUS ASSIS',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/matheus_assis/matheus_assis_portrait.png',
    text: 'E aí! Matheus Assis na área. Tô revisando os exercícios de AEDS no Prédio 34 — bora gabaritar!',
    options: [DialogOption('Bora gabaritar, Matheus!', DialogAction.close)],
  ),
  'Eduardo Murta': NpcDialogScript(
    speaker: 'EDUARDO MURTA',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/eduardo_murta/eduardo_murta_portrait.png',
    text: 'Fala! Sou o Eduardo Murta. Já enfrentou o Guardião da Raiz? Equilibrar árvore binária dá trabalho, hein!',
    options: [DialogOption('Tô indo lá, Eduardo!', DialogAction.close)],
  ),
  'Eduardo Viana': NpcDialogScript(
    speaker: 'EDUARDO VIANA',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/eduardo_viana/eduardo_viana_portrait.png',
    text: 'Salve! Eduardo Viana aqui. Os três Eduardos da turma sempre se encontram na Cantina na hora do almoço!',
    options: [DialogOption('Nos vemos lá, Eduardo!', DialogAction.close)],
  ),
  'Flavio Magnani': NpcDialogScript(
    speaker: 'FLAVIO MAGNANI',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/flavio_magnani/flavio_magnani_portrait.png',
    text: 'Opa! Sou o Flavio Magnani. Tô testando um algoritmo novo no laboratório — eficiência O(log n) sempre!',
    options: [DialogOption('Mandou bem, Flavio!', DialogAction.close)],
  ),
  'Maria Fernanda': NpcDialogScript(
    speaker: 'MARIA FERNANDA',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/maria_fernanda_maro/maria_fernanda_maro_portrait.png',
    text: 'Oi! Eu sou a Maria Fernanda. A aula do Max sobre árvores binárias clareou tudo pra prova!',
    options: [DialogOption('Que ótimo, Maria Fernanda!', DialogAction.close)],
  ),
  'Pedro Felix': NpcDialogScript(
    speaker: 'PEDRO FELIX',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/pedro_felix/pedro_felix_portrait.png',
    text: 'E aí! Pedro Felix por aqui. Comprando a espada certa na loja do celular, até os mobs secundários caem rápido!',
    options: [DialogOption('Boa dica, Pedro Felix!', DialogAction.close)],
  ),
  'Heitor Lima': NpcDialogScript(
    speaker: 'HEITOR LIMA',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/heitor_lima/heitor_lima_portrait.png',
    text: 'Salve! Sou o Heitor Lima. Reta final do curso: só falta derrotar o Cartógrafo nos Grafos!',
    options: [DialogOption('Rumo à formatura, Heitor!', DialogAction.close)],
  ),
  'Mariana Temporini': NpcDialogScript(
    speaker: 'MARIANA TEMPORINI',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/mariana_temporini/mariana_temporini_portrait.png',
    text: 'Oi! Eu sou a Mariana Temporini. BFS, DFS e Dijkstra — a aula do Silvio é a chave pra vencer o último chefe!',
    options: [DialogOption('Obrigada, Mariana!', DialogAction.close)],
  ),
  'Michele Almeida': NpcDialogScript(
    speaker: 'MICHELE ALMEIDA',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/michele_almeida/michele_almeida_portrait.png',
    text: 'Olá! Sou a Michele Almeida. Ver a turma inteira reunida no campus na reta final dá um orgulho enorme!',
    options: [DialogOption('Com certeza, Michele!', DialogAction.close)],
  ),
  'Pedro Mattar': NpcDialogScript(
    speaker: 'PEDRO MATTAR',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/pedro_mattar/pedro_mattar_portrait.png',
    text: 'Fala! Pedro Mattar na área. Cuidado com os Vértices Isolados flutuando nas ilhas dos Grafos!',
    options: [DialogOption('Vou ficar ligado, Pedro!', DialogAction.close)],
  ),
  'Pedro Niess': NpcDialogScript(
    speaker: 'PEDRO NIESS',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/pedro_niess/pedro_niess_portrait.png',
    text: 'Opa! Sou o Pedro Niess. Depois de enfrentar o Cartógrafo, a gente comemora a formatura no Teatro da PUC!',
    options: [DialogOption('Te vejo no Teatro, Pedro!', DialogAction.close)],
  ),
  'Raphael Dantas': NpcDialogScript(
    speaker: 'RAPHAEL DANTAS',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/raphael_dantas/raphael_dantas_portrait.png',
    text: 'Salve! Raphael Dantas por aqui. Bora fechar o 4º período com chave de ouro e zerar o FightCodex!',
    options: [DialogOption('Bora zerar, Raphael!', DialogAction.close)],
  ),
  'Larissa Varella': NpcDialogScript(
    speaker: 'LARISSA VARELLA',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/larissa_varella/larissa_varella_portrait.png',
    text: 'Oi! Eu sou a Larissa Varella. Tô revisando árvores binárias na Biblioteca — se precisar de ajuda ou de umas moedas extras, é só falar!',
    options: [DialogOption('Obrigada, Larissa!', DialogAction.close)],
  ),
  'Matheus Magalhães': NpcDialogScript(
    speaker: 'MATHEUS MAGALHÃES',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/matheus_magalhaes/matheus_magalhaes_portrait.png',
    text: 'Salve! Eu sou o Matheus Magalhães. Tô sempre entre o Prédio 34 e o DCE resolvendo código com a turma!',
    options: [DialogOption('Valeu, Matheus!', DialogAction.close)],
  ),
  'Yasmin Torres': NpcDialogScript(
    speaker: 'YASMIN TORRES',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    portrait: 'assets/hub/npcs/yasmin_torres/yasmin_torres_portrait.png',
    text: 'Oi! Eu sou a Yasmin Torres. Tô revisando os algoritmos na Biblioteca antes das provas — boa sorte nos desafios!',
    options: [DialogOption('Valeu, Yasmin!', DialogAction.close)],
  ),
};

/// Falas da Ane de acordo com o período do dia no campus.
NpcDialogScript aneDialogFor(HubPeriod period) {
  final base = kNpcDialogs['Ane Madjarian']!;
  final text = switch (period) {
    HubPeriod.morning =>
      'Bom dia! Tô correndo pro primeiro horário no Prédio 43 antes que o '
          'professor feche a chamada. Já falou com o Felipe Belém hoje?',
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
