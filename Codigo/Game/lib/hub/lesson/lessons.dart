// Roteiro das aulas de cada professor. Cada passo é uma fala com um desenho
// no quadro; alguns trazem uma pergunta rápida antes de seguir. O conteúdo
// cobre tudo o que cai na prova do professor.

import 'chalkboard.dart';

class LessonCheck {
  const LessonCheck(this.options, {required this.answer, required this.right, required this.wrong});

  final List<String> options;
  final int answer;

  /// Fala do professor quando o jogador acerta.
  final String right;

  /// Fala do professor quando o jogador erra (ele pode tentar de novo).
  final String wrong;
}

class LessonStep {
  const LessonStep(this.text, {this.board, this.check});

  final String text;

  /// Desenho do quadro. Null mantém o do passo anterior.
  final Board? board;
  final LessonCheck? check;
}

class Lesson {
  const Lesson({required this.title, required this.steps});

  final String title;
  final List<LessonStep> steps;
}

const Map<String, Lesson> kLessons = {
  'Felipe Belém': _fundamentals,
  'Ilo': _linkedList,
  'Max': _binaryTree,
  'Silvio': _graphs,
};

// ---------------------------------------------------------------------------
// Fundamentos de programação (Felipe Belém)

const _fbVars = Board(
  nodes: [
    BoardNode('IDADE', .2, .15, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('20', .2, .6, shape: BoardShape.cell),
    BoardNode('NOTA', .5, .15, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('75', .5, .6, shape: BoardShape.cell),
    BoardNode('VIDAS', .8, .15, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('3', .8, .6, shape: BoardShape.cell),
  ],
  edges: [BoardEdge(0, 1, chalk: Chalk.cyan), BoardEdge(2, 3, chalk: Chalk.cyan), BoardEdge(4, 5, chalk: Chalk.cyan)],
  note: 'VARIÁVEL = NOME QUE GUARDA UM VALOR',
);

const _fbIf = Board(
  nodes: [
    BoardNode('NOTA >= 60 ?', .5, .08, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('APROVADO', .2, .88, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('REPROVADO', .8, .88, shape: BoardShape.label, chalk: Chalk.pink),
    BoardNode('SIM (IF)', .2, .45, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('NÃO (ELSE)', .8, .45, shape: BoardShape.label, chalk: Chalk.pink),
  ],
  edges: [BoardEdge(0, 1, chalk: Chalk.cyan), BoardEdge(0, 2, chalk: Chalk.pink)],
  note: 'IF / ELSE: SÓ UM DOS CAMINHOS RODA',
);

const _fbOps = Board(
  nodes: [
    BoardNode('=', .28, .05, shape: BoardShape.label, chalk: Chalk.pink),
    BoardNode('GUARDA: X = 5', .62, .05, shape: BoardShape.label),
    BoardNode('==', .28, .35, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('IGUAL A', .62, .35, shape: BoardShape.label),
    BoardNode('!=', .28, .65, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('DIFERENTE DE', .62, .65, shape: BoardShape.label),
    BoardNode('< > <= >=', .28, .95, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('MENOR / MAIOR', .62, .95, shape: BoardShape.label),
  ],
  note: 'UM = GUARDA, DOIS == COMPARAM',
);

const _fbWhile = Board(
  nodes: [
    BoardNode('X = 0', .14, .1, shape: BoardShape.label),
    BoardNode('X < 3 ?', .5, .1, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('ESCREVA(X)', .5, .5, shape: BoardShape.label),
    BoardNode('X = X + 1', .5, .9, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('FIM', .86, .1, shape: BoardShape.label, chalk: Chalk.dim),
    BoardNode('SAÍDA: 0 1 2', .84, .7, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('SIM', .57, .3, shape: BoardShape.label, chalk: Chalk.cyan),
  ],
  edges: [
    BoardEdge(0, 1),
    BoardEdge(1, 2, chalk: Chalk.cyan),
    BoardEdge(2, 3),
    BoardEdge(3, 1, chalk: Chalk.cyan, bend: -0.9),
    BoardEdge(1, 4, label: 'NÃO', chalk: Chalk.pink),
  ],
  note: 'WHILE: REPETE ENQUANTO FOR VERDADE',
);

const _fbInfinite = Board(
  nodes: [
    BoardNode('X = 0', .14, .1, shape: BoardShape.label),
    BoardNode('X < 3 ?', .5, .1, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('ESCREVA(X)', .5, .62, shape: BoardShape.label),
    BoardNode('FIM', .86, .1, shape: BoardShape.label, chalk: Chalk.dim),
    BoardNode('SAÍDA: 0 0 0 0...', .5, .95, shape: BoardShape.label, chalk: Chalk.pink),
    BoardNode('SIM', .57, .36, shape: BoardShape.label, chalk: Chalk.cyan),
  ],
  edges: [
    BoardEdge(0, 1),
    BoardEdge(1, 2, chalk: Chalk.cyan),
    BoardEdge(2, 1, chalk: Chalk.pink, bend: -1.6),
    BoardEdge(1, 3, label: 'NÃO', chalk: Chalk.dim),
  ],
  note: 'O X NUNCA MUDA: LAÇO INFINITO',
);

const _fbFor = Board(
  nodes: [
    BoardNode('FOR (I = 0; I < 3; I++)', .5, .08, shape: BoardShape.label),
    BoardNode('INÍCIO', .18, .55, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('CONDIÇÃO', .5, .55, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('PASSO', .82, .55, shape: BoardShape.label, chalk: Chalk.pink),
    BoardNode('NO COMEÇO', .18, .85, shape: BoardShape.label, chalk: Chalk.dim),
    BoardNode('TODA VOLTA', .5, .85, shape: BoardShape.label, chalk: Chalk.dim),
    BoardNode('FIM DA VOLTA', .82, .85, shape: BoardShape.label, chalk: Chalk.dim),
  ],
  edges: [
    BoardEdge(1, 0, chalk: Chalk.cyan),
    BoardEdge(2, 0, chalk: Chalk.yellow),
    BoardEdge(3, 0, chalk: Chalk.pink),
  ],
  note: 'I VALE 0, 1 E 2: O CORPO RODA 3 VEZES',
);

const _fbChoice = Board(
  nodes: [
    BoardNode('FOR', .25, .12, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('WHILE', .75, .12, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('SEI QUANTAS', .25, .55, shape: BoardShape.label),
    BoardNode('VEZES REPETIR', .25, .72, shape: BoardShape.label),
    BoardNode('REPITO ATÉ', .75, .55, shape: BoardShape.label),
    BoardNode('ALGO MUDAR', .75, .72, shape: BoardShape.label),
  ],
  edges: [BoardEdge(0, 2, chalk: Chalk.cyan), BoardEdge(1, 4, chalk: Chalk.yellow)],
  note: 'OS DOIS REPETEM, MUDA O JEITO',
);

const _fbSummary = Board(
  nodes: [
    BoardNode('VARIÁVEL GUARDA UM VALOR', .5, .05, shape: BoardShape.label),
    BoardNode('IF/ELSE ESCOLHE UM CAMINHO', .5, .28, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('= GUARDA   == COMPARA', .5, .51, shape: BoardShape.label),
    BoardNode('FOR: SEI QUANTAS VEZES', .5, .74, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('WHILE: ATÉ A CONDIÇÃO MUDAR', .5, .97, shape: BoardShape.label, chalk: Chalk.pink),
  ],
);

const _fundamentals = Lesson(
  title: 'AULA: FUNDAMENTOS',
  steps: [
    LessonStep(
      'Bem-vindo! Programar é dar ordens ao computador, uma depois da outra. Para lembrar das '
      'coisas usamos VARIÁVEIS: um nome que guarda um valor.',
      board: _fbVars,
    ),
    LessonStep(
      'Com o IF o programa toma decisões. Ele testa uma condição: se for verdadeira, roda um '
      'bloco; senão, o ELSE roda o outro. Nunca os dois!',
      board: _fbIf,
    ),
    LessonStep(
      'Pergunta rápida: com NOTA = 45, o que esse programa escreve?',
      check: LessonCheck(
        ['APROVADO', 'REPROVADO', 'Os dois'],
        answer: 1,
        right: 'Isso! 45 >= 60 é falso, então só o caminho do ELSE roda.',
        wrong: 'Compare o 45 com o 60 com calma: a condição é verdadeira ou falsa?',
      ),
    ),
    LessonStep(
      'As condições usam comparações: == (igual), != (diferente), <, >, <= e >=. Cuidado: '
      'um = sozinho não compara, ele GUARDA um valor na variável.',
      board: _fbOps,
    ),
    LessonStep(
      'Qual destes testa se o X é IGUAL a 10?',
      check: LessonCheck(
        ['X = 10', 'X != 10', 'X == 10'],
        answer: 2,
        right: 'Exato! Dois iguais comparam. X = 10 guardaria o 10 dentro do X.',
        wrong: 'Lembre: um = guarda, dois == comparam.',
      ),
    ),
    LessonStep(
      'Agora, repetição! O WHILE repete um bloco ENQUANTO a condição for verdadeira. A cada '
      'volta ele testa de novo; quando ela ficar falsa, o laço acaba.',
      board: _fbWhile,
    ),
    LessonStep(
      'Cuidado: se nada dentro do laço muda a condição, ela nunca fica falsa e o programa fica '
      'preso para sempre. É o famoso LAÇO INFINITO.',
      board: _fbInfinite,
    ),
    LessonStep(
      'Então me diga: o que faz um while terminar?',
      check: LessonCheck(
        ['Rodar 10 vezes', 'A condição ficar falsa', 'Chegar no ELSE'],
        answer: 1,
        right: 'Perfeito! Por isso algo dentro do laço precisa mudar a condição.',
        wrong: 'O while não conta voltas sozinho. Olhe de novo para o teste no topo do quadro.',
      ),
    ),
    LessonStep(
      'O FOR junta tudo numa linha: o INÍCIO (i = 0), a CONDIÇÃO (i < 3) e o PASSO (i++). '
      'Assim o i vale 0, 1 e 2, e o corpo roda 3 vezes.',
      board: _fbFor,
    ),
    LessonStep(
      'Quantas vezes roda o corpo de for (i = 0; i < 4; i++)?',
      check: LessonCheck(
        ['3', '5', '4'],
        answer: 2,
        right: 'Isso aí! O i vale 0, 1, 2 e 3. No 4 a condição falha e o laço para.',
        wrong: 'Conte os valores do i a partir do 0 enquanto i < 4 for verdade.',
      ),
    ),
    LessonStep(
      'E quando usar cada um? O FOR é ótimo quando você já sabe quantas vezes repetir. O WHILE '
      'é melhor quando repete até alguma coisa acontecer.',
      board: _fbChoice,
    ),
    LessonStep(
      'Resumindo: variável guarda valor, if/else escolhe um caminho, == compara, for repete um '
      'número certo de vezes e while repete até a condição mudar. Pronto para a prova?',
      board: _fbSummary,
    ),
  ],
);

// ---------------------------------------------------------------------------
// Lista encadeada (Ilo)

const _llNode = Board(
  nodes: [
    BoardNode('7', .5, .4, shape: BoardShape.box),
    BoardNode('VALOR', .28, .88, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('PROX', .74, .88, shape: BoardShape.label, chalk: Chalk.cyan),
  ],
  edges: [
    BoardEdge(1, 0, chalk: Chalk.yellow),
    BoardEdge(2, 0, chalk: Chalk.cyan),
  ],
  note: 'NÓ = VALOR + PONTEIRO PROX',
);

const List<BoardNode> _llChain = [
  BoardNode('HEAD', .07, .5, shape: BoardShape.label, chalk: Chalk.cyan),
  BoardNode('3', .27, .5, shape: BoardShape.box),
  BoardNode('8', .49, .5, shape: BoardShape.box),
  BoardNode('5', .71, .5, shape: BoardShape.box),
  BoardNode('NULL', .91, .5, shape: BoardShape.label, chalk: Chalk.dim),
];

const List<BoardEdge> _llLinks = [BoardEdge(0, 1), BoardEdge(1, 2), BoardEdge(2, 3), BoardEdge(3, 4)];

const _llList = Board(nodes: _llChain, edges: _llLinks, note: 'A LISTA SÓ GUARDA A CABEÇA (HEAD)');

const _llNull = Board(
  nodes: [
    BoardNode('HEAD', .07, .5, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('3', .27, .5, shape: BoardShape.box),
    BoardNode('8', .49, .5, shape: BoardShape.box),
    BoardNode('5', .71, .5, shape: BoardShape.box),
    BoardNode('NULL', .91, .5, shape: BoardShape.label, chalk: Chalk.pink),
  ],
  edges: [BoardEdge(0, 1), BoardEdge(1, 2), BoardEdge(2, 3), BoardEdge(3, 4, chalk: Chalk.pink)],
  note: 'FIM DA LISTA: PROX = NULL',
);

const _llWalk = Board(nodes: _llChain, edges: _llLinks, walk: [0, 1, 2, 3], note: 'ACESSAR UMA POSIÇÃO: O(n)');

const _llInsert = Board(
  nodes: [
    BoardNode('HEAD', .07, .5, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('9', .27, .5, shape: BoardShape.box, chalk: Chalk.yellow),
    BoardNode('3', .49, .5, shape: BoardShape.box),
    BoardNode('8', .71, .5, shape: BoardShape.box),
    BoardNode('NULL', .91, .5, shape: BoardShape.label, chalk: Chalk.dim),
    BoardNode('NOVO', .27, .12, shape: BoardShape.label, chalk: Chalk.yellow),
  ],
  edges: [
    BoardEdge(0, 1, chalk: Chalk.yellow),
    BoardEdge(1, 2, chalk: Chalk.yellow),
    BoardEdge(2, 3),
    BoardEdge(3, 4),
  ],
  note: 'INSERIR NO INÍCIO: O(1)',
);

const _llRemove = Board(
  nodes: [
    BoardNode('HEAD', .07, .6, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('A', .27, .6, shape: BoardShape.box),
    BoardNode('B', .49, .6, shape: BoardShape.box, chalk: Chalk.dim),
    BoardNode('C', .71, .6, shape: BoardShape.box),
    BoardNode('NULL', .91, .6, shape: BoardShape.label, chalk: Chalk.dim),
  ],
  edges: [
    BoardEdge(0, 1),
    BoardEdge(1, 2, chalk: Chalk.dim),
    BoardEdge(2, 3, chalk: Chalk.dim),
    BoardEdge(3, 4),
    BoardEdge(1, 3, chalk: Chalk.pink, bend: -0.4),
  ],
  note: 'REMOVER B: A.PROX = C',
);

const _llDouble = Board(
  nodes: [
    BoardNode('NULL', .08, .5, shape: BoardShape.label, chalk: Chalk.dim),
    BoardNode('3', .3, .5),
    BoardNode('8', .5, .5),
    BoardNode('5', .7, .5),
    BoardNode('NULL', .92, .5, shape: BoardShape.label, chalk: Chalk.dim),
  ],
  edges: [
    BoardEdge(1, 0, chalk: Chalk.pink),
    BoardEdge(1, 2, chalk: Chalk.cyan, bend: -.18),
    BoardEdge(2, 1, chalk: Chalk.pink, bend: -.18),
    BoardEdge(2, 3, chalk: Chalk.cyan, bend: -.18),
    BoardEdge(3, 2, chalk: Chalk.pink, bend: -.18),
    BoardEdge(3, 4, chalk: Chalk.cyan),
  ],
  note: 'DUPLA: ANT (ROSA) E PROX (AZUL)',
);

const _llSummary = Board(
  nodes: [
    BoardNode('NÓ = VALOR + PROX', .5, .05, shape: BoardShape.label),
    BoardNode('FIM: PROX = NULL', .5, .28, shape: BoardShape.label),
    BoardNode('INSERIR NO INÍCIO: O(1)', .5, .51, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('ACESSAR POSIÇÃO: O(n)', .5, .74, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('REMOVER: RELIGAR O PONTEIRO', .5, .97, shape: BoardShape.label, chalk: Chalk.pink),
  ],
);

const _linkedList = Lesson(
  title: 'AULA: LISTA ENCADEADA',
  steps: [
    LessonStep(
      'Sente-se, meu caro. Uma lista encadeada é feita de NÓS. Cada nó guarda duas coisas: '
      'um VALOR e um ponteiro chamado PROX, que aponta para o próximo nó.',
      board: _llNode,
    ),
    LessonStep(
      'Ligando os nós pelos ponteiros, temos a lista. Guardamos só a CABEÇA (head), o endereço '
      'do primeiro nó. O resto a gente alcança seguindo as setas.',
      board: _llList,
    ),
    LessonStep(
      'E onde ela termina? O último nó tem PROX = NULL, um ponteiro que não aponta para '
      'ninguém. É assim que sabemos que a lista acabou.',
      board: _llNull,
    ),
    LessonStep(
      'Pergunta rápida: como você reconhece o último nó de uma lista simples?',
      check: LessonCheck(
        ['O valor dele é zero', 'O PROX dele é NULL', 'Ele aponta para a cabeça'],
        answer: 1,
        right: 'Isso mesmo! NULL marca o fim. Se apontasse de volta para a cabeça, seria uma lista circular.',
        wrong: 'Hum, não é bem isso. Olhe a seta do último nó no quadro: para onde ela vai?',
      ),
    ),
    LessonStep(
      'Diferente do vetor, os nós ficam espalhados na memória. Para chegar a uma posição, '
      'precisamos andar desde a cabeça, nó por nó. Por isso o acesso por posição custa O(n).',
      board: _llWalk,
    ),
    LessonStep(
      'Agora a parte boa: inserir no INÍCIO é baratíssimo. O nó novo aponta para a antiga '
      'cabeça e a cabeça passa a ser ele. Ninguém sai do lugar!',
      board: _llInsert,
    ),
    LessonStep(
      'Então me diga: quanto custa inserir um elemento no início da lista?',
      check: LessonCheck(
        ['O(n)', 'O(n²)', 'O(1)'],
        answer: 2,
        right: 'Exato! Só dois ponteiros mudam, não importa o tamanho da lista.',
        wrong: 'Não precisa deslocar ninguém! Só o nó novo e a cabeça mudam. Tente de novo.',
      ),
    ),
    LessonStep(
      'Para REMOVER um nó do meio, é só pular por cima dele. Em A, B, C: fazemos A.prox '
      'apontar direto para C, e o B sai da corrente.',
      board: _llRemove,
    ),
    LessonStep(
      'Para tirar o B da lista, qual ponteiro muda?',
      check: LessonCheck(
        ['A.prox passa a apontar para C', 'C.prox passa a apontar para A', 'Todos os nós andam uma casa'],
        answer: 0,
        right: 'Perfeito! Um ponteiro só e o B está fora.',
        wrong: 'Lista não desloca nós como vetor. Qual seta precisa mudar para pular o B?',
      ),
    ),
    LessonStep(
      'Curiosidade: na lista DUPLAMENTE encadeada cada nó tem também o ANT, que aponta para '
      'o nó anterior. Assim dá para andar nos dois sentidos.',
      board: _llDouble,
    ),
    LessonStep(
      'Revisando: nó é valor mais prox, o fim é NULL, inserir no início é O(1), acessar uma '
      'posição é O(n) e remover é religar ponteiro. Pronto para a prova?',
      board: _llSummary,
    ),
  ],
);

// ---------------------------------------------------------------------------
// Árvore binária (Max)

const List<BoardEdge> _treeEdges = [
  BoardEdge(0, 1, directed: false),
  BoardEdge(0, 2, directed: false),
  BoardEdge(1, 3, directed: false),
  BoardEdge(1, 4, directed: false),
  BoardEdge(2, 5, directed: false),
];

const List<BoardNode> _tree = [
  BoardNode('8', .5, .1),
  BoardNode('3', .3, .45),
  BoardNode('10', .7, .45),
  BoardNode('1', .18, .88),
  BoardNode('6', .42, .88),
  BoardNode('14', .84, .88),
];

const _abRoot = Board(
  nodes: [
    BoardNode('8', .5, .1, chalk: Chalk.yellow),
    BoardNode('3', .3, .45),
    BoardNode('10', .7, .45),
    BoardNode('1', .18, .88),
    BoardNode('6', .42, .88),
    BoardNode('14', .84, .88),
    BoardNode('RAIZ', .74, .08, shape: BoardShape.label, chalk: Chalk.yellow),
  ],
  edges: [..._treeEdges, BoardEdge(6, 0, chalk: Chalk.yellow)],
  note: 'NO MÁXIMO 2 FILHOS POR NÓ',
);

const _abLeaves = Board(
  nodes: [
    BoardNode('8', .5, .1),
    BoardNode('3', .3, .45),
    BoardNode('10', .7, .45),
    BoardNode('1', .18, .88, chalk: Chalk.cyan),
    BoardNode('6', .42, .88, chalk: Chalk.cyan),
    BoardNode('14', .84, .88, chalk: Chalk.cyan),
  ],
  edges: _treeEdges,
  note: 'FOLHAS: NÓS SEM FILHOS',
);

const _abRule = Board(
  nodes: [
    BoardNode('8', .5, .1, chalk: Chalk.yellow),
    BoardNode('3', .3, .45, chalk: Chalk.cyan),
    BoardNode('10', .7, .45, chalk: Chalk.pink),
    BoardNode('1', .18, .88, chalk: Chalk.cyan),
    BoardNode('6', .42, .88, chalk: Chalk.cyan),
    BoardNode('14', .84, .88, chalk: Chalk.pink),
    BoardNode('MENORES', .1, .3, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('MAIORES', .9, .3, shape: BoardShape.label, chalk: Chalk.pink),
  ],
  edges: _treeEdges,
  note: 'ABB: MENORES À ESQUERDA, MAIORES À DIREITA',
);

const _abSearch = Board(nodes: _tree, edges: _treeEdges, walk: [0, 1, 4], note: 'BUSCANDO O 6: 8 → 3 → 6');

const _abInsert = Board(
  nodes: [
    BoardNode('50', .5, .1),
    BoardNode('30', .3, .5),
    BoardNode('70', .7, .5),
    BoardNode('20', .18, .9, chalk: Chalk.yellow),
  ],
  edges: [
    BoardEdge(0, 1, directed: false),
    BoardEdge(0, 2, directed: false),
    BoardEdge(1, 3, directed: false, chalk: Chalk.yellow),
  ],
  walk: [0, 1, 3],
  note: 'INSERINDO 50, 30, 70 E 20',
);

const _abInOrder = Board(
  nodes: _tree,
  edges: _treeEdges,
  walk: [3, 1, 4, 0, 2, 5],
  note: 'EM ORDEM: 1 3 6 8 10 14',
);

const _abPreOrder = Board(
  nodes: _tree,
  edges: _treeEdges,
  walk: [0, 1, 3, 4, 2, 5],
  note: 'PRÉ-ORDEM: 8 3 1 6 10 14',
);

const _abDegenerate = Board(
  nodes: [
    BoardNode('1', .14, .08, chalk: Chalk.pink),
    BoardNode('2', .32, .3, chalk: Chalk.pink),
    BoardNode('3', .5, .52, chalk: Chalk.pink),
    BoardNode('4', .68, .74, chalk: Chalk.pink),
    BoardNode('5', .86, .96, chalk: Chalk.pink),
  ],
  edges: [
    BoardEdge(0, 1, directed: false),
    BoardEdge(1, 2, directed: false),
    BoardEdge(2, 3, directed: false),
    BoardEdge(3, 4, directed: false),
  ],
  walk: [0, 1, 2, 3, 4],
  note: 'DEGENERADA: A BUSCA VIRA O(n)',
);

const _abSummary = Board(
  nodes: [
    BoardNode('ATÉ 2 FILHOS POR NÓ', .5, .05, shape: BoardShape.label),
    BoardNode('ABB: MENOR ← NÓ → MAIOR', .5, .28, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('INSERIR = CAMINHO DA BUSCA', .5, .51, shape: BoardShape.label),
    BoardNode('EM ORDEM = CRESCENTE', .5, .74, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('DEGENERADA: O(n)', .5, .97, shape: BoardShape.label, chalk: Chalk.pink),
  ],
);

const _binaryTree = Lesson(
  title: 'AULA: ÁRVORE BINÁRIA',
  steps: [
    LessonStep(
      'Bora lá! Árvore binária é uma estrutura hierárquica. O nó do topo é a RAIZ, e cada nó '
      'tem no MÁXIMO dois filhos: um à esquerda e um à direita.',
      board: _abRoot,
    ),
    LessonStep(
      'Os nós sem filhos são as FOLHAS. E cada filho, junto com todos os seus descendentes, '
      'forma uma SUBÁRVORE.',
      board: _abLeaves,
    ),
    LessonStep(
      'Valendo ponto extra: quantos filhos um nó de árvore binária pode ter, no máximo?',
      check: LessonCheck(
        ['Três', 'Dois', 'Quantos quiser'],
        answer: 1,
        right: 'Isso aí! Binária vem de dois: zero, um ou dois filhos.',
        wrong: 'Opa! A dica está no nome: BI-nária.',
      ),
    ),
    LessonStep(
      'A estrela da matéria é a ÁRVORE BINÁRIA DE BUSCA, a ABB. Para todo nó, os valores '
      'MENORES ficam à esquerda e os MAIORES ficam à direita.',
      board: _abRule,
    ),
    LessonStep(
      'Buscar fica fácil: compara com o nó e desce para um lado. Procurando o 6: 6 é menor '
      'que 8, esquerda. 6 é maior que 3, direita. Achei!',
      board: _abSearch,
    ),
    LessonStep(
      'Numa ABB, onde ficam os valores MENORES que um nó?',
      check: LessonCheck(
        ['Na subárvore da direita', 'Sempre na raiz', 'Na subárvore da esquerda'],
        answer: 2,
        right: 'Mandou bem! Menores à esquerda, maiores à direita. Sempre.',
        wrong: 'Olha as cores no quadro de novo: de que lado ficaram o 1, o 3 e o 6?',
      ),
    ),
    LessonStep(
      'Inserir segue o mesmo caminho da busca até achar um espaço vazio. Inserindo 50, 30, 70 '
      'e depois 20: 20 é menor que 50 e menor que 30, então vira filho ESQUERDO do 30.',
      board: _abInsert,
    ),
    LessonStep(
      'Desafio: se eu inserir o 60 nessa árvore, onde ele vai parar?',
      check: LessonCheck(
        ['Filho direito do 30', 'Filho esquerdo do 70', 'Filho direito do 70'],
        answer: 1,
        right: 'É isso! 60 é maior que 50, vai para a direita. É menor que 70, vai para a esquerda.',
        wrong: 'Faz o caminho com calma: compare o 60 com o 50 e depois com o 70.',
      ),
    ),
    LessonStep(
      'Agora, percursos! O EM ORDEM visita: esquerda, raiz, direita. Numa ABB isso lista os '
      'valores em ordem CRESCENTE. Olha a numeração no quadro.',
      board: _abInOrder,
    ),
    LessonStep(
      'Então, o percurso em ordem de uma ABB devolve os valores...',
      check: LessonCheck(
        ['Em ordem crescente', 'Em ordem decrescente', 'Nível por nível'],
        answer: 0,
        right: 'Exatamente! Tudo que é menor vem antes, tudo que é maior vem depois.',
        wrong: 'Siga os números no quadro: 1, 3, 6, 8... o que você percebe?',
      ),
    ),
    LessonStep(
      'Também existem o PRÉ-ORDEM (raiz, esquerda, direita) e o PÓS-ORDEM (esquerda, direita, '
      'raiz). Mas guarda bem o EM ORDEM, que é o que mais cai!',
      board: _abPreOrder,
    ),
    LessonStep(
      'Cuidado com uma pegadinha: inserindo valores já ordenados, tipo 1, 2, 3, 4, 5, todo '
      'mundo vai para a direita e a árvore vira uma lista. A busca, que seria O(log n), vira O(n).',
      board: _abDegenerate,
    ),
    LessonStep(
      'Resumão: até dois filhos, menores à esquerda e maiores à direita, inserir segue a busca, '
      'em ordem sai crescente e a degenerada é O(n). Bora pra prova?',
      board: _abSummary,
    ),
  ],
);

// ---------------------------------------------------------------------------
// Grafos (Silvio)

const List<BoardNode> _gVertices = [
  BoardNode('A', .14, .32),
  BoardNode('B', .38, .08),
  BoardNode('C', .4, .78),
  BoardNode('D', .64, .36),
  BoardNode('E', .86, .82),
];

const List<BoardEdge> _gEdges = [
  BoardEdge(0, 1, directed: false),
  BoardEdge(0, 2, directed: false),
  BoardEdge(1, 3, directed: false),
  BoardEdge(2, 3, directed: false),
  BoardEdge(2, 4, directed: false),
  BoardEdge(3, 4, directed: false),
];

const _gBasic = Board(nodes: _gVertices, edges: _gEdges, note: 'G = (V, A): VÉRTICES E ARESTAS');

const _gDegree = Board(
  nodes: [
    BoardNode('A', .14, .32),
    BoardNode('B', .38, .08),
    BoardNode('C', .4, .78, chalk: Chalk.yellow),
    BoardNode('D', .64, .36),
    BoardNode('E', .86, .82),
  ],
  edges: [
    BoardEdge(0, 1, directed: false),
    BoardEdge(0, 2, directed: false, chalk: Chalk.yellow),
    BoardEdge(1, 3, directed: false),
    BoardEdge(2, 3, directed: false, chalk: Chalk.yellow),
    BoardEdge(2, 4, directed: false, chalk: Chalk.yellow),
    BoardEdge(3, 4, directed: false),
  ],
  note: 'GRAU(C) = 3',
);

const _gDirected = Board(
  nodes: _gVertices,
  edges: [
    BoardEdge(0, 1, chalk: Chalk.cyan),
    BoardEdge(2, 0),
    BoardEdge(1, 3),
    BoardEdge(3, 2),
    BoardEdge(2, 4),
    BoardEdge(4, 3),
  ],
  note: '(A, B): DE A PARA B, MÃO ÚNICA',
);

const _gWeighted = Board(
  nodes: _gVertices,
  edges: [
    BoardEdge(0, 1, directed: false, label: '4'),
    BoardEdge(0, 2, directed: false, label: '2'),
    BoardEdge(1, 3, directed: false, label: '5'),
    BoardEdge(2, 3, directed: false, label: '8'),
    BoardEdge(2, 4, directed: false, label: '10'),
    BoardEdge(3, 4, directed: false, label: '3'),
  ],
  note: 'GRAFO PONDERADO: ARESTAS COM PESO',
);

const _gMatrix = Board(
  nodes: [
    BoardNode('A', .08, .2),
    BoardNode('B', .3, .2),
    BoardNode('C', .08, .82),
    BoardNode('D', .3, .82),
    // Cabeçalho da matriz.
    BoardNode('A', .62, .04, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('B', .72, .04, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('C', .82, .04, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('D', .92, .04, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('A', .52, .26, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('B', .52, .48, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('C', .52, .7, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('D', .52, .92, shape: BoardShape.label, chalk: Chalk.cyan),
    // Linha A.
    BoardNode('0', .62, .26, shape: BoardShape.cell, chalk: Chalk.dim),
    BoardNode('1', .72, .26, shape: BoardShape.cell, chalk: Chalk.yellow),
    BoardNode('1', .82, .26, shape: BoardShape.cell, chalk: Chalk.yellow),
    BoardNode('0', .92, .26, shape: BoardShape.cell, chalk: Chalk.dim),
    // Linha B.
    BoardNode('1', .62, .48, shape: BoardShape.cell, chalk: Chalk.yellow),
    BoardNode('0', .72, .48, shape: BoardShape.cell, chalk: Chalk.dim),
    BoardNode('0', .82, .48, shape: BoardShape.cell, chalk: Chalk.dim),
    BoardNode('1', .92, .48, shape: BoardShape.cell, chalk: Chalk.yellow),
    // Linha C.
    BoardNode('1', .62, .7, shape: BoardShape.cell, chalk: Chalk.yellow),
    BoardNode('0', .72, .7, shape: BoardShape.cell, chalk: Chalk.dim),
    BoardNode('0', .82, .7, shape: BoardShape.cell, chalk: Chalk.dim),
    BoardNode('0', .92, .7, shape: BoardShape.cell, chalk: Chalk.dim),
    // Linha D.
    BoardNode('0', .62, .92, shape: BoardShape.cell, chalk: Chalk.dim),
    BoardNode('1', .72, .92, shape: BoardShape.cell, chalk: Chalk.yellow),
    BoardNode('0', .82, .92, shape: BoardShape.cell, chalk: Chalk.dim),
    BoardNode('0', .92, .92, shape: BoardShape.cell, chalk: Chalk.dim),
  ],
  edges: [
    BoardEdge(0, 1, directed: false),
    BoardEdge(0, 2, directed: false),
    BoardEdge(1, 3, directed: false),
  ],
  note: 'MATRIZ n x n: ESPAÇO O(n²)',
);

const _gList = Board(
  nodes: [
    BoardNode('A:', .1, .1, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('B', .3, .1, shape: BoardShape.box),
    BoardNode('C', .52, .1, shape: BoardShape.box),
    BoardNode('B:', .1, .37, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('A', .3, .37, shape: BoardShape.box),
    BoardNode('D', .52, .37, shape: BoardShape.box),
    BoardNode('C:', .1, .64, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('A', .3, .64, shape: BoardShape.box),
    BoardNode('D:', .1, .91, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('B', .3, .91, shape: BoardShape.box),
    BoardNode('SÓ OS VIZINHOS', .8, .5, shape: BoardShape.label, chalk: Chalk.yellow),
  ],
  edges: [
    BoardEdge(0, 1),
    BoardEdge(1, 2),
    BoardEdge(3, 4),
    BoardEdge(4, 5),
    BoardEdge(6, 7),
    BoardEdge(8, 9),
  ],
  note: 'LISTA DE ADJACÊNCIA',
);

const List<BoardNode> _gSearchNodes = [
  BoardNode('A', .5, .08),
  BoardNode('B', .3, .46),
  BoardNode('C', .7, .46),
  BoardNode('D', .16, .9),
  BoardNode('E', .5, .9),
  BoardNode('F', .84, .9),
];

const List<BoardEdge> _gSearchEdges = [
  BoardEdge(0, 1, directed: false),
  BoardEdge(0, 2, directed: false),
  BoardEdge(1, 3, directed: false),
  BoardEdge(1, 4, directed: false),
  BoardEdge(2, 4, directed: false),
  BoardEdge(2, 5, directed: false),
];

const _gBfs = Board(
  nodes: _gSearchNodes,
  edges: _gSearchEdges,
  walk: [0, 1, 2, 3, 4, 5],
  note: 'BFS (FILA): A B C D E F',
);

const _gDfs = Board(
  nodes: _gSearchNodes,
  edges: _gSearchEdges,
  walk: [0, 1, 3, 4, 2, 5],
  note: 'DFS (PILHA): A B D E C F',
);

const _gSummary = Board(
  nodes: [
    BoardNode('G = (V, A)', .5, .05, shape: BoardShape.label),
    BoardNode('GRAU = ARESTAS NO VÉRTICE', .5, .28, shape: BoardShape.label, chalk: Chalk.yellow),
    BoardNode('DÍGRAFO: ARESTA COM SENTIDO', .5, .51, shape: BoardShape.label),
    BoardNode('MATRIZ: O(n²)', .5, .74, shape: BoardShape.label, chalk: Chalk.cyan),
    BoardNode('BFS = FILA   DFS = PILHA', .5, .97, shape: BoardShape.label, chalk: Chalk.pink),
  ],
);

const _graphs = Lesson(
  title: 'AULA: GRAFOS',
  steps: [
    LessonStep(
      'Olá, turma! Um GRAFO é um conjunto de VÉRTICES ligados por ARESTAS. Escrevemos '
      'G = (V, A). Com isso dá para modelar mapas, redes sociais e até este campus.',
      board: _gBasic,
    ),
    LessonStep(
      'O GRAU de um vértice é o número de arestas ligadas a ele. Aqui no quadro, o C está '
      'ligado ao A, ao D e ao E, então tem grau 3.',
      board: _gDegree,
    ),
    LessonStep(
      'Sua vez: olhando o quadro, qual é o grau do vértice A?',
      check: LessonCheck(
        ['1', '2', '5'],
        answer: 1,
        right: 'Muito bem! O A tem duas arestas: uma com o B e outra com o C.',
        wrong: 'Conte só as arestas que encostam no A, sem olhar o resto do grafo.',
      ),
    ),
    LessonStep(
      'Em um grafo DIRECIONADO, o dígrafo, cada aresta tem um sentido, como rua de mão única. '
      'A aresta (A, B) leva de A até B, mas não de B até A.',
      board: _gDirected,
    ),
    LessonStep(
      'Existe a aresta (A, B) em um dígrafo. Dá para voltar de B para A?',
      check: LessonCheck(
        ['Sempre dá', 'Nunca, é proibido', 'Só se existir também (B, A)'],
        answer: 2,
        right: 'Exato! Para voltar, precisa de outra aresta no sentido contrário.',
        wrong: 'Lembra da rua de mão única: o sentido da aresta importa, mas nada impede outra rua voltando.',
      ),
    ),
    LessonStep(
      'As arestas também podem ter PESO, como a distância entre dois prédios. Aí o grafo é '
      'chamado de PONDERADO.',
      board: _gWeighted,
    ),
    LessonStep(
      'Para guardar um grafo na memória, uma opção é a MATRIZ DE ADJACÊNCIA: uma tabela n por n '
      'em que a célula [i][j] diz se existe aresta. Ela ocupa O(n²) de espaço.',
      board: _gMatrix,
    ),
    LessonStep(
      'A outra opção é a LISTA DE ADJACÊNCIA: cada vértice guarda só a lista dos seus vizinhos. '
      'Gasta bem menos espaço quando o grafo tem poucas arestas.',
      board: _gList,
    ),
    LessonStep(
      'Quanto espaço a matriz de adjacência ocupa com n vértices?',
      check: LessonCheck(
        ['O(n)', 'O(n²)', 'O(1)'],
        answer: 1,
        right: 'Isso! São n linhas com n colunas, existindo aresta ou não.',
        wrong: 'Pense no tamanho da tabela: quantas linhas e quantas colunas ela tem?',
      ),
    ),
    LessonStep(
      'Para percorrer um grafo, a BUSCA EM LARGURA, a BFS, visita por camadas: primeiro os '
      'vizinhos, depois os vizinhos dos vizinhos. Para isso ela usa uma FILA.',
      board: _gBfs,
    ),
    LessonStep(
      'Qual estrutura a BFS usa para guardar os próximos vértices?',
      check: LessonCheck(
        ['Pilha', 'Tabela hash', 'Fila'],
        answer: 2,
        right: 'Perfeito! Primeiro a entrar, primeiro a sair. Por isso ela anda em camadas.',
        wrong: 'Ela visita na mesma ordem em que descobriu os vértices. Que estrutura faz isso?',
      ),
    ),
    LessonStep(
      'Já a BUSCA EM PROFUNDIDADE, a DFS, mergulha o mais fundo possível antes de voltar. '
      'Ela usa uma PILHA, ou a própria recursão.',
      board: _gDfs,
    ),
    LessonStep(
      'Resumindo: G = (V, A), grau conta arestas, dígrafo tem sentido, matriz ocupa O(n²), '
      'BFS usa fila e DFS usa pilha. Agora é com você!',
      board: _gSummary,
    ),
  ],
);
