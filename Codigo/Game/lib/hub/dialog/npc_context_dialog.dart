// Resolução de falas contextuais e balões rápidos (barks) conforme horário,
// local do campus, progresso na campanha e variação de falas por personagem.

import '../../phases/binary_tree/binary_tree_phase.dart';
import '../../phases/grafos/grafos_phase.dart';
import '../../phases/linked_list/linked_list_phase.dart';
import '../../phases/logica/logica_phase.dart';
import '../../shared/progression/progression_service.dart';
import '../progression/hub_zones.dart';
import '../time/hub_time.dart';
import '../time/npc_schedule.dart';
import 'npc_dialog.dart';

/// Banco de falas variadas e contextuais de um NPC aluno.
class NpcContextLines {
  const NpcContextLines({
    this.lines = const [],
    this.byPlace = const {},
    this.byPeriod = const {},
    this.barks = const [],
    this.barksByPlace = const {},
    this.barksByPeriod = const {},
  });

  /// Falas próprias que alternam a cada nova conversa.
  final List<String> lines;
  final Map<String, String> byPlace;
  final Map<HubPeriod, String> byPeriod;

  /// Barks rápidos próprios que alternam ao passar perto.
  final List<String> barks;
  final Map<String, String> barksByPlace;
  final Map<HubPeriod, String> barksByPeriod;
}

const Map<String, NpcContextLines> kStudentContextLines = {
  'Ane': NpcContextLines(
    lines: [
      'Oi! Tô tentando equilibrar as aulas, os trabalhos e um tempinho pra respirar no DCE.',
      'Você já reparou como a luz do campus muda no fim da tarde? Dá até vontade de ficar conversando mais.',
      'Dica de sobrevivência na PUC: nunca deixe a lista de exercícios pra véspera da prova!',
      'Se travar em algum professor, revisa a aula na lousa dele primeiro — ajuda demais na prova!',
    ],
    byPlace: {
      'PRÉDIO 43':
          'Tô aqui no Prédio 43 estudando antes da chamada fechar. '
          'Se você passar pela prova do Theldo, já abre o resto do campus!',
      'CANTINA':
          'Nossa, a fila da cantina tá enorme hoje! Pelo menos dá pra '
          'recarregar as energias antes das aulas da tarde.',
      'BIBLIOTECA':
          'Psiu! Tô revisando algoritmos e estruturas de dados aqui na '
          'biblioteca. Lista encadeada, árvore binária e grafos dão um nó na cabeça, né?',
      'DCE':
          'Vim dar uma respirada no DCE depois de tanto código. '
          'É o melhor lugar do campus pra descansar entre uma prova e outra.',
    },
    byPeriod: {
      HubPeriod.morning:
          'Bom dia! Tô chegando pro primeiro horário antes que o professor '
          'feche a chamada. Já falou com o Theldo hoje?',
      HubPeriod.lunch:
          'Hora do almoço no campus! Bora comer alguma coisa antes do próximo turno.',
      HubPeriod.afternoon:
          'Tarde puxada de estudos hoje. Como tá indo nas aulas dos professores?',
      HubPeriod.sunset:
          'Fim de tarde no campus é a melhor hora! O céu fica lindo perto do DCE.',
      HubPeriod.night:
          'Ainda pelo campus essa hora? Depois de tanta estrutura de dados a gente merece descanso.',
    },
    barks: ['Bora estudar!', 'Já falou com o Theldo?', 'Que dia corrido!'],
    barksByPlace: {
      'PRÉDIO 43': 'Prova chegando...',
      'CANTINA': 'Fila da cantina...',
      'BIBLIOTECA': 'Psiu, revisando!',
      'DCE': 'Pausa merecida!',
    },
    barksByPeriod: {
      HubPeriod.morning: 'Bom dia!',
      HubPeriod.lunch: 'Que fome...',
      HubPeriod.afternoon: 'Foco nos estudos!',
      HubPeriod.sunset: 'Que fim de tarde!',
      HubPeriod.night: 'Dia puxado...',
    },
  ),
  'Kaiky': NpcContextLines(
    lines: [
      'Ei... você tem certeza que quer encarar essas matérias? Dizem que quem entra na prova do Theldo sem dominar tudo nunca mais sai do laboratório!',
      'Sério mesmo, toma cuidado com a Lista Encadeada do Ilo: um único ponteiro perdido e seu programa inteiro desaba!',
      'Ouvi um veterano dizer que a Árvore Binária do Max já fez gente sonhar com rotação de nó a noite inteira...',
      'E o Silvio então? Quando você entra na fase de Grafos, parece que o mapa inteiro vira um labirinto sem saída!',
    ],
    byPlace: {
      'PRÉDIO 41':
          'Olha pro Prédio 41... já vi veterano quase chorar no corredor só de '
          'ouvir falar em recursão e ponteiro solto! Boa sorte com o Theldo!',
      'PRÉDIO 34':
          'Tô aqui no laboratório do Prédio 34 rezando... dizem que a Árvore '
          'Binária do Max desbalanceia a mente de quem chega despreparado!',
      'POSTO':
          'Come bem agora no Posto, porque na prova de Lista Encadeada do Ilo '
          'um ponteiro perdido derruba o código inteiro sem dó!',
      'DCE':
          'Vim pro DCE tentar esquecer o boss de Grafos do Silvio... aquilo lá '
          'é um labirinto sem volta, sério mesmo!',
    },
    byPeriod: {
      HubPeriod.morning:
          'Bom dia? Só se você não tiver prova hoje... o Theldo e o Ilo não '
          'perdoam nem um ponto e vírgula fora do lugar!',
      HubPeriod.lunch:
          'Aproveita o almoço enquanto pode, porque de tarde as provas de '
          'estruturas de dados não têm piedade nenhuma.',
      HubPeriod.afternoon:
          'Cuidado com o Max e o Silvio... ouvi dizer que ninguém passa de '
          'primeira sem suar frio!',
      HubPeriod.sunset:
          'Quando o sol se põe no campus é que o medo da prova bate mais forte... '
          'você já revisou tudo mesmo?',
      HubPeriod.night:
          'Campus à noite... só sobra quem tá preso tentando corrigir '
          'Segmentation Fault até agora!',
    },
    barks: ['A prova vai ser tensa...', 'Cuidado com os ponteiros!', 'Reza pra passar!'],
    barksByPlace: {
      'PRÉDIO 41': 'A prova vai ser braba...',
      'PRÉDIO 34': 'Não vai dar tempo...',
      'POSTO': 'Come antes do sufoco!',
      'DCE': 'Medo do Silvio...',
    },
    barksByPeriod: {
      HubPeriod.morning: 'Reza pra passar...',
      HubPeriod.lunch: 'Pausa antes do caos...',
      HubPeriod.afternoon: 'Cuidado com o Max!',
      HubPeriod.sunset: 'A prova tá chegando...',
      HubPeriod.night: 'Segmentation fault...',
    },
  ),
  'Bruno': NpcContextLines(
    lines: [
      'E aí! Já tomei dois cafés hoje e meu código finalmente compilou de primeira.',
      'Se precisar revisar alguma função, cola no Prédio 34 — passo metade do dia lá!',
      'O segredo pra não se perder nas provas é testar cada caso de borda com calma.',
      'Depois da aula a galera sempre se encontra no DCE pra relaxar um pouco.',
    ],
    barks: ['Cadê meu café?', 'Compilou de primeira!', 'Partiu lab!'],
  ),
  'Camila': NpcContextLines(
    lines: [
      'Oi! Minhas anotações de AEDS já ocupam dois cadernos inteiros, mas vale a pena!',
      'Adoro estudar na biblioteca à tarde, lá dá pra focar sem distração nenhuma.',
      'Se você desenhar os nós no papel antes de programar, árvore binária fica bem mais fácil!',
      'Tô tentando fechar todas as conquistas do mural também — já viu quantas tem?',
    ],
    barks: ['Anotando tudo!', 'Caderno cheio!', 'Bora revisar!'],
  ),
  'Daniel Alves': NpcContextLines(
    lines: [
      'Fala! Já passou no Theldo pra garantir a base de fundamentos? Sem isso ninguém libera os outros!',
      'Tô alternando entre o Prédio 43 e o 34 hoje, dia puxado de exercícios.',
      'Na hora do almoço o Posto salva demais quando a cantina tá lotada.',
      'Quando pegar o ritmo dos chefes, cada luta fica mais divertida que a anterior!',
    ],
    barks: ['Bora treinar!', 'Foco no código!', 'Já almoçou?'],
  ),
  'Daniel Lacerda': NpcContextLines(
    lines: [
      'Opa! O campus tá bem movimentado hoje, adoro ver a galera circulando.',
      'Tô pesquisando uns artigos pro trabalho interdisciplinar — café e paciência!',
      'Se você abrir o mapa do campus, consegue traçar a rota certinha até qualquer professor.',
      'No fim do dia nada melhor que dar uma passada no DCE pra descontrair.',
    ],
    barks: ['Campus animado!', 'Partiu TI4!', 'Bora pro DCE!'],
  ),
  'Felipe Guerzoni': NpcContextLines(
    lines: [
      'E aí, beleza? Passei a manhã inteira caçando um bug que era só um sinal trocado!',
      'O salgado da cantina no intervalo é patrimônio oficial de Ciência da Computação.',
      'Quando chegar em Grafos com o Silvio, presta atenção nos caminhos mínimos — ajuda até no mapa!',
      'Se o código quebrar, respira fundo, toma uma água e olha o log de novo.',
    ],
    barks: ['Caçando bug...', 'Cadê o salgado?', 'Era um ponto e vírgula!'],
  ),
  'Gabriel Nogueira': NpcContextLines(
    lines: [
      'Salve! Tô trabalhando pesado no projeto de TI4 hoje, cada detalhe conta!',
      'A sensação de ver o build passar verde sem nenhum erro não tem preço.',
      'Entre um commit e outro eu dou uma volta pelo campus pra esticar as pernas.',
      'Fica de olho nos horários do relógio — o pessoal muda de prédio ao longo do dia!',
    ],
    barks: ['Commit feito!', 'Build verde!', 'Bora codar!'],
  ),
  'Guilherme': NpcContextLines(
    lines: [
      'Opa! Entre uma aula e outra sempre dou uma revisada em árvores e grafos.',
      'Você já testou enfrentar o boss de novo depois de vencer? Dá pra melhorar seu tempo!',
      'O estacionamento enche rapidinho no fim da tarde, melhor sair na hora certa.',
      'A biblioteca tá bem tranquila hoje, ótimo lugar pra revisar antes da prova.',
    ],
    barks: ['Revisando grafos!', 'Bora praticar!', 'Tudo tranquilo!'],
  ),
  'Hector': NpcContextLines(
    lines: [
      'Fala! Cheguei cedo no campus pra dar aquela adiantada nos algoritmos do laboratório.',
      'Quando você pega o jeito da lógica, cada fase dos professores fica bem mais fluida!',
      'Na hora do almoço sempre dou uma passada na cantina antes de voltar pro Prédio 43.',
      'No fim do dia nada melhor que encontrar a turma no DCE pra trocar ideia sobre os projetos.',
    ],
    barks: ['Foco nos algoritmos!', 'Partiu Prédio 34!', 'Bora pro DCE!'],
  ),
  'Izabel': NpcContextLines(
    lines: [
      'Oi! Adoro estudar em grupo no campus — fica bem mais leve encarar as provas!',
      'Eu e a Izadora quase sempre almoçamos juntas na cantina ao meio-dia.',
      'Se errar alguma questão no quiz do professor, lê a explicação com calma que ajuda muito!',
      'O pôr do sol aqui na PUC deixa o campus inteiro dourado, acho lindo.',
    ],
    barks: ['Bora estudar junto!', 'Que dia bonito!', 'Hora do lanche!'],
  ),
  'Izadora': NpcContextLines(
    lines: [
      'Oiê! Sem um café reforçado de manhã não tem algoritmo que compile!',
      'Tô revisando os slides antes da aula no Prédio 43, hoje o conteúdo é intenso.',
      'No laboratório do Prédio 34 sempre dá pra testar tudo na prática rapidinho.',
      'No fim da tarde a resenha no DCE recarrega as energias pra semana inteira!',
    ],
    barks: ['Preciso de café!', 'Revisando slides!', 'Partiu DCE!'],
  ),
  'Kayky': NpcContextLines(
    lines: [
      'E aí! Ponteiros, recursão e listas encadeadas ficam tranquilos depois que você pega o jeito.',
      'Não liga pro terror que o Kaiky faz não — estudando direitinho você passa de boa!',
      'Eu curto ir pra biblioteca à tarde porque dá pra terminar a lista sem pressa.',
      'Sim, tem um Kaiky e um Kayky na mesma turma, mas eu sou o tranquilo da dupla!',
    ],
    barks: ['Fica tranquilo!', 'Dá pra passar sim!', 'Bons estudos!'],
  ),
  'Marcos': NpcContextLines(
    lines: [
      'Salve! Se precisar testar alguma ideia nova no laboratório, só chamar.',
      'Passei no Posto cedo hoje, mas já tô pronto pras aulas práticas no Prédio 41.',
      'A apresentação do trabalho tá quase pronta — falta só dar aquele polimento final.',
      'O legal de explorar o campus sem pressa é encontrar todo mundo na rotina deles.',
    ],
    barks: ['Partiu aula prática!', 'Quase pronto!', 'Tudo sob controle!'],
  ),
  'Mateus Procopio': NpcContextLines(
    lines: [
      'Opa! A prova de grafos do Silvio é puxada, mas quando você entende fica muito massa!',
      'Tomei um café reforçado no Posto cedo e agora tô pronto pro dia inteiro.',
      'Na hora do almoço a cantina vira ponto de encontro oficial da turma.',
      'Se precisar descansar a mente depois de tanta teoria, cola lá no DCE no fim da tarde!',
    ],
    barks: ['Grafos é massa!', 'Café reforçado!', 'Bora revisar!'],
  ),
  'Pedro Augusto': NpcContextLines(
    lines: [
      'Opa! Pedro Augusto por aqui — sim, tem dois Pedros na turma, não confunde com o Pedro Italo!',
      'Passo boa parte da manhã no Prédio 41 e à tarde já parto pro laboratório do Prédio 34.',
      'Um lanche reforçado na cantina no meio do dia faz toda a diferença na hora do código.',
      'Quando bater o cansaço das provas, cola lá no DCE que a galera sempre tá animada!',
    ],
    barks: ['Pedro Augusto na área!', 'Partiu laboratório!', 'Bora lanchar!'],
  ),
  'Pedro Italo': NpcContextLines(
    lines: [
      'E aí! Eu sou o Pedro Italo — tô rodando o campus inteiro hoje entre o Santander, o Prédio 43 e o DCE.',
      'Gosto de ler a apostila com calma na biblioteca antes de ir pro quiz.',
      'Cada professor tem um estilo diferente de aula — vale muito assistir todas!',
      'No fim do dia o pessoal todo acaba se encontrando perto do DCE.',
    ],
    barks: ['Rodando o campus!', 'Lendo a apostila...', 'Bora lá!'],
  ),
  'Rafael': NpcContextLines(
    lines: [
      'Fala! Acabei de sair do laboratório depois de finalmente corrigir um bug chato.',
      'Nada dá mais alívio do que ver todos os testes passarem de uma vez!',
      'No Prédio 41 à tarde a gente sempre junta pra resolver as listas mais difíceis.',
      'Depois de tantas horas de código, um descanso no DCE é obrigatório.',
    ],
    barks: ['Bug resolvido!', 'Testes passando!', 'Alívio total!'],
  ),
  'Raphael Jamil': NpcContextLines(
    lines: [
      'Fala! Sou o Raphael Jamil — hoje o dia tá cheio entre o laboratório e a biblioteca.',
      'Se equipar uma espada boa e levar umas poções na mochila, os bosses ficam bem mais tranquilos!',
      'Na hora do almoço sempre dou uma passada na cantina antes de voltar pro Prédio 43.',
      'No fim da tarde a turma toda se reúne lá no DCE pra trocar ideia.',
    ],
    barks: ['Bora codar!', 'Partiu lab!', 'Foco nas provas!'],
  ),
  'Lucas Coelho': NpcContextLines(
    lines: [
      'E aí! Sou o Lucas Coelho — já deu uma olhada nas poções novas da loja no celular?',
      'Com a poção de velocidade dá pra cruzar o campus inteiro em segundos!',
      'No Prédio 34 à tarde sempre rola aquela revisão pesada de algoritmos com a turma.',
      'Depois da aula a gente fecha o dia trocando ideia lá no DCE.',
    ],
    barks: ['Bora pro desafio!', 'Partiu revisar!', 'Tudo certo!'],
  ),
  'Vitin': NpcContextLines(
    lines: [
      'Salve! Bora zerar todas as fases dos professores e dominar o FightCodex!',
      'Tô aquecendo no Prédio 43 cedo — hoje o foco tá lá em cima.',
      'Cada chefe exige uma estratégia diferente, presta atenção nos padrões de ataque!',
      'Quando terminar todas as provas, passa no DCE pra comemorar com a turma!',
    ],
    barks: ['Bora zerar tudo!', 'Foco total!', 'Partiu desafio!'],
  ),
};

const Map<String, Map<String, String>> _kProfessorPlaceIntros = {
  'Max': {
    'DCE': 'Tô numa pausa rápida no DCE, mas sempre tenho tempo pra falar de árvore binária. ',
    'PRÉDIO 41': 'Corrigindo provas aqui no Prédio 41, mas posso te atender. ',
  },
  'Theldo': {
    'POSTO': 'Dei uma passada no Posto pro almoço, mas fundamentos nunca param. ',
    'DCE': 'Descansando um pouco no DCE depois das aulas. ',
  },
  'Silvio': {
    'DCE': 'Almoço rápido no DCE — até a fila aqui parece um grafo! ',
    'PRÉDIO 43': 'Orientando alunos aqui no Prédio 43. ',
  },
  'Ilo': {
    'DCE': 'Pausa pro almoço no DCE, um nó de cada vez. ',
    'PRÉDIO 34': 'Revisando listas encadeadas aqui no Prédio 34. ',
  },
};

const Map<String, String> _kGenericStudentByPlace = {
  'PRÉDIO 43': 'Tô aqui no Prédio 43 revisando a matéria antes da aula começar.',
  'PRÉDIO 34': 'Vim pro laboratório do Prédio 34 praticar um pouco de código.',
  'PRÉDIO 41': 'Tô no Prédio 41 estudando com a turma hoje.',
  'CANTINA': 'Dei uma passada na cantina pra comer alguma coisa — a fila tá movimentada!',
  'BIBLIOTECA': 'Psiu! Tô na biblioteca tentando focar nos exercícios.',
  'DCE': 'Vim pro DCE dar uma descansada e trocar ideia com o pessoal.',
  'POSTO': 'Pausa rápida aqui no Posto pra almoçar e recarregar as energias.',
  'ESTACIONAMENTO': 'Passando pelo estacionamento agora — dia corrido no campus!',
  'SANTANDER': 'Resolvi passar aqui perto do Santander entre uma aula e outra.',
};

const Map<String, String> _kGenericStudentBarksByPlace = {
  'PRÉDIO 43': 'Hora da aula!',
  'PRÉDIO 34': 'Partiu lab!',
  'PRÉDIO 41': 'Foco no código!',
  'CANTINA': 'Hora do lanche!',
  'BIBLIOTECA': 'Psiu, estudando!',
  'DCE': 'Resenha no DCE!',
  'POSTO': 'Almoço merecido!',
  'ESTACIONAMENTO': 'Dia corrido...',
  'SANTANDER': 'Só resolvendo algo!',
};

const Map<HubPeriod, String> _kGenericStudentBarksByPeriod = {
  HubPeriod.morning: 'Bom dia!',
  HubPeriod.lunch: 'Hora do almoço!',
  HubPeriod.afternoon: 'Bons estudos!',
  HubPeriod.sunset: 'Fim de tarde!',
  HubPeriod.night: 'Turno da noite!',
};

/// Comentário sobre a fase mais recente que o jogador venceu ou entregas no campus.
String? progressReactionFor(
  ProgressionService progression, {
  String? npcName,
  int completedQuests = 0,
}) {
  final isKaiky = npcName == 'Kaiky';
  if (progression.concluida(grafosPhase.faseId)) {
    return isKaiky
        ? 'Você derrotou o Cartógrafo dos Grafos do Silvio?! Retiro tudo que eu disse, você é uma lenda!'
        : 'Você derrotou o Cartógrafo dos Grafos?! Virou lenda aqui na PUC!';
  }
  if (progression.concluida(binaryTreePhase.faseId)) {
    return isKaiky
        ? 'NÃO ACREDITO que você sobreviveu à Árvore Binária do Max... você é de ferro?!'
        : 'Fiquei sabendo que você venceu a Árvore Binária do Max! Só falta Grafos agora.';
  }
  if (progression.concluida(linkedListPhase.faseId)) {
    return isKaiky
        ? 'Você venceu o Vagoneiro do Ilo sem perder nenhum ponteiro?! Que medo de você!'
        : 'Mandou muito bem contra o Vagoneiro na Lista Encadeada! O Max já pode falar com você.';
  }
  if (progression.concluida(logicaPhase.faseId)) {
    return isKaiky
        ? 'Passou pela Sentinela do Theldo de boa?! Calma que o Ilo ainda vai dar trabalho...'
        : 'Soube que você passou pela Sentinela do Theldo! O Ilo já tá liberado pra você.';
  }
  if (completedQuests >= 3) {
    return 'Aliás, todo mundo no campus tá comentando que você ajuda a turma inteira nas entregas!';
  }
  return null;
}

/// Balão flutuante curto reagindo às vitórias contra bosses ou entregas concluídas.
String? progressBarkFor({
  required String npcName,
  required ProgressionService progression,
  int completedQuests = 0,
  int turn = 0,
}) {
  if (!kStudentContextLines.containsKey(npcName)) return null;
  if (progression.concluida(grafosPhase.faseId)) {
    if (npcName == 'Kaiky') return 'Sobreviveu ao Silvio?!';
    if (npcName == 'Vitin') return 'Zerou o FightCodex!!';
    if (npcName == 'Ane') return 'Lenda da PUC!';
    const lines = ['Lenda dos Grafos!', 'Zerou o campus!', 'Mestre da PUC!'];
    return lines[turn % lines.length];
  }
  if (progression.concluida(binaryTreePhase.faseId)) {
    if (npcName == 'Kaiky') return 'Venceu o Max?! Chocado!';
    if (npcName == 'Ane') return 'Mandou bem no Max!';
    const lines = ['Venceu o Max!', 'Só falta Grafos!', 'Fera em AEDS II!'];
    return lines[turn % lines.length];
  }
  if (progression.concluida(linkedListPhase.faseId)) {
    if (npcName == 'Kaiky') return 'Venceu o Vagoneiro?!';
    const lines = ['Mandou bem no Ilo!', 'Ponteiros dominados!', 'Bora pro Max!'];
    return lines[turn % lines.length];
  }
  if (progression.concluida(logicaPhase.faseId)) {
    if (npcName == 'Kaiky') return 'Passou do Theldo?!';
    const lines = ['Boa no Theldo!', 'Ilo liberado!', 'Mandou bem!'];
    return lines[turn % lines.length];
  }
  if (completedQuests >= 5) {
    const lines = ['Salva-vidas do campus!', 'Entregador oficial!', 'Herói das entregas!'];
    return lines[turn % lines.length];
  }
  if (completedQuests >= 2) {
    const lines = ['Valeu pelas entregas!', 'Sempre ajudando!'];
    return lines[turn % lines.length];
  }
  return null;
}

bool _isStudent(NpcDialogScript base) => !base.options.any((o) => o.action == DialogAction.learn);

/// Monta o diálogo contextual de qualquer NPC, variando a cada conversa ([turn]).
NpcDialogScript resolveNpcDialog({
  required String npcName,
  required NpcDialogScript base,
  required HubTime time,
  required NpcStop? stop,
  required ProgressionService progression,
  int completedQuests = 0,
  int turn = 0,
  bool lessonSeen = false,
  bool quizPassed = false,
}) {
  final student = kStudentContextLines[npcName];
  if (student != null) {
    final place = stop?.place;
    final placeLine = place == null ? null : student.byPlace[place];
    final periodLine = student.byPeriod[time.period];

    final pool = <String>[
      ?placeLine,
      if (placeLine == null) ?periodLine,
      ...student.lines,
    ];
    final chosen = pool.isEmpty ? base.text : pool[turn % pool.length];
    final reaction = progressReactionFor(
      progression,
      npcName: npcName,
      completedQuests: completedQuests,
    );
    final fullText = reaction == null ? chosen : '$chosen $reaction';
    return NpcDialogScript(
      speaker: base.speaker,
      role: base.role,
      portrait: base.portrait,
      text: fullText,
      options: base.options,
    );
  }

  if (_isStudent(base)) {
    final place = stop?.place;
    final placeLine = place == null ? null : _kGenericStudentByPlace[place];
    final reaction = progressReactionFor(
      progression,
      npcName: npcName,
      completedQuests: completedQuests,
    );
    final parts = [
      base.text,
      ?placeLine,
      ?reaction,
    ];
    return NpcDialogScript(
      speaker: base.speaker,
      role: base.role,
      portrait: base.portrait,
      text: parts.join(' '),
      options: base.options,
    );
  }

  // Professores (fluxo: 1º Aula -> 2º Sentinela/Boss -> 3º Prova):
  final place = stop?.place;
  final placeIntro = place == null ? null : _kProfessorPlaceIntros[npcName]?[place];
  final zone = hubZoneForNpc(npcName);
  final phaseId = zone?.faseId ?? (npcName == 'Theldo' ? logicaPhase.faseId : null);
  final alreadyBeat = phaseId != null && progression.concluida(phaseId);

  // 1) Fase vencida E prova aprovada: disciplina 100% concluída.
  if (alreadyBeat && quizPassed) {
    final doneText = switch (npcName) {
      'Theldo' =>
        'Parabéns! Você já assistiu à aula, derrotou a Sentinela do Fluxo e foi aprovado na prova de Fundamentos. '
            'Siga firme para o próximo período!',
      'Ilo' =>
        'Excelente trabalho! Você já venceu o Vagoneiro e passou na prova de Listas Encadeadas. '
            'Siga firme para o próximo período!',
      'Max' =>
        'Mandou muito bem! Você já venceu o Guardião da Raiz e passou na prova de AEDS II. '
            'O Silvio já te espera na etapa final!',
      'Silvio' =>
        'Incrível! Você já concluiu a aula, o desafio e a prova final de Grafos. '
            'Todas as etapas da minha disciplina estão concluídas!',
      _ => 'Você já concluiu todas as etapas desta disciplina. Parabéns!',
    };
    return NpcDialogScript(
      speaker: base.speaker,
      role: base.role,
      portrait: base.portrait,
      text: doneText,
      options: const [
        DialogOption('Até mais, professor!', DialogAction.close),
      ],
    );
  }

  // 2) Fase do boss já vencida, faltando fazer/aprovar a prova.
  if (alreadyBeat && !quizPassed) {
    final examText = switch (npcName) {
      'Theldo' =>
        'Mandou muito bem derrotando a Sentinela do Fluxo! Agora só falta fazer a prova de Fundamentos '
            '(nota mínima 6,0) para concluir o 1º período.',
      'Ilo' =>
        'Excelente vitória contra o Vagoneiro! Agora faça a prova de Listas Encadeadas '
            '(nota mínima 6,0) para concluir o 2º período.',
      'Max' =>
        'Grande vitória na Árvore Binária! Agora faça a prova de AEDS II '
            '(nota mínima 6,0) para concluir o 3º período.',
      'Silvio' =>
        'Incrível vitória contra o Cartógrafo Perdido! Agora faça a prova final de Grafos '
            '(nota mínima 6,0) para concluir o 4º período e se formar!',
      _ => 'Você venceu o desafio prático! Agora faça a prova final da disciplina.',
    };
    return NpcDialogScript(
      speaker: base.speaker,
      role: base.role,
      portrait: base.portrait,
      text: examText,
      options: const [
        DialogOption('Fazer a prova agora', DialogAction.quiz),
        DialogOption('Revisar a aula', DialogAction.learn),
      ],
    );
  }

  // 3) Aula já assistida, pronto para enfrentar a Sentinela / Boss.
  if (lessonSeen) {
    final (bossLabel, bossAction, readyText) = switch (npcName) {
      'Theldo' => (
          'Enfrentar a Sentinela do Fluxo',
          DialogAction.fightLogicBoss,
          'Você já assistiu à aula de Fundamentos! Agora enfrente a Sentinela do Fluxo. '
              'Assim que passar da fase, aplico a sua prova!',
        ),
      'Ilo' => (
          'Enfrentar o Vagoneiro',
          DialogAction.fightLinkedListBoss,
          'Você já assistiu à aula de Listas Encadeadas! Agora enfrente o Vagoneiro. '
              'Assim que vencer a fase, você faz a prova!',
        ),
      'Max' => (
          'Enfrentar o Guardião da Raiz',
          DialogAction.fightBinaryTreeBoss,
          'Você já assistiu à aula de Árvores Binárias! Agora enfrente o Guardião da Raiz. '
              'Assim que vencer a fase, você faz a prova!',
        ),
      'Silvio' => (
          'Enfrentar o Cartógrafo Perdido',
          DialogAction.fightGraphsBoss,
          'Você já assistiu à aula de Grafos! Agora enfrente o Cartógrafo Perdido. '
              'Assim que vencer a fase, você faz a prova final!',
        ),
      _ => (null, null, null),
    };
    if (bossLabel != null && bossAction != null && readyText != null) {
      return NpcDialogScript(
        speaker: base.speaker,
        role: base.role,
        portrait: base.portrait,
        text: readyText,
        options: [
          DialogOption(bossLabel, bossAction),
          const DialogOption('Revisar a aula', DialogAction.learn),
        ],
      );
    }
  }

  if (placeIntro == null) return base;

  return NpcDialogScript(
    speaker: base.speaker,
    role: base.role,
    portrait: base.portrait,
    text: '$placeIntro${base.text}',
    options: base.options,
  );
}

/// Escolhe uma fala curta para o balão flutuante, alternando a cada aparição ([turn]).
String? resolveNpcBark({
  required String npcName,
  required HubTime time,
  required NpcStop? stop,
  required bool locked,
  ProgressionService? progression,
  int completedQuests = 0,
  int turn = 0,
}) {
  if (locked) return 'Vença a fase anterior!';

  if (progression != null && turn % 2 == 0) {
    final reaction = progressBarkFor(
      npcName: npcName,
      progression: progression,
      completedQuests: completedQuests,
      turn: turn ~/ 2,
    );
    if (reaction != null) return reaction;
  }

  final student = kStudentContextLines[npcName];
  if (student != null) {
    final place = stop?.place;
    final placeBark = place == null ? null : student.barksByPlace[place];
    final periodBark = student.barksByPeriod[time.period];
    final pool = <String>[
      ?placeBark,
      if (placeBark == null) ?periodBark,
      ...student.barks,
    ];
    if (pool.isNotEmpty) return pool[turn % pool.length];
  }

  if (stop?.activity == 'almoçando') return 'Hora do almoço!';
  final prof = switch (npcName) {
    'Theldo' => 'Bora codar?',
    'Ilo' => 'Lista encadeada!',
    'Max' => 'Árvore binária!',
    'Silvio' => 'Vamos de grafos?',
    _ => null,
  };
  if (prof != null) return prof;

  final place = stop?.place;
  return (place == null ? null : _kGenericStudentBarksByPlace[place]) ??
      _kGenericStudentBarksByPeriod[time.period];
}
