// Resolução de falas contextuais e balões rápidos (barks) conforme horário,
// local do campus, progresso na campanha e variação de falas por personagem.

import '../../phases/binary_tree/binary_tree_phase.dart';
import '../../phases/grafos/grafos_phase.dart';
import '../../phases/linked_list/linked_list_phase.dart';
import '../../phases/logica/logica_phase.dart';
import '../../shared/progression/progression_service.dart';
import '../progression/hub_zones.dart';
import '../quests/university_task_overlay.dart';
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
  'Ane Madjarian': NpcContextLines(
    lines: [
      'Oi! Tô tentando equilibrar as aulas, os trabalhos e um tempinho pra respirar no DCE.',
      'Você já reparou como a luz do campus muda no fim da tarde? Dá até vontade de ficar conversando mais.',
      'Dica de sobrevivência na PUC: nunca deixe a lista de exercícios pra véspera da prova!',
      'Se travar em algum professor, revisa a aula na lousa dele primeiro — ajuda demais na prova!',
    ],
    byPlace: {
      'PRÉDIO 43':
          'Tô aqui no Prédio 43 estudando antes da chamada fechar. '
          'Se você passar pela prova do Felipe Belém, já abre o resto do campus!',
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
          'feche a chamada. Já falou com o Felipe Belém hoje?',
      HubPeriod.lunch:
          'Hora do almoço no campus! Bora comer alguma coisa antes do próximo turno.',
      HubPeriod.afternoon:
          'Tarde puxada de estudos hoje. Como tá indo nas aulas dos professores?',
      HubPeriod.sunset:
          'Fim de tarde no campus é a melhor hora! O céu fica lindo perto do DCE.',
      HubPeriod.night:
          'Ainda pelo campus essa hora? Depois de tanta estrutura de dados a gente merece descanso.',
    },
    barks: ['Bora estudar!', 'Já falou com o Felipe Belém?', 'Que dia corrido!'],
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
  'Kaiky França': NpcContextLines(
    lines: [
      'Ei... você tem certeza que quer encarar essas matérias? Dizem que quem entra na prova do Felipe Belém sem dominar tudo nunca mais sai do laboratório!',
      'Sério mesmo, toma cuidado com a Lista Encadeada do Ilo: um único ponteiro perdido e seu programa inteiro desaba!',
      'Ouvi um veterano dizer que a Árvore Binária do Max já fez gente sonhar com rotação de nó a noite inteira...',
      'E o Silvio então? Quando você entra na fase de Grafos, parece que o mapa inteiro vira um labirinto sem saída!',
    ],
    byPlace: {
      'PRÉDIO 41':
          'Olha pro Prédio 41... já vi veterano quase chorar no corredor só de '
          'ouvir falar em recursão e ponteiro solto! Boa sorte com o Felipe Belém!',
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
          'Bom dia? Só se você não tiver prova hoje... o Felipe Belém e o Ilo não '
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
  'Bruno Mesquita': NpcContextLines(
    lines: [
      'E aí! Já tomei dois cafés hoje e meu código finalmente compilou de primeira.',
      'Se precisar revisar alguma função, cola no Prédio 34 — passo metade do dia lá!',
      'O segredo pra não se perder nas provas é testar cada caso de borda com calma.',
      'Depois da aula a galera sempre se encontra no DCE pra relaxar um pouco.',
    ],
    barks: ['Cadê meu café?', 'Compilou de primeira!', 'Partiu lab!'],
  ),
  'Camila Menezes': NpcContextLines(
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
      'Fala! Já passou no Felipe Belém pra garantir a base de fundamentos? Sem isso ninguém libera os outros!',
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
  'Guilherme Zuim': NpcContextLines(
    lines: [
      'Opa! Entre uma aula e outra sempre dou uma revisada em árvores e grafos.',
      'Você já testou enfrentar o boss de novo depois de vencer? Dá pra melhorar seu tempo!',
      'O estacionamento enche rapidinho no fim da tarde, melhor sair na hora certa.',
      'A biblioteca tá bem tranquila hoje, ótimo lugar pra revisar antes da prova.',
    ],
    barks: ['Revisando grafos!', 'Bora praticar!', 'Tudo tranquilo!'],
  ),
  'Hector Braz': NpcContextLines(
    lines: [
      'Fala! Cheguei cedo no campus pra dar aquela adiantada nos algoritmos do laboratório.',
      'Quando você pega o jeito da lógica, cada fase dos professores fica bem mais fluida!',
      'Na hora do almoço sempre dou uma passada na cantina antes de voltar pro Prédio 43.',
      'No fim do dia nada melhor que encontrar a turma no DCE pra trocar ideia sobre os projetos.',
    ],
    barks: ['Foco nos algoritmos!', 'Partiu Prédio 34!', 'Bora pro DCE!'],
  ),
  'Isabel Cristina': NpcContextLines(
    lines: [
      'Oi! Adoro estudar em grupo no campus — fica bem mais leve encarar as provas!',
      'Eu e a Izadora quase sempre almoçamos juntas na cantina ao meio-dia.',
      'Se errar alguma questão no quiz do professor, lê a explicação com calma que ajuda muito!',
      'O pôr do sol aqui na PUC deixa o campus inteiro dourado, acho lindo.',
    ],
    barks: ['Bora estudar junto!', 'Que dia bonito!', 'Hora do lanche!'],
  ),
  'Izadora Galarza': NpcContextLines(
    lines: [
      'Oiê! Sem um café reforçado de manhã não tem algoritmo que compile!',
      'Tô revisando os slides antes da aula no Prédio 43, hoje o conteúdo é intenso.',
      'No laboratório do Prédio 34 sempre dá pra testar tudo na prática rapidinho.',
      'No fim da tarde a resenha no DCE recarrega as energias pra semana inteira!',
    ],
    barks: ['Preciso de café!', 'Revisando slides!', 'Partiu DCE!'],
  ),
  'Kayky Marques': NpcContextLines(
    lines: [
      'E aí! Ponteiros, recursão e listas encadeadas ficam tranquilos depois que você pega o jeito.',
      'Não liga pro terror que o Kaiky faz não — estudando direitinho você passa de boa!',
      'Eu curto ir pra biblioteca à tarde porque dá pra terminar a lista sem pressa.',
      'Sim, tem um Kaiky e um Kayky na mesma turma, mas eu sou o tranquilo da dupla!',
    ],
    barks: ['Fica tranquilo!', 'Dá pra passar sim!', 'Bons estudos!'],
  ),
  'Marcos Paulo': NpcContextLines(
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
  'Rafael Jardim': NpcContextLines(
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
  'Vitor Hugo': NpcContextLines(
    lines: [
      'Salve! Bora zerar todas as fases dos professores e dominar o FightCodex!',
      'Tô aquecendo no Prédio 43 cedo — hoje o foco tá lá em cima.',
      'Cada chefe exige uma estratégia diferente, presta atenção nos padrões de ataque!',
      'Quando terminar todas as provas, passa no DCE pra comemorar com a turma!',
    ],
    barks: ['Bora zerar tudo!', 'Foco total!', 'Partiu desafio!'],
  ),
  'Arthur Victor': NpcContextLines(
    lines: [
      'Fala! Arthur Victor aqui — comecei o dia revisando lógica no Prédio 43.',
      'Se pegar firme nos fundamentos com o Felipe Belém, o resto do curso flui bem mais fácil.',
      'Na hora do almoço sempre dou uma passada na Cantina pra recarregar as energias.',
    ],
    barks: ['Bora codar!', 'Partiu lab!', 'Foco nos estudos!'],
  ),
  'Clarisse Assis': NpcContextLines(
    lines: [
      'Oi! Clarisse Assis por aqui — a Biblioteca é meu lugar favorito pra revisar antes da prova.',
      'Fazer as missões dos colegas ajuda demais a juntar moedas pra loja!',
      'No fim da tarde a turma toda se encontra no DCE pra relaxar.',
    ],
    barks: ['Adoro a biblioteca!', 'Bora revisar!', 'Partiu DCE!'],
  ),
  'Daniel Gomes': NpcContextLines(
    lines: [
      'E aí! Daniel Gomes na área — já garanti meu café da manhã no Posto.',
      'Os exercícios de repetição do 1º período são ótimos pra aquecer o raciocínio.',
      'Sempre que sobrar um tempinho, dá uma olhada na loja do celular!',
    ],
    barks: ['Café primeiro!', 'Bora programar!', 'Tudo compilando!'],
  ),
  'Davi Martins': NpcContextLines(
    lines: [
      'Opa! Davi Martins por aqui — tô andando pelo campus resolvendo umas pendências.',
      'Cada período que você vence traz mais colegas da turma pro campus!',
      'Se ficar sem vida no meio do boss, abre a mochila e usa uma poção.',
    ],
    barks: ['Partiu campus!', 'Bora vencer!', 'Mochila pronta!'],
  ),
  'Julia Batista': NpcContextLines(
    lines: [
      'Oiê! Julia Batista na área — hoje o dia tá perfeito pra estudar no Prédio 41.',
      'Não esquece de fazer a prova com o professor depois de derrotar o boss!',
      'No fim do dia a gente sempre troca ideia lá perto do DCE.',
    ],
    barks: ['Oi pessoal!', 'Bora pra prova!', 'Dia ótimo na PUC!'],
  ),
  'Daniel Rocha': NpcContextLines(
    lines: [
      'Salve! Daniel Rocha aqui — cheguei no campus logo depois que você venceu a Sentinela!',
      'As Listas Encadeadas do Ilo exigem atenção total nos vagões que caem.',
      'Fica esperto também nos Nós Corrompidos que ajudam o Vagoneiro!',
    ],
    barks: ['Cuidado nos vagões!', 'Listas em dia!', 'Partiu aula!'],
  ),
  'Daniel Santos': NpcContextLines(
    lines: [
      'Fala! Daniel Santos por aqui — sim, somos vários Daniéis na turma!',
      'Tô revisando ponteiros no Prédio 34 antes de encarar a prova do Ilo.',
      'Um salgado na Cantina no intervalo salva qualquer estudante.',
    ],
    barks: ['Time dos Daniéis!', 'Ponteiros em dia!', 'Partiu cantina!'],
  ),
  'Diogo Cesario': NpcContextLines(
    lines: [
      'Opa! Diogo Cesario por aqui — hoje tô alternando entre o Prédio 43 e a Biblioteca.',
      'Entender inserção e remoção na lista faz toda diferença contra o Vagoneiro.',
      'Depois da aula a gente fecha o dia no DCE com a galera!',
    ],
    barks: ['Estrutura limpa!', 'Bora revisar!', 'Partiu lab!'],
  ),
  'Eduardo Borges': NpcContextLines(
    lines: [
      'E aí! Eduardo Borges na área — já comprou a Lâmina de Grafos ou a Espada de Ferro?',
      'Os bosses vão ficando com mais vida a cada período, então melhorar a espada ajuda muito!',
      'Nos vemos na Cantina na hora do almoço!',
    ],
    barks: ['Espada afiada!', 'Bora pro boss!', 'Hora do lanche!'],
  ),
  'Marcella Belchior': NpcContextLines(
    lines: [
      'Oi! Marcella Belchior aqui — que legal ver o campus ficando cada vez mais cheio!',
      'Tô anotando tudo das aulas no Prédio 41 pra tirar nota máxima no quiz.',
      'Se precisar de uma pausa, o Teatro e o DCE são ótimos pra respirar.',
    ],
    barks: ['Anotando tudo!', 'Nota dez!', 'Campus animado!'],
  ),
  'Matheus Assis': NpcContextLines(
    lines: [
      'Salve! Matheus Assis por aqui — acabei de sair de uma maratona de exercícios no Prédio 34.',
      'Os mobs secundários dão trabalho se você deixar eles te cercarem!',
      'Bora completar as missões da turma e juntar moedas!',
    ],
    barks: ['Maratona de código!', 'Cuidado nos mobs!', 'Bora lá!'],
  ),
  'Eduardo Murta': NpcContextLines(
    lines: [
      'Fala! Eduardo Murta na área — cheguei pro 3º período junto com o desafio da Árvore Binária!',
      'O Guardião da Raiz tem bastante vida, então aproveita bem cada janela de contra-ataque.',
      'Tô sempre entre o Prédio 41 e o Prédio 34 revisando percursos em árvore.',
    ],
    barks: ['Árvore balanceada!', 'Partiu AEDS II!', 'Foco no boss!'],
  ),
  'Eduardo Viana': NpcContextLines(
    lines: [
      'Opa! Eduardo Viana por aqui — mais um Eduardo reforçando a turma no campus!',
      'As Folhas Órfãs na arena do Max são rápidas, mas com a espada upada você dá conta.',
      'No almoço a gente sempre fecha uma mesa grande na Cantina!',
    ],
    barks: ['Time dos Eduardos!', 'Partiu cantina!', 'Bora vencer!'],
  ),
  'Flavio Magnani': NpcContextLines(
    lines: [
      'E aí! Flavio Magnani aqui — adoro otimizar algoritmos no laboratório do Prédio 34.',
      'Busca binária e árvores balanceadas economizam tempo na prova e no código!',
      'No fim da tarde dou uma passada no DCE pra conversar com a turma.',
    ],
    barks: ['O(log n)!', 'Código otimizado!', 'Bora revisar!'],
  ),
  'Maria Fernanda': NpcContextLines(
    lines: [
      'Oi! Maria Fernanda por aqui — tô revisando pré-ordem, em-ordem e pós-ordem na Biblioteca.',
      'Depois que você pega o ritmo dos ataques do Guardião da Raiz, a luta fica muito divertida!',
      'Boa sorte nas provas do 3º período!',
    ],
    barks: ['Revisando árvores!', 'Boa sorte!', 'Partiu biblioteca!'],
  ),
  'Pedro Felix': NpcContextLines(
    lines: [
      'Salve! Pedro Felix na área — sim, o clã dos Pedros da turma é gigante!',
      'Equipa sua melhor espada na mochila antes de desafiar o Max e o Silvio.',
      'A gente se vê lá no DCE no fim da tarde!',
    ],
    barks: ['Clã dos Pedros!', 'Mochila equipada!', 'Partiu desafio!'],
  ),
  'Heitor Lima': NpcContextLines(
    lines: [
      'Fala! Heitor Lima aqui — chegamos juntos na reta final do 4º período!',
      'O Cartógrafo Perdido é o chefe mais resistente do jogo, prepara bem as poções!',
      'Depois da prova do Silvio, nos vemos na formatura no Teatro!',
    ],
    barks: ['Reta final!', 'Rumo à formatura!', 'Partiu Grafos!'],
  ),
  'Mariana Temporini': NpcContextLines(
    lines: [
      'Oi! Mariana Temporini por aqui — tô revisando Dijkstra e buscas em grafos na Biblioteca.',
      'Os Vértices Isolados voam entre as ilhas, então fica de olho no ar também!',
      'Falta muito pouco pra conquistar o diploma!',
    ],
    barks: ['Menor caminho!', 'Dijkstra na ponta!', 'Quase formando!'],
  ),
  'Michele Almeida': NpcContextLines(
    lines: [
      'Olá! Michele Almeida por aqui — que jornada incrível chegar até o 4º período!',
      'Ver todos os colegas da turma reunidos no campus faz tudo valer a pena.',
      'Boa sorte contra o Cartógrafo — estamos torcendo por você!',
    ],
    barks: ['Turma completa!', 'Torcendo por você!', 'Rumo ao diploma!'],
  ),
  'Pedro Mattar': NpcContextLines(
    lines: [
      'E aí! Pedro Mattar na área — mais um Pedro fechando o 4º período com estilo!',
      'Com a Espada Codex ou a Lâmina Quântica você consegue encarar o Cartógrafo de frente.',
      'Bora comemorar no DCE assim que passar na prova do Silvio!',
    ],
    barks: ['Quase lá!', 'Lâmina pronta!', 'Partiu Grafos!'],
  ),
  'Pedro Niess': NpcContextLines(
    lines: [
      'Opa! Pedro Niess por aqui — tô passando pelo Teatro da PUC, já tá tudo preparado pra formatura!',
      'Domina BFS, DFS e Dijkstra que a prova do Silvio sai fácil.',
      'Vai lá e fecha o FightCodex com chave de ouro!',
    ],
    barks: ['Teatro pronto!', 'Partiu formatura!', 'Bora zerar!'],
  ),
  'Raphael Dantas': NpcContextLines(
    lines: [
      'Salve! Raphael Dantas na área — reta final do FightCodex no campus da PUC!',
      'Se completar as missões da turma toda, você desbloqueia todas as conquistas!',
      'Nos vemos na colação de grau no Teatro!',
    ],
    barks: ['Chave de ouro!', 'Bora 100%!', 'Rumo ao Teatro!'],
  ),
  'Larissa Varella': NpcContextLines(
    lines: [
      'Oi! Larissa Varella por aqui — cheguei no campus junto com o 3º período!',
      'A Biblioteca é ótima pra revisar os percursos de Árvore Binária antes do Max.',
      'No fim da tarde a gente sempre se encontra no DCE pra conversar com a turma!',
    ],
    barks: ['Revisando tudo!', 'Partiu biblioteca!', 'Oi pessoal!'],
  ),
  'Matheus Magalhães': NpcContextLines(
    lines: [
      'Salve! Matheus Magalhães na área — hoje tô focado em fechar todas as listas de exercícios!',
      'Se tiver dúvida em algum algoritmo, passa no Prédio 34 que a galera sempre se ajuda por lá.',
      'Depois da aula a resenha no DCE é lei pra recarregar as energias!',
    ],
    barks: ['Bora codar!', 'Foco no código!', 'Partiu DCE!'],
  ),
  'Yasmin Torres': NpcContextLines(
    lines: [
      'Oi! Yasmin Torres por aqui — adoro revisar a matéria com calma na Biblioteca antes das provas.',
      'Cada período na PUC tem um desafio diferente, mas com foco dá pra passar de boa!',
      'Na hora do almoço a gente sempre se encontra na Cantina pra colocar o papo em dia!',
    ],
    barks: ['Bora estudar!', 'Foco na prova!', 'Partiu cantina!'],
  ),
};

const Map<String, Map<String, String>> _kProfessorPlaceIntros = {
  'Max': {
    'DCE': 'Tô numa pausa rápida no DCE, mas sempre tenho tempo pra falar de árvore binária. ',
    'PRÉDIO 41': 'Corrigindo provas aqui no Prédio 41, mas posso te atender. ',
  },
  'Felipe Belém': {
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

/// Comentário sobre a disciplina mais recente em que o jogador passou na prova
/// (após derrotar o boss e ser aprovado na prova do professor) ou entregas no campus.
String? progressReactionFor(
  ProgressionService progression, {
  String? npcName,
  int completedQuests = 0,
  Set<String> passedQuizProfessors = const {},
}) {
  final isKaiky = npcName == 'Kaiky França';
  if (progression.concluida(grafosPhase.faseId) && passedQuizProfessors.contains('Silvio')) {
    return isKaiky
        ? 'Você derrotou o Cartógrafo dos Grafos e ainda passou na prova do Silvio?! Retiro tudo que eu disse, você é uma lenda!'
        : 'Parabéns por passar na prova do Silvio e derrotar o Cartógrafo dos Grafos! Virou lenda aqui na PUC!';
  }
  if (progression.concluida(binaryTreePhase.faseId) && passedQuizProfessors.contains('Max')) {
    return isKaiky
        ? 'NÃO ACREDITO que você passou na prova de Árvore Binária do Max... você é de ferro?!'
        : 'Parabéns! Fiquei sabendo que você venceu a Árvore Binária e passou na prova do Max! Só falta Grafos agora.';
  }
  if (progression.concluida(linkedListPhase.faseId) && passedQuizProfessors.contains('Ilo')) {
    return isKaiky
        ? 'Você venceu o Vagoneiro e passou na prova do Ilo sem perder nenhum ponteiro?! Que medo de você!'
        : 'Parabéns! Mandou muito bem contra o Vagoneiro e passou na prova de Lista Encadeada! O Max já pode falar com você.';
  }
  if (progression.concluida(logicaPhase.faseId) && passedQuizProfessors.contains('Felipe Belém')) {
    return isKaiky
        ? 'Passou pela Sentinela e ainda passou na prova do Felipe Belém de boa?! Calma que o Ilo ainda vai dar trabalho...'
        : 'Parabéns! Soube que você venceu a Sentinela e passou na prova do Felipe Belém! O Ilo já tá liberado pra você.';
  }
  if (completedQuests >= 3) {
    return 'Aliás, todo mundo no campus tá comentando que você ajuda a turma inteira nas entregas!';
  }
  return null;
}

int _npcBarkSeed(String npcName) {
  var hash = 0;
  for (final code in npcName.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return hash;
}

/// Balão flutuante curto reagindo às aprovações nas provas dos professores ou entregas concluídas.
String? progressBarkFor({
  required String npcName,
  required ProgressionService progression,
  int completedQuests = 0,
  int turn = 0,
  Set<String> passedQuizProfessors = const {},
}) {
  if (!kStudentContextLines.containsKey(npcName)) return null;
  final pickIndex = turn + _npcBarkSeed(npcName);
  if (progression.concluida(grafosPhase.faseId) && passedQuizProfessors.contains('Silvio')) {
    if (npcName == 'Kaiky França' && turn == 0) return 'Sobreviveu ao Silvio?!';
    if (npcName == 'Vitor Hugo' && turn == 0) return 'Zerou o FightCodex!!';
    if (npcName == 'Ane Madjarian' && turn == 0) return 'Lenda da PUC!';
    const lines = [
      'Lenda dos Grafos!',
      'Zerou o campus!',
      'Mestre da PUC Minas!',
      'Cartógrafo derrotado!',
      'Partiu formatura!',
      'Silvio aprovou você!',
      'Orgulho da Computação!',
      '4 períodos impecáveis!',
      'Menor caminho pro diploma!',
      'Formando de respeito!',
    ];
    return lines[pickIndex % lines.length];
  }
  if (progression.concluida(binaryTreePhase.faseId) && passedQuizProfessors.contains('Max')) {
    if (npcName == 'Kaiky França' && turn == 0) return 'Passou no Max?! Chocado!';
    if (npcName == 'Ane Madjarian' && turn == 0) return 'Mandou bem no Max!';
    const lines = [
      'Árvore balanceada!',
      '3º período na conta!',
      'Só falta o Silvio!',
      'Fera em AEDS II!',
      'Guardião derrotado!',
      'Reta final na PUC!',
      'Dominou o percurso!',
      'Max aprovado com louvor!',
      'Quase pegando o diploma!',
      'Partiu Grafos agora!',
    ];
    return lines[pickIndex % lines.length];
  }
  if (progression.concluida(linkedListPhase.faseId) && passedQuizProfessors.contains('Ilo')) {
    if (npcName == 'Kaiky França' && turn == 0) return 'Passou no Ilo?!';
    const lines = [
      'Ponteiros dominados!',
      'Venceu o Vagoneiro!',
      '2º período concluído!',
      'Bora encarar o Max!',
      'Lista encadeada é sua!',
      'Sem vazamento de memória!',
      'Mandou muito no Ilo!',
      'Metade do curso já foi!',
      'Brabo demais em AEDS I!',
      'Próxima parada: Árvores!',
    ];
    return lines[pickIndex % lines.length];
  }
  if (progression.concluida(logicaPhase.faseId) && passedQuizProfessors.contains('Felipe Belém')) {
    if (npcName == 'Kaiky França' && turn == 0) return 'Passou do Felipe Belém?!';
    const lines = [
      'Aprovado em Fundamentos!',
      'Destruiu a Sentinela!',
      '1º período já era!',
      'Agora partiu Prof. Ilo!',
      'Nota azul na prova!',
      'Arrasou na lógica!',
      'Calouro raiz na PUC!',
      'Que vitória no 1º!',
      'Passou fácil na prova!',
      'Rumo às Listas agora!',
    ];
    return lines[pickIndex % lines.length];
  }
  if (completedQuests >= 5) {
    if (npcName == 'Ane Madjarian' && turn == 0) return 'Salva-vidas do campus!';
    const lines = [
      'Salva-vidas do campus!',
      'Entregador oficial!',
      'Herói das entregas!',
      'Sempre ajudando a turma!',
      'Correio turbo da PUC!',
    ];
    return lines[pickIndex % lines.length];
  }
  if (completedQuests >= 2) {
    const lines = [
      'Valeu pelas entregas!',
      'Sempre ajudando!',
      'Salvou a galera!',
      'Tamo junto nas missões!',
    ];
    return lines[pickIndex % lines.length];
  }
  return null;
}

bool _isStudent(NpcDialogScript base) => !base.options.any((o) => o.action == DialogAction.learn);

String _indoorStudyLineFor(String buildingLabel, int turn) {
  final upper = buildingLabel.toUpperCase();
  final pool = switch (upper) {
    'BIBLIOTECA' => const [
        'Psiu! Vim aqui pra dentro da Biblioteca estudar com calma pra prova — o silêncio ajuda demais!',
        'Tô aqui na Biblioteca revisando algoritmos e anotações antes da próxima aula.',
        'Nada melhor que uma mesa tranquila na Biblioteca pra focar nos exercícios!',
      ],
    'DCE' => const [
        'Entrei aqui no DCE pra dar uma revisada na matéria e trocar ideia com a turma!',
        'Tô aqui dentro do DCE estudando um pouco entre uma aula e outra.',
      ],
    'SANTANDER' => const [
        'Vim aqui dentro do Santander resolver uma pendência rápida antes de voltar a estudar!',
        'Passadinha rápida no Santander — daqui a pouco já volto pra sala de aula.',
      ],
    'COMPLEXO ESPORTIVO' => const [
        'Vim aqui no Complexo Esportivo dar uma pausa dos códigos e recarregar as energias pros estudos!',
        'Depois de tantas listas de exercícios, uma pausa aqui no Complexo Esportivo faz bem demais!',
      ],
    _ => [
        'Entrei aqui na sala do $buildingLabel pra estudar e adiantar as listas de exercícios!',
        'Tô aqui dentro do $buildingLabel revisando a matéria da aula pra mandar bem na prova.',
        'Vim pro $buildingLabel estudar com calma — cada exercício resolvido conta!',
      ],
  };
  return pool[turn % pool.length];
}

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
  Set<String> passedQuizProfessors = const {},
  bool tutoringDone = true,
  TutoringMission? pendingTutoring,
  String? indoorBuildingLabel,
}) {
  final student = kStudentContextLines[npcName];
  if (indoorBuildingLabel != null && (student != null || _isStudent(base))) {
    final indoorLine = _indoorStudyLineFor(indoorBuildingLabel, turn);
    final reaction = progressReactionFor(
      progression,
      npcName: npcName,
      completedQuests: completedQuests,
      passedQuizProfessors: passedQuizProfessors,
    );
    return NpcDialogScript(
      speaker: base.speaker,
      role: base.role,
      portrait: base.portrait,
      text: reaction == null ? indoorLine : '$indoorLine $reaction',
      options: base.options,
    );
  }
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
      passedQuizProfessors: passedQuizProfessors,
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
      passedQuizProfessors: passedQuizProfessors,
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
  final phaseId = zone?.faseId ?? (npcName == 'Felipe Belém' ? logicaPhase.faseId : null);
  final alreadyBeat = phaseId != null && progression.concluida(phaseId);

  // 1) Fase vencida E prova aprovada: disciplina 100% concluída.
  if (alreadyBeat && quizPassed) {
    final doneText = switch (npcName) {
      'Felipe Belém' =>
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
      'Felipe Belém' =>
        'Mandou muito bem derrotando a Sentinela do Fluxo! Agora a prova de Fundamentos está liberada '
            '(nota mínima 6,0) para concluir o 1º período.',
      'Ilo' =>
        'Excelente vitória contra o Vagoneiro! Agora a prova de Listas Encadeadas está liberada '
            '(nota mínima 6,0) para concluir o 2º período.',
      'Max' =>
        'Grande vitória na Árvore Binária! Agora a prova de AEDS II está liberada '
            '(nota mínima 6,0) para concluir o 3º período.',
      'Silvio' =>
        'Incrível vitória contra o Cartógrafo Perdido! Agora a prova final de Grafos está liberada '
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
  Set<String> passedQuizProfessors = const {},
}) {
  if (locked) return 'Vença a fase anterior!';

  if (progression != null && turn % 3 == 0) {
    final reaction = progressBarkFor(
      npcName: npcName,
      progression: progression,
      completedQuests: completedQuests,
      turn: turn ~/ 3,
      passedQuizProfessors: passedQuizProfessors,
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
    'Felipe Belém' => 'Bora codar?',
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
