// Configurações do jogador (volume, teclas e controle na tela), salvas com shared_preferences.

import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ações de gameplay que o jogador pode remapear.
enum GameAction {
  moveLeft('ESQUERDA', [LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowLeft]),
  moveRight('DIREITA', [
    LogicalKeyboardKey.keyD,
    LogicalKeyboardKey.arrowRight,
  ]),
  // No hub anda para cima; nas fases de plataforma também pula.
  moveUp('CIMA', [LogicalKeyboardKey.keyW, LogicalKeyboardKey.arrowUp]),
  moveDown('BAIXO', [LogicalKeyboardKey.keyS, LogicalKeyboardKey.arrowDown]),
  jump('PULAR', [LogicalKeyboardKey.space, null]),
  dash('DASH', [LogicalKeyboardKey.keyC, null]),
  attack('ATAQUE', [LogicalKeyboardKey.keyJ, null]),
  interact('INTERAGIR', [LogicalKeyboardKey.keyE, null]),
  map('MAPA', [LogicalKeyboardKey.tab, null]),
  achievements('CONQUISTAS', [LogicalKeyboardKey.keyQ, null]);

  const GameAction(this.label, this.defaults);

  final String label;
  final List<LogicalKeyboardKey?> defaults;
}

enum TouchMoveStyle {
  buttons('← →'),
  stick('CÍRCULO');

  const TouchMoveStyle(this.label);

  final String label;
}

enum VolumeChannel {
  master('GERAL'),
  music('MÚSICA'),
  sfx('EFEITOS');

  const VolumeChannel(this.label);

  final String label;
}

/// Resultado de [GameSettings.bind], usado pela tela para dar retorno.
sealed class BindResult {
  const BindResult();
}

class BindDone extends BindResult {
  const BindDone();
}

/// A tecla já era de [other]; as duas ações trocaram de tecla.
class BindSwapped extends BindResult {
  const BindSwapped(this.other);
  final GameAction other;
}

/// Recusado: a tecla é a única de [other], que ficaria sem nenhuma.
class BindRejected extends BindResult {
  const BindRejected(this.other);
  final GameAction other;
}

/// Teclas que nunca viram controle: o Esc abre e fecha as configurações.
final Set<LogicalKeyboardKey> reservedKeys = {LogicalKeyboardKey.escape};

class GameSettings extends ChangeNotifier {
  GameSettings._();

  static final GameSettings instance = GameSettings._();

  static const int slotsPerAction = 2;
  static const double volumeStep = 0.1;

  static const String _volumePrefix = 'settings.volume.';
  static const String _keysPrefix = 'settings.keys.';
  static const String _touchEnabledKey = 'settings.touch.enabled';
  static const String _touchStyleKey = 'settings.touch.style';

  static bool get _isTouchPlatform =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  final Map<VolumeChannel, double> _volumes = {
    for (final channel in VolumeChannel.values) channel: 1.0,
  };
  final Map<GameAction, List<LogicalKeyboardKey?>> _bindings = {
    for (final action in GameAction.values) action: List.of(action.defaults),
  };
  bool _touchRequired = _isTouchPlatform;
  bool _touchEnabled = false;
  TouchMoveStyle _touchStyle = TouchMoveStyle.buttons;
  SharedPreferences? _prefs;

  /// Lê o que foi salvo. Sem armazenamento disponível, fica nos padrões.
  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (error) {
      developer.log('configurações não carregadas: $error', name: 'Settings');
      return;
    }
    final prefs = _prefs!;
    for (final channel in VolumeChannel.values) {
      final value = prefs.getDouble('$_volumePrefix${channel.name}');
      if (value != null) _volumes[channel] = _snap(value);
    }
    final loaded = <GameAction, List<LogicalKeyboardKey?>>{};
    for (final action in GameAction.values) {
      final stored = prefs.getStringList('$_keysPrefix${action.name}');
      if (stored == null || stored.length != slotsPerAction) continue;
      loaded[action] = [for (final id in stored) _decodeKey(id)];
    }
    if (_isValid({..._bindings, ...loaded})) _bindings.addAll(loaded);
    _touchEnabled = prefs.getBool(_touchEnabledKey) ?? false;
    final style = prefs.getString(_touchStyleKey);
    _touchStyle = TouchMoveStyle.values.firstWhere(
      (s) => s.name == style,
      orElse: () => TouchMoveStyle.buttons,
    );
    notifyListeners();
  }

  double volume(VolumeChannel channel) => _volumes[channel]!;

  /// Volume final de músicas e de efeitos, já multiplicado pelo geral.
  double get musicGain =>
      _volumes[VolumeChannel.master]! * _volumes[VolumeChannel.music]!;
  double get sfxGain =>
      _volumes[VolumeChannel.master]! * _volumes[VolumeChannel.sfx]!;

  void setVolume(VolumeChannel channel, double value) {
    final snapped = _snap(value);
    if (_volumes[channel] == snapped) return;
    _volumes[channel] = snapped;
    _save((p) => p.setDouble('$_volumePrefix${channel.name}', snapped));
    notifyListeners();
  }

  void stepVolume(VolumeChannel channel, int steps) =>
      setVolume(channel, volume(channel) + steps * volumeStep);

  List<LogicalKeyboardKey?> keysFor(GameAction action) =>
      List.unmodifiable(_bindings[action]!);

  bool isPressed(GameAction action, Set<LogicalKeyboardKey> pressed) =>
      _bindings[action]!.any((key) => key != null && pressed.contains(key));

  bool matches(GameAction action, LogicalKeyboardKey key) =>
      _bindings[action]!.contains(key);

  GameAction? actionFor(LogicalKeyboardKey key) {
    for (final entry in _bindings.entries) {
      if (entry.value.contains(key)) return entry.key;
    }
    return null;
  }

  /// Os jogos ignoram seus atalhos de debug quando a tecla é um controle.
  bool isBound(LogicalKeyboardKey key) => actionFor(key) != null;

  /// Põe [key] em [slot] de [action]. Se outra ação já usava a tecla, ela
  /// recebe a tecla antiga deste slot, para nunca haver tecla repetida.
  BindResult bind(GameAction action, int slot, LogicalKeyboardKey key) {
    assert(!reservedKeys.contains(key));
    final keys = _bindings[action]!;
    final previous = keys[slot];
    if (previous == key) return const BindDone();

    GameAction? other;
    int? otherSlot;
    for (final entry in _bindings.entries) {
      final index = entry.value.indexOf(key);
      if (index >= 0) {
        other = entry.key;
        otherSlot = index;
        break;
      }
    }

    if (other == action) {
      // A tecla estava no outro slot da mesma ação: só troca de lugar.
      keys[otherSlot!] = previous;
      keys[slot] = key;
    } else if (other != null) {
      final otherKeys = _bindings[other]!;
      final remaining = otherKeys.where((k) => k != null).length;
      if (previous == null && remaining == 1) return BindRejected(other);
      otherKeys[otherSlot!] = previous;
      keys[slot] = key;
      _saveKeys(other);
    } else {
      keys[slot] = key;
    }
    _saveKeys(action);
    notifyListeners();
    return other == null || other == action
        ? const BindDone()
        : BindSwapped(other);
  }

  /// Limpa um slot, desde que a ação continue com alguma tecla.
  bool clear(GameAction action, int slot) {
    final keys = _bindings[action]!;
    if (keys[slot] == null) return true;
    if (keys.where((k) => k != null).length <= 1) return false;
    keys[slot] = null;
    _saveKeys(action);
    notifyListeners();
    return true;
  }

  void resetControls() {
    for (final action in GameAction.values) {
      _bindings[action] = List.of(action.defaults);
      _saveKeys(action);
    }
    notifyListeners();
  }

  void resetAudio() {
    for (final channel in VolumeChannel.values) {
      _volumes[channel] = 1.0;
      _save((p) => p.setDouble('$_volumePrefix${channel.name}', 1.0));
    }
    notifyListeners();
  }

  bool get touchRequired => _touchRequired;

  bool get touchEnabled => _touchEnabled;

  bool get touchControlsVisible => _touchRequired || _touchEnabled;

  TouchMoveStyle get touchStyle => _touchStyle;

  void setTouchEnabled(bool value) {
    if (_touchEnabled == value) return;
    _touchEnabled = value;
    _save((p) => p.setBool(_touchEnabledKey, value));
    notifyListeners();
  }

  void setTouchStyle(TouchMoveStyle style) {
    if (_touchStyle == style) return;
    _touchStyle = style;
    _save((p) => p.setString(_touchStyleKey, style.name));
    notifyListeners();
  }

  void resetTouch() {
    _touchEnabled = false;
    _touchStyle = TouchMoveStyle.buttons;
    _save((p) => p.setBool(_touchEnabledKey, false));
    _save((p) => p.setString(_touchStyleKey, TouchMoveStyle.buttons.name));
    notifyListeners();
  }

  @visibleForTesting
  set debugTouchRequired(bool value) {
    _touchRequired = value;
    notifyListeners();
  }

  /// Volta tudo ao padrão sem gravar; só para testes.
  @visibleForTesting
  void debugReset() {
    for (final channel in VolumeChannel.values) {
      _volumes[channel] = 1.0;
    }
    for (final action in GameAction.values) {
      _bindings[action] = List.of(action.defaults);
    }
    _touchRequired = false;
    _touchEnabled = false;
    _touchStyle = TouchMoveStyle.buttons;
    _prefs = null;
    notifyListeners();
  }

  void _saveKeys(GameAction action) {
    final encoded = [
      for (final key in _bindings[action]!) key?.keyId.toString() ?? '',
    ];
    _save((p) => p.setStringList('$_keysPrefix${action.name}', encoded));
  }

  void _save(Future<bool> Function(SharedPreferences prefs) write) {
    final prefs = _prefs;
    if (prefs == null) return;
    unawaited(
      write(prefs).then<void>((_) {}).catchError((Object error) {
        developer.log('configuração não salva: $error', name: 'Settings');
      }),
    );
  }

  static double _snap(double value) =>
      ((value.clamp(0.0, 1.0) / volumeStep).round() * volumeStep).clamp(
        0.0,
        1.0,
      );

  static LogicalKeyboardKey? _decodeKey(String id) {
    final keyId = int.tryParse(id);
    if (keyId == null) return null;
    return LogicalKeyboardKey.findKeyByKeyId(keyId) ??
        LogicalKeyboardKey(keyId);
  }

  /// Dados corrompidos (tecla repetida, ação sem tecla) voltam ao padrão.
  static bool _isValid(Map<GameAction, List<LogicalKeyboardKey?>> bindings) {
    final seen = <LogicalKeyboardKey>{};
    for (final keys in bindings.values) {
      if (keys.every((k) => k == null)) return false;
      for (final key in keys.whereType<LogicalKeyboardKey>()) {
        if (reservedKeys.contains(key) || !seen.add(key)) return false;
      }
    }
    return true;
  }
}
