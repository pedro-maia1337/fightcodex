// Os programas que a Sentinela executa. Lógica pura (sem Flame): cada
// golpe sorteia um programa, o Terminal mostra as linhas, a Memória mostra
// as variáveis, e o resultado (que lado esmaga, que pontes explodem) sai
// daqui — o jogador que lê o código chega à mesma resposta.
//
// O conteúdo segue a aula de Fundamentos do Felipe Belém
// (`hub/lesson/lessons.dart`): variáveis (_fbVars), if/else (_fbIf),
// operadores e o "um = guarda, dois == comparam" (_fbOps), while (_fbWhile),
// laço infinito (_fbInfinite) e for (_fbFor).

import 'dart:math' as math;

/// Lado da arena em relação à Sentinela.
enum ArenaSide {
  left('ESQUERDA'),
  right('DIREITA');

  const ArenaSide(this.word);

  final String word;

  ArenaSide get other => this == left ? right : left;
}

/// Operadores de comparação da aula (`== != < > <= >=`).
enum CompareOp {
  greaterEqual('>='),
  greater('>'),
  lessEqual('<='),
  less('<'),
  equal('=='),
  notEqual('!=');

  const CompareOp(this.symbol);

  final String symbol;

  bool apply(int a, int b) => switch (this) {
    greaterEqual => a >= b,
    greater => a > b,
    lessEqual => a <= b,
    less => a < b,
    equal => a == b,
    notEqual => a != b,
  };
}

/// Nomes das variáveis da Memória no `if`: os do quadro de variáveis do
/// Felipe Belém (nota, vidas, idade) e a ponte da arena.
const List<String> ifVariables = ['ponte', 'nota', 'vidas', 'idade'];

int _valueFor(String variable, math.Random random) => switch (variable) {
  'nota' => 40 + random.nextInt(51),
  'idade' => 10 + random.nextInt(21),
  'vidas' => random.nextInt(6),
  _ => random.nextInt(5),
};

/// O `if/else` do Ato I: `if (ponte >= 2) { esmagar(DIREITA); } else {
/// esmagar(ESQUERDA); }`, com o valor da variável na Memória.
class IfElseProgram {
  const IfElseProgram({
    required this.variable,
    required this.value,
    required this.op,
    required this.constant,
    required this.ifSide,
  });

  /// Sorteia um programa. Os dois resultados (verdadeiro e falso) saem com
  /// a mesma chance, e o valor costuma ficar perto do limite (o caso que
  /// pede atenção ao operador: `2 >= 2`, `2 > 2`).
  factory IfElseProgram.random(
    math.Random random, {
    List<CompareOp> ops = CompareOp.values,
    List<String> variables = ifVariables,
  }) {
    final variable = variables[random.nextInt(variables.length)];
    final op = ops[random.nextInt(ops.length)];
    final value = _valueFor(variable, random);
    final wantTrue = random.nextBool();
    // A constante: o próprio valor ou um vizinho, escolhida para o
    // resultado sorteado.
    final candidates = [
      for (var d = -2; d <= 2; d++) value + d,
    ].where((c) => c >= 0 && op.apply(value, c) == wantTrue).toList();
    final constant = candidates.isEmpty
        ? value
        : candidates[random.nextInt(candidates.length)];
    return IfElseProgram(
      variable: variable,
      value: value,
      op: op,
      constant: constant,
      ifSide: random.nextBool() ? ArenaSide.right : ArenaSide.left,
    );
  }

  final String variable;
  final int value;
  final CompareOp op;
  final int constant;

  /// O lado esmagado quando a condição é verdadeira (o do `else` é o
  /// outro).
  final ArenaSide ifSide;

  bool get condition => op.apply(value, constant);

  /// O lado que o martelo esmaga.
  ArenaSide get smashed => condition ? ifSide : ifSide.other;

  /// O lado seguro.
  ArenaSide get safe => smashed.other;

  String get conditionText => '$variable ${op.symbol} $constant';

  List<String> get lines => [
    'if ($conditionText) {',
    '  esmagar(${ifSide.word});',
    '} else {',
    '  esmagar(${ifSide.other.word});',
    '}',
  ];

  /// Linha do Terminal que roda (o ramo escolhido).
  int get takenLine => condition ? 1 : 3;
}

/// O bug do `=` (fim do Ato I): `if (ponte = 2)` guarda o 2 em vez de
/// comparar, é sempre verdadeiro e os dois lados explodem. Golpear a runa
/// do operador troca o `=` pelo `==`.
class EqualsBugProgram {
  const EqualsBugProgram({required this.value, this.fixed = false});

  /// O valor que estava na Memória antes do bug.
  final int value;
  final bool fixed;

  static const String variable = 'ponte';
  static const int constant = 2;

  EqualsBugProgram fix() => EqualsBugProgram(value: value, fixed: true);

  String get operator => fixed ? '==' : '=';

  /// Depois de rodar: com `=`, a Memória fica com o 2 (o `=` guardou).
  int get memoryAfter => fixed ? value : constant;

  /// Com `==`, a condição compara de verdade.
  bool get condition => fixed ? value == constant : true;

  List<String> get lines => [
    'if ($variable $operator $constant) {',
    '  esmagar(DIREITA);',
    '} else {',
    '  esmagar(ESQUERDA);',
    '}',
  ];
}

/// As variações do `for` no Ato II.
enum ForVariant {
  /// `for (i = 0; i < n; i++)`: 0, 1, ..., n-1.
  counted,

  /// `for (i = a; i < n; i += 2)`: pula de dois em dois.
  stepTwo,

  /// `for (i = a; i <= n; i++)`: o "um a mais" (inclui o n).
  inclusive,
}

/// O `for` do Ato II: cada volta explode a ponte `i`.
class ForProgram {
  const ForProgram({
    required this.variant,
    required this.start,
    required this.n,
  });

  /// Sorteia um `for` que deixa pelo menos uma ponte (de 0 a 4) segura e
  /// explode pelo menos duas.
  factory ForProgram.random(
    math.Random random, {
    List<ForVariant> variants = ForVariant.values,
  }) {
    for (var tries = 0; tries < 50; tries++) {
      final variant = variants[random.nextInt(variants.length)];
      final program = switch (variant) {
        ForVariant.counted => ForProgram(
          variant: variant,
          start: 0,
          n: 2 + random.nextInt(3),
        ),
        ForVariant.stepTwo => ForProgram(
          variant: variant,
          start: random.nextInt(2),
          n: 3 + random.nextInt(3),
        ),
        ForVariant.inclusive => ForProgram(
          variant: variant,
          start: random.nextInt(2),
          n: 1 + random.nextInt(3),
        ),
      };
      final count = program.indices.length;
      // A ponte 2 é o chão da Sentinela (fechado durante os ataques): tem
      // de sobrar outra ponte segura.
      if (count >= 2 &&
          count <= bridgeCount - 1 &&
          program.safe.any((b) => b != 2)) {
        return program;
      }
    }
    return const ForProgram(variant: ForVariant.counted, start: 0, n: 3);
  }

  static const int bridgeCount = 5;

  final ForVariant variant;
  final int start;

  /// O limite, guardado na Memória.
  final int n;

  int get step => variant == ForVariant.stepTwo ? 2 : 1;

  String get compare => variant == ForVariant.inclusive ? '<=' : '<';

  String get increment => step == 2 ? 'i += 2' : 'i++';

  /// Os valores do `i`, na ordem (só os que existem como ponte).
  List<int> get indices => [
    for (
      var i = start;
      variant == ForVariant.inclusive ? i <= n : i < n;
      i += step
    )
      if (i < bridgeCount) i,
  ];

  /// As pontes que não explodem.
  List<int> get safe => [
    for (var b = 0; b < bridgeCount; b++)
      if (!indices.contains(b)) b,
  ];

  List<String> get lines => [
    'for (i = $start; i $compare n; $increment) {',
    '  explodir(ponte[i]);',
    '}',
  ];
}

/// Os dois `while` do Ato III.
enum WhileVariant {
  /// `while (cristal_laranja) { disparar(); }`: quebra golpeando o cristal.
  crystal,

  /// `while (x < 3) { disparar(); }` sem o incremento: o jogador golpeia a
  /// runa `x = x + 1` até o x chegar a 3.
  counter,
}

class WhileProgram {
  const WhileProgram(this.variant, {this.x = 0, this.limit = 3});

  final WhileVariant variant;
  final int x;
  final int limit;

  bool get condition =>
      variant == WhileVariant.counter ? x < limit : true;

  WhileProgram increment() => WhileProgram(variant, x: x + 1, limit: limit);

  List<String> get lines => switch (variant) {
    WhileVariant.crystal => [
      'while (cristal_laranja) {',
      '  disparar();',
      '}',
    ],
    WhileVariant.counter => [
      'x = 0;',
      'while (x < $limit) {',
      '  disparar();',
      '  // falta o x = x + 1',
      '}',
    ],
  };
}
