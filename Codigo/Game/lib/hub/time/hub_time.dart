// Relógio do campus: dia da semana, hora, período e a cor da luz ambiente.

import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minutos de jogo que passam por segundo real.
const double kHubTimeScale = 1;

/// O dia começa às 07:00 e acaba às 22:30.
const double kHubDayStart = 7 * 60;
const double kHubDayEnd = 22 * 60 + 30;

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
    if (minutes < 18 * 60) return afternoon;
    if (minutes < 19 * 60) return sunset;
    return night;
  }
}

/// Cor pintada por cima do mapa ao longo do dia (minuto, cor).
const List<(double, Color)> kAmbientKeys = [
  (7 * 60, Color(0x240A1836)),
  (8 * 60, Color(0x00000000)),
  (12 * 60, Color(0x08FFD875)),
  (16 * 60 + 30, Color(0x10FFA834)),
  (18 * 60, Color(0x35E65100)),
  (19 * 60, Color(0x400A1A3F)),
  (20 * 60 + 30, Color(0x55061126)),
  (22 * 60 + 30, Color(0x62050D1E)),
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

  /// Salva automaticamente a cada 10 minutos de jogo para não sobrecarregar o disco.
  static const int kAutoSaveInterval = 10;

  final double scale;
  final bool persist;
  int _day;
  double _minutes;
  int _lastSavedMinute;

  Color get ambient => ambientColorAt(_minutes);

  Future<void> load() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDay = prefs.getInt(_dayKey);
      final savedMinutes = prefs.getDouble(_minutesKey);
      if (savedDay == null || savedMinutes == null) return;
      _day = savedDay.clamp(0, kHubWeekDays - 1);
      _minutes = savedMinutes.clamp(kHubDayStart, kHubDayEnd);
      _lastSavedMinute = _minutes.floor();
      _publish();
    } catch (_) {}
  }

  Future<void> save() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_dayKey, _day);
      await prefs.setDouble(_minutesKey, _minutes);
      _lastSavedMinute = _minutes.floor();
    } catch (_) {}
  }

  void tick(double dt) {
    _minutes += dt * scale;
    var wrapped = false;
    if (_minutes > kHubDayEnd) {
      _minutes = kHubDayStart;
      _day = (_day + 1) % kHubWeekDays;
      wrapped = true;
    }
    _publish();
    final whole = _minutes.floor();
    if (persist && (wrapped || (whole - _lastSavedMinute).abs() >= kAutoSaveInterval)) {
      _lastSavedMinute = whole;
      unawaited(save());
    }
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
