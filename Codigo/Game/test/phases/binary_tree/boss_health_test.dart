import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/binary_tree/combat/boss_health.dart';

void main() {
  group('BossHealth', () {
    test('the shell deflects the sword until the core is exposed', () {
      final h = BossHealth(maxHp: 12, actFloors: [8, 4]);
      expect(h.hit(1), BossHitResult.deflected);
      expect(h.hp, 12);

      h.expose(2);
      expect(h.isExposed, isTrue);
      expect(h.hit(2), BossHitResult.damaged);
      expect(h.hp, 10);

      h.tick(2.1);
      expect(h.isExposed, isFalse);
      expect(h.hit(1), BossHitResult.deflected);
    });

    test('pierce damage (a wisp destroyed) ignores the shell', () {
      final h = BossHealth(maxHp: 12, actFloors: [8, 4]);
      expect(h.hit(1, pierce: true), BossHitResult.damaged);
      expect(h.hp, 11);
    });

    test('damage stops at the end of the act and closes the core', () {
      final h = BossHealth(maxHp: 12, actFloors: [8, 4])..expose(5);
      h.hit(3);
      h.hit(3);
      expect(h.hp, 8, reason: 'clamped to the act floor');
      expect(h.actBroken, isTrue);
      expect(h.isExposed, isFalse);
      expect(h.hit(2, pierce: true), BossHitResult.ignored);
      h.expose(5);
      expect(h.isExposed, isFalse, reason: 'no window while the act is over');

      h.beginAct(1);
      expect(h.actBroken, isFalse);
      h.expose(5);
      expect(h.hit(2), BossHitResult.damaged);
      expect(h.hp, 6);
    });

    test('the last act ends at zero: defeated', () {
      final h = BossHealth(maxHp: 12, actFloors: [8, 4]);
      h
        ..breakAct()
        ..beginAct(1)
        ..breakAct()
        ..beginAct(2);
      expect(h.hp, 4);
      h.expose(5);
      h.hit(10);
      expect(h.hp, 0);
      expect(h.isDefeated, isTrue);
    });

    test('thresholds and reset', () {
      final h = BossHealth(maxHp: 48, actFloors: [32, 16]);
      expect(h.thresholds, [32 / 48, 16 / 48]);
      h
        ..breakAct()
        ..beginAct(1)
        ..reset();
      expect(h.hp, 48);
      expect(h.act, 0);
    });
  });
}
