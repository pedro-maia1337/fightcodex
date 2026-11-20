import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/time/npc_schedule.dart';

void main() {
  group('NpcSchedule', () {
    test('escolhe o ponto vigente no horário e às 17:00 todos vão para a saída sul', () {
      final max = kNpcSchedules['Max']!;

      expect(max.at(8 * 60).activity, 'preparando a aula');
      expect(max.at(12 * 60).place, 'DCE');
      expect(max.at(13 * 60 + 29).place, 'DCE');
      expect(max.at(13 * 60 + 30).place, isNull);
      expect(max.at(17 * 60), same(kLeaveCampusStop));
      expect(max.at(17 * 60).place, kCampusExitPlace);
    });

    test('antes do primeiro ponto usa o primeiro', () {
      expect(kNpcSchedules['Max']!.at(0), same(kNpcSchedules['Max']!.stops.first));
    });

    test('todo lugar da agenda existe no mapa', () {
      for (final schedule in kNpcSchedules.values) {
        for (final stop in schedule.stops) {
          if (stop.place != null) expect(placeNamed(stop.place), isNotNull, reason: stop.place);
        }
      }
    });

    test('pontos extras do campus estão registrados', () {
      for (final name in ['CANTINA', 'BIBLIOTECA', 'SABOR', 'PRÉDIO 25', 'GALPÃO A', 'GALPÃO B']) {
        expect(placeNamed(name), isNotNull, reason: name);
      }
    });

    test('atividades têm escalas coerentes', () {
      expect(NpcActivity.idle.wanderScale, 0);
      expect(NpcActivity.study.wanderScale, lessThan(NpcActivity.wander.wanderScale));
      expect(NpcActivity.eat.restScale, greaterThan(NpcActivity.wander.restScale));
    });

    test('pontos em ordem crescente', () {
      for (final schedule in kNpcSchedules.values) {
        final starts = [for (final s in schedule.stops) s.from];
        expect(starts, [...starts]..sort());
      }
    });
  });
}
