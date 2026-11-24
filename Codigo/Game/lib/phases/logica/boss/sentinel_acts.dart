// Os três atos da luta contra a Sentinela, um por bloco da aula de
// Fundamentos do Felipe Belém (`hub/lesson/lessons.dart`): condição, repetição
// contada e laço `while`. Mesmo molde do `CartographerAct` dos Grafos.

library;

enum SentinelAttack {
  /// `if (ponte >= 2) { esmagar(DIREITA); } else { esmagar(ESQUERDA); }`
  ifElse('IF / ELSE'),

  /// `for (i = 0; i < n; i++) { explodir(ponte[i]); }`
  forLoop('FOR'),

  /// `while (cristal_laranja) { disparar(); }`
  whileCrystal('WHILE'),

  /// `while (x < 3) { disparar(); }` sem o incremento.
  whileCounter('LACO INFINITO'),

  /// A fúria final: o `while (x < 3)` com o martelo e os orbes no corpo.
  fury('FURIA');

  const SentinelAttack(this.title);

  final String title;
}

/// O que acontece quando a vida chega ao piso do ato.
enum SentinelFinale {
  /// O próximo ato começa.
  none,

  /// Fim do Ato I: o bug do `=` (`if (ponte = 2)`) antes de trocar.
  equalsBug,
}

class SentinelAct {
  const SentinelAct({
    required this.numeral,
    required this.name,
    required this.tagline,
    required this.hpFloor,
    required this.attacks,
    this.numbered = false,
    this.finale = SentinelFinale.none,
  });

  final String numeral;
  final String name;
  final String tagline;

  /// Vida em que o ato termina.
  final int hpFloor;

  /// A ordem dos ataques do ato (em ciclo).
  final List<SentinelAttack> attacks;

  /// As pontes ganham as placas 0..4 (a partir do Ato II).
  final bool numbered;

  final SentinelFinale finale;

  String get label => '$numeral · $name';
}

const List<SentinelAct> sentinelActs = [
  SentinelAct(
    numeral: 'ATO I',
    name: 'CONDICAO',
    tagline: 'if / else: so um dos lados roda',
    hpFloor: 24,
    attacks: [SentinelAttack.ifElse],
    finale: SentinelFinale.equalsBug,
  ),
  SentinelAct(
    numeral: 'ATO II',
    name: 'REPETICAO',
    tagline: 'for: calcule os indices antes de pular',
    hpFloor: 12,
    attacks: [
      SentinelAttack.forLoop,
      SentinelAttack.forLoop,
      SentinelAttack.ifElse,
    ],
    numbered: true,
  ),
  SentinelAct(
    numeral: 'ATO III',
    name: 'LACO',
    tagline: 'while: repete enquanto for verdade',
    hpFloor: 0,
    attacks: [
      SentinelAttack.whileCrystal,
      SentinelAttack.forLoop,
      SentinelAttack.whileCounter,
      SentinelAttack.ifElse,
    ],
    numbered: true,
  ),
];
