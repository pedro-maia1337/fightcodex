import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/time/hub_time.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('HubClock', () {
    test('começa no horário pedido', () {
      final clock = HubClock(day: 0, hour: 8, minute: 30);

      expect(clock.value.dayLabel, 'SEG');
      expect(clock.value.label, '08:30');
      expect(clock.value.period, HubPeriod.morning);
    });

    test('um segundo real vale um minuto de jogo', () {
      final clock = HubClock(hour: 8);

      clock.tick(60);

      expect(clock.value.label, '09:00');
    });

    test('só notifica quando o minuto muda', () {
      final clock = HubClock(hour: 8);
      var calls = 0;
      clock.addListener(() => calls++);

      clock.tick(0.3);
      clock.tick(0.3);
      expect(calls, 0);

      clock.tick(0.5);
      expect(calls, 1);
    });

    test('períodos do dia', () {
      final clock = HubClock();

      expect((clock..set(hour: 12, minute: 15)).value.period, HubPeriod.lunch);
      expect((clock..set(hour: 15, minute: 0)).value.period, HubPeriod.afternoon);
      expect((clock..set(hour: 18, minute: 30)).value.period, HubPeriod.sunset);
      expect((clock..set(hour: 20, minute: 0)).value.period, HubPeriod.night);
    });

    test('depois das 22:30 vira o dia e volta para 07:00', () {
      final clock = HubClock(day: 0, hour: 22, minute: 29);

      clock.tick(2);

      expect(clock.value.dayLabel, 'TER');
      expect(clock.value.label, '07:00');
    });

    test('sexta vira segunda', () {
      final clock = HubClock(day: 4, hour: 22, minute: 29, persist: false);

      clock.tick(2);

      expect(clock.value.dayLabel, 'SEG');
    });

    test('salva e restaura dia e horário no SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final saved = HubClock(day: 3, hour: 16, minute: 45);
      await saved.save();

      final restored = HubClock(day: 0, hour: 8, minute: 0);
      await restored.load();

      expect(restored.value.dayLabel, 'QUI');
      expect(restored.value.label, '16:45');
      expect(restored.value.period, HubPeriod.afternoon);
    });
  });

  group('ambientColorAt', () {
    test('sem filtro às 08:00', () {
      expect(ambientColorAt(8 * 60).a, 0);
    });

    test('a noite é mais escura que o entardecer', () {
      expect(ambientColorAt(18 * 60).a, greaterThan(0.05));
      expect(ambientColorAt(21 * 60).a, greaterThan(ambientColorAt(18 * 60).a));
    });
  });
}
