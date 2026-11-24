// Relógio do campus: dia da semana, hora, período e a cor da luz ambiente.

import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/save/save_slot_service.dart';

/// Minutos de jogo que passam por segundo real.
const double kHubTimeScale = 1;

/// O dia começa às 07:00 e fecha às 18:00 (quando entra a cutscene de dormir).
const double kHubDayStart = 7 * 60;
const double kHubLeaveTime = 17 * 60;
const double kHubDayEnd = 18 * 60;

/// Dias letivos: segunda a sexta.
const int kHubWeekDays = 5;

const List<String> kHubDayLabels = ['SEG', 'TER', 'QUA', 'QUI', 'SEX'];

enum HubPeriod {
  morning('MANHÃ'),
  lunch('ALMOÇO'),
  afternoon('TARDE'),
  sunset('ENTARDECER'),
  night('NOITE');

  const HubPeriod(this.label);

  final String label;

  static HubPeriod at(int minutes) {
    if (minutes < 12 * 60) return morning;
    if (minutes < 13 * 60 + 30) return lunch;
    if (minutes < 17 * 60) return afternoon;
    if (minutes < 17 * 60 + 35) return sunset;
    return night;
  }
}

/// Cor pintada por cima do mapa ao longo do dia (minuto, cor).
/// A partir das 17:00 entra a máscara escura simulando o anoitecer até as 18:00.
const List<(double, Color)> kAmbientKeys = [
  (7 * 60, Color(0x200A1836)),
  (8 * 60, Color(0x00000000)),
  (12 * 60, Color(0x08FFD875)),
  (15 * 60 + 30, Color(0x14FFA834)),
  (17 * 60, Color(0x42D84315)),
  (17 * 60 + 30, Color(0x7A09122B)),
  (18 * 60, Color(0xBE040814)),
];

Color ambientColorAt(double minutes) {
  if (minutes <= kAmbientKeys.first.$1) return kAmbientKeys.first.$2;
  if (minutes >= kAmbientKeys.last.$1) return kAmbientKeys.last.$2;
  for (var i = 0; i < kAmbientKeys.length - 1; i++) {
    final (fromMin, fromColor) = kAmbientKeys[i];
    final (toMin, toColor) = kAmbientKeys[i + 1];
    if (minutes <= toMin) {
      return Color.lerp(fromColor, toColor, (minutes - fromMin) / (toMin - fromMin))!;
    }
  }
  return kAmbientKeys.last.$2;
}

@immutable
class HubTime {
  const HubTime({required this.day, required this.hour, required this.minute});

  /// 0 = segunda ... 4 = sexta.
  final int day;
  final int hour;
  final int minute;

  int get minutes => hour * 60 + minute;

  HubPeriod get period => HubPeriod.at(minutes);

  String get dayLabel => kHubDayLabels[day];

  String get nextDayLabel => kHubDayLabels[(day + 1) % kHubWeekDays];

  String get label => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) => other is HubTime && other.day == day && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(day, hour, minute);
}

/// Avança o relógio do hub. Só notifica quando muda o minuto, mas a cor
/// ambiente é lida a cada frame para a transição ficar suave.
class HubClock extends ValueNotifier<HubTime> {
  HubClock({
    int day = 0,
    int hour = 8,
    int minute = 0,
    this.scale = kHubTimeScale,
    this.persist = true,
  })  : _day = day,
        _minutes = hour * 60.0 + minute,
        _lastSavedMinute = hour * 60 + minute,
        super(HubTime(day: day, hour: hour, minute: minute));

  static const String _dayKey = 'hub.clock.day';
  static const String _minutesKey = 'hub.clock.minutes';

  String get _scopedDayKey => SaveSlotService.instance.key(_dayKey);
  String get _scopedMinutesKey => SaveSlotService.instance.key(_minutesKey);

  /// Salva automaticamente a cada 10 minutos de jogo para não sobrecarregar o disco.
  static const int kAutoSaveInterval = 10;

  final double scale;
  final bool persist;
  int _day;
  double _minutes;
  int _lastSavedMinute;

  Color get ambient => ambientColorAt(_minutes);

  /// Verdadeiro quando o relógio atingiu o fechamento do campus (18:00).
  bool get reachedDayEnd => _minutes >= kHubDayEnd;

  Future<void> load() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDay = prefs.getInt(_scopedDayKey);
      final savedMinutes = prefs.getDouble(_scopedMinutesKey);
      if (savedDay == null || savedMinutes == null) {
        _day = 0;
        _minutes = 8 * 60.0;
        _lastSavedMinute = 8 * 60;
        _publish();
        return;
      }
      _day = savedDay.clamp(0, kHubWeekDays - 1);
      _minutes = savedMinutes.clamp(kHubDayStart, kHubDayEnd - 1);
      _lastSavedMinute = _minutes.floor();
      _publish();
    } catch (_) {}
  }

  Future<void> resetToStart() async {
    _day = 0;
    _minutes = 8 * 60.0;
    _lastSavedMinute = 8 * 60;
    _publish();
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_scopedDayKey);
      await prefs.remove(_scopedMinutesKey);
    } catch (_) {}
  }

  Future<void> save() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_scopedDayKey, _day);
      await prefs.setDouble(_scopedMinutesKey, _minutes);
      _lastSavedMinute = _minutes.floor();
    } catch (_) {}
  }

  /// Avança o tempo. Se [autoWrap] for falso (usado pelo HubGame), para em
  /// 18:00 para a cutscene de dormir assumir e chamar [advanceToNextMorning].
  void tick(double dt, {bool autoWrap = true}) {
    _minutes += dt * scale;
    var wrapped = false;
    if (_minutes >= kHubDayEnd) {
      if (autoWrap) {
        _minutes = kHubDayStart;
        _day = (_day + 1) % kHubWeekDays;
        wrapped = true;
      } else {
        _minutes = kHubDayEnd;
      }
    }
    _publish();
    final whole = _minutes.floor();
    if (persist && (wrapped || (whole - _lastSavedMinute).abs() >= kAutoSaveInterval)) {
      _lastSavedMinute = whole;
      unawaited(save());
    }
  }

  /// Pula para as 07:00 do próximo dia letivo (chamado no meio da cutscene de dormir).
  void advanceToNextMorning() {
    _day = (_day + 1) % kHubWeekDays;
    _minutes = kHubDayStart;
    _lastSavedMinute = _minutes.floor();
    _publish();
    if (persist) unawaited(save());
  }

  void set({int? day, int? hour, int? minute}) {
    if (day != null) _day = day % kHubWeekDays;
    _minutes = (hour ?? value.hour) * 60.0 + (minute ?? value.minute);
    _publish();
  }

  void _publish() {
    final whole = _minutes.floor();
    value = HubTime(day: _day, hour: whole ~/ 60, minute: whole % 60);
  }
}
