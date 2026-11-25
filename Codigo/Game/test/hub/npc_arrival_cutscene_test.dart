import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/npc_component.dart';
import 'package:linked_list_first_phase/hub/progression/npc_arrival_cutscene.dart';

void main() {
  group('buildNpcArrivalInfo', () {
    test('retorna null quando não há nomes ou tier inválido', () {
      expect(buildNpcArrivalInfo(0, const [], Vector2.zero()), isNull);
      expect(buildNpcArrivalInfo(4, const ['Ane Madjarian'], Vector2.zero()), isNull);
    });

    test('monta apresentação com retratos válidos para cada tier (Belém e bosses 1..3)', () {
      for (var tier = 0; tier <= 3; tier++) {
        final names = kNpcUnlockTier.entries
            .where((e) => e.value == tier)
            .map((e) => e.key)
            .toList();
        final info = buildNpcArrivalInfo(tier, names, Vector2(-100, 300));
        expect(info, isNotNull, reason: 'tier $tier');
        expect(info!.tier, tier);
        expect(info.members.length, names.length);
        expect(info.subtitle.toUpperCase(), contains('SAÍDA'));
        for (final m in info.members) {
          expect(m.firstName, isNotEmpty);
          expect(m.portrait, isNotNull, reason: '${m.name} deve ter retrato');
        }
      }
    });
  });
}
