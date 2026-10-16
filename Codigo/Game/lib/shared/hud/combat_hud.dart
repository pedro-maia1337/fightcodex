import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'boss_hud.dart';

/// The linked_list fight HUD (Módulo 16): the shared [BossHud] — life
/// diamonds, a boss bar with a lagging damage trail, shake on hit, phase
/// thresholds and the exposed-window pulse, the warning callout band —
/// plus the one thing specific to this fight: the **operation ticker**,
/// which echoes every real list mutation (`occupySlot(3)`,
/// `insertAtHead(novoVagao)`) so the player reads the data structure while
/// it changes.
///
/// Until Módulo 15 this drew its own plain bar and pips in the default
/// font; it now shares binary_tree's HUD so both bosses look like one game.
/// The public API (`showOperation`, `showCaption`, `currentOperation`)
/// is unchanged.
class CombatHud extends BossHud {
  CombatHud({
    required int Function() bossHp,
    required this.bossExposedFraction,
    required super.playerHp,
    required super.bossName,
    required int bossMaxHp,
    required List<double> phaseThresholds,
    required String Function() phaseLabel,
    required super.palette,
    bool Function()? hidden,
    super.exposedLabel,
    super.priority,
  }) : super(
          bossHp: () => (bossHp() / bossMaxHp).clamp(0.0, 1.0),
          bossThresholds: () => phaseThresholds,
          bossExposed: bossExposedFraction,
          actLabel: phaseLabel,
          hidden: hidden ?? () => false,
        );

  /// Remaining fraction of the boss's exposed window (0 when closed).
  final double Function() bossExposedFraction;

  Vector2 _screen = Vector2(1280, 720);

  String _operation = '';
  double _operationAge = 0;

  String _caption = '';
  double _captionRemaining = 0;

  @visibleForTesting
  String get currentOperation => _operation;

  @visibleForTesting
  String get lastCaption => _caption;

  @visibleForTesting
  bool get captionVisible => _captionRemaining > 0;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _screen = size.clone();
  }

  void showOperation(String operation) {
    _operation = operation;
    _operationAge = 0;
  }

  /// A teaching line ("Nó removido.", "Fim da linha.") — shown in the
  /// shared callout band.
  void showCaption(String text, {double duration = 1.5}) {
    _caption = text;
    _captionRemaining = duration;
    announce(text);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _operationAge += dt;
    _captionRemaining = math.max(0, _captionRemaining - dt);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    _renderOperation(canvas);
  }

  void _renderOperation(Canvas canvas) {
    if (_operation.isEmpty) {
      return;
    }
    // Fades out after a few seconds so a stale operation does not read as
    // the current one.
    final alpha = (1 - (_operationAge - 2.5) / 1.5).clamp(0.0, 1.0);
    if (alpha <= 0) {
      return;
    }
    final unit = (_screen.y / 720).clamp(0.8, 2.0);
    final size = 8 * unit;
    final text = '> $_operation';
    final paint = TextPaint(
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: size,
        color: const Color(0xFF9BE8FF).withValues(alpha: alpha),
        letterSpacing: size * 0.08,
      ),
    );
    final width = paint.toTextPainter(text).width;
    final at = Vector2(_screen.x / 2, _screen.y - 34 * unit);
    final chip = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(at.x, at.y + size / 2),
        width: width + 22 * unit,
        height: size + 14 * unit,
      ),
      Radius.circular(4 * unit),
    );
    canvas.drawRRect(
      chip,
      Paint()..color = const Color(0xFF07020D).withValues(alpha: 0.7 * alpha),
    );
    paint.render(canvas, text, at, anchor: Anchor.topCenter);
  }
}
