import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/combat/reactive_attack_selector.dart';

void main() {
  test('pausa longa favorece FOR sem atraso do cristal', () {
    final selector = ReactiveAttackSelector();
    selector.observe(Vector2(710, 660), orangeActive: false, dt: 0);
    selector.observe(Vector2(710, 660), orangeActive: false, dt: 3.1);
    expect(selector.choose(orangeActive: false), ReactiveAttack.forLoop);
  });

  test('trocas de altura favorecem IF/ELSE e pequenos tremores não contam', () {
    final selector = ReactiveAttackSelector();
    for (final y in [660.0, 600.0, 595.0, 605.0]) {
      selector.observe(Vector2(710, y), orangeActive: false, dt: 0.2);
    }
    expect(selector.heightChanges, 0);
    selector.observe(Vector2(930, 555), orangeActive: false, dt: 0.2);
    expect(selector.heightChanges, 1);
    expect(selector.choose(orangeActive: false), ReactiveAttack.ifElse);
    selector.observe(Vector2(710, 660), orangeActive: false, dt: 0.2);
    expect(selector.heightChanges, 2);
  });

  test('cristal mantido ativo favorece WHILE e desligá-lo zera a demora', () {
    final selector = ReactiveAttackSelector();
    selector.observe(Vector2(710, 660), orangeActive: true, dt: 0);
    selector.observe(Vector2(810, 660), orangeActive: true, dt: 8.1);
    expect(selector.choose(orangeActive: true), ReactiveAttack.whileLoop);
    selector.observe(Vector2(810, 660), orangeActive: false, dt: 0.1);
    expect(selector.crystalTime, 0);
    expect(
      selector.choose(orangeActive: false),
      isNot(ReactiveAttack.whileLoop),
    );
  });

  test('movimento constante não é classificado como jogador parado', () {
    final selector = ReactiveAttackSelector();
    for (var frame = 0; frame < 600; frame++) {
      selector.observe(
        Vector2(100 + frame * 2.0, 660),
        orangeActive: false,
        dt: 1 / 60,
      );
    }
    expect(selector.stillTime, lessThan(1));
  });

  test('não seleciona nenhum ataque três vezes seguidas', () {
    for (final preferred in ReactiveAttack.values) {
      final selector = ReactiveAttackSelector();
      selector.observe(
        Vector2(710, 660),
        orangeActive: preferred == ReactiveAttack.whileLoop,
        dt: 0,
      );
      selector.observe(
        Vector2(710, preferred == ReactiveAttack.ifElse ? 555 : 660),
        orangeActive: preferred == ReactiveAttack.whileLoop,
        dt: preferred == ReactiveAttack.whileLoop ? 9 : 3.1,
      );
      expect(selector.choose(orangeActive: true), preferred);
      selector.record(preferred);
      expect(selector.choose(orangeActive: true), preferred);
      selector.record(preferred);
      expect(selector.choose(orangeActive: true), isNot(preferred));
    }
  });

  test('memória de altura expira e não força scans pelo resto da luta', () {
    final selector = ReactiveAttackSelector();
    selector.observe(Vector2(710, 660), orangeActive: false, dt: 0);
    selector.observe(Vector2(930, 555), orangeActive: false, dt: 0.2);
    expect(selector.heightChanges, 1);
    selector.observe(Vector2(930, 555), orangeActive: false, dt: 6.1);
    expect(selector.heightChanges, 0);
    expect(selector.choose(orangeActive: false), ReactiveAttack.forLoop);
  });
}
