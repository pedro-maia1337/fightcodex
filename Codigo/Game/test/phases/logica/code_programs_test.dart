import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/code/code_programs.dart';

void main() {
  group('if/else', () {
    test('a condição verdadeira esmaga o lado do if; a falsa, o do else', () {
      const program = IfElseProgram(
        variable: 'ponte',
        value: 3,
        op: CompareOp.greaterEqual,
        constant: 2,
        ifSide: ArenaSide.right,
      );
      expect(program.condition, isTrue);
      expect(program.smashed, ArenaSide.right);
      expect(program.safe, ArenaSide.left);
      expect(program.lines.first, 'if (ponte >= 2) {');
      expect(program.lines[1], '  esmagar(DIREITA);');
      expect(program.lines[3], '  esmagar(ESQUERDA);');
      expect(program.takenLine, 1);

      const off = IfElseProgram(
        variable: 'ponte',
        value: 2,
        op: CompareOp.greater,
        constant: 2,
        ifSide: ArenaSide.right,
      );
      expect(off.condition, isFalse);
      expect(off.smashed, ArenaSide.left);
      expect(off.takenLine, 3);
    });

    test('os operadores comparam como na aula', () {
      expect(CompareOp.equal.apply(2, 2), isTrue);
      expect(CompareOp.notEqual.apply(2, 2), isFalse);
      expect(CompareOp.lessEqual.apply(2, 2), isTrue);
      expect(CompareOp.less.apply(2, 2), isFalse);
      expect(CompareOp.greater.apply(3, 2), isTrue);
      expect(CompareOp.greaterEqual.apply(1, 2), isFalse);
    });

    test('o sorteio dá os dois resultados e os dois lados', () {
      final random = math.Random(1);
      final results = <bool>{};
      final sides = <ArenaSide>{};
      final ops = <CompareOp>{};
      for (var i = 0; i < 200; i++) {
        final p = IfElseProgram.random(random);
        results.add(p.condition);
        sides.add(p.smashed);
        ops.add(p.op);
        // O resultado sai do próprio texto do código.
        expect(p.op.apply(p.value, p.constant), p.condition);
      }
      expect(results, {true, false});
      expect(sides, {ArenaSide.left, ArenaSide.right});
      expect(ops, CompareOp.values.toSet());
    });
  });

  group('bug do =', () {
    test('com = é sempre verdadeiro e a Memória guarda o 2', () {
      const bug = EqualsBugProgram(value: 4);
      expect(bug.condition, isTrue);
      expect(bug.memoryAfter, 2);
      expect(bug.lines.first, 'if (ponte = 2) {');
    });

    test('com == compara de verdade e a Memória fica como estava', () {
      final fixed = const EqualsBugProgram(value: 4).fix();
      expect(fixed.operator, '==');
      expect(fixed.condition, isFalse);
      expect(fixed.memoryAfter, 4);
      expect(fixed.lines.first, 'if (ponte == 2) {');
    });
  });

  group('for', () {
    test('i < n conta de 0 a n-1', () {
      const p = ForProgram(variant: ForVariant.counted, start: 0, n: 3);
      expect(p.indices, [0, 1, 2]);
      expect(p.safe, [3, 4]);
      expect(p.lines.first, 'for (i = 0; i < n; i++) {');
    });

    test('i += 2 pula de dois em dois', () {
      const p = ForProgram(variant: ForVariant.stepTwo, start: 1, n: 5);
      expect(p.indices, [1, 3]);
      expect(p.lines.first, 'for (i = 1; i < n; i += 2) {');
    });

    test('i <= n roda uma vez a mais (o erro de "um a mais")', () {
      const p = ForProgram(variant: ForVariant.inclusive, start: 0, n: 2);
      expect(p.indices, [0, 1, 2]);
      expect(p.lines.first, 'for (i = 0; i <= n; i++) {');
    });

    test('o sorteio sempre deixa uma ponte segura e explode pelo menos duas', () {
      final random = math.Random(3);
      final variants = <ForVariant>{};
      for (var i = 0; i < 300; i++) {
        final p = ForProgram.random(random);
        variants.add(p.variant);
        expect(p.indices.length, inInclusiveRange(2, 4));
        expect(p.safe, isNotEmpty);
        expect(p.indices.every((b) => b >= 0 && b < 5), isTrue);
      }
      expect(variants, ForVariant.values.toSet());
    });
  });

  group('while', () {
    test('sem o incremento o x não muda; três golpes na runa param o laço', () {
      var p = const WhileProgram(WhileVariant.counter);
      expect(p.condition, isTrue);
      expect(p.lines, contains('  // falta o x = x + 1'));
      p = p.increment().increment();
      expect(p.x, 2);
      expect(p.condition, isTrue);
      p = p.increment();
      expect(p.condition, isFalse);
    });
  });
}
