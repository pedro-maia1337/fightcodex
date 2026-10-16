// Nome curto de cada tecla, no alfabeto da fonte PressStart2P.

import 'package:flutter/services.dart';

final Map<LogicalKeyboardKey, String> _names = {
  LogicalKeyboardKey.space: 'ESPAÇO',
  LogicalKeyboardKey.arrowLeft: '←',
  LogicalKeyboardKey.arrowRight: '→',
  LogicalKeyboardKey.arrowUp: '↑',
  LogicalKeyboardKey.arrowDown: '↓',
  LogicalKeyboardKey.enter: 'ENTER',
  LogicalKeyboardKey.numpadEnter: 'NUM ENTER',
  LogicalKeyboardKey.tab: 'TAB',
  LogicalKeyboardKey.backspace: 'BACKSPACE',
  LogicalKeyboardKey.delete: 'DELETE',
  LogicalKeyboardKey.insert: 'INSERT',
  LogicalKeyboardKey.home: 'HOME',
  LogicalKeyboardKey.end: 'END',
  LogicalKeyboardKey.pageUp: 'PG UP',
  LogicalKeyboardKey.pageDown: 'PG DOWN',
  LogicalKeyboardKey.capsLock: 'CAPS',
  LogicalKeyboardKey.shiftLeft: 'SHIFT E',
  LogicalKeyboardKey.shiftRight: 'SHIFT D',
  LogicalKeyboardKey.controlLeft: 'CTRL E',
  LogicalKeyboardKey.controlRight: 'CTRL D',
  LogicalKeyboardKey.altLeft: 'ALT E',
  LogicalKeyboardKey.altRight: 'ALT D',
  LogicalKeyboardKey.metaLeft: 'META E',
  LogicalKeyboardKey.metaRight: 'META D',
};

String keyLabel(LogicalKeyboardKey? key) {
  if (key == null) return '---';
  final known = _names[key];
  if (known != null) return known;
  final label = key.keyLabel.trim();
  if (label.isNotEmpty) return label.toUpperCase();
  return (key.debugName ?? '?').toUpperCase();
}

String keysLabel(Iterable<LogicalKeyboardKey?> keys) =>
    keys.whereType<LogicalKeyboardKey>().map(keyLabel).join(' / ');
