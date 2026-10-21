// Controle na tela (botões e círculo): obrigatório no celular, opcional no computador.

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../sobre/sobre_assets.dart';
import '../settings/game_settings.dart';
import 'touch_input.dart';

enum TouchLayout {
  platformer,

  hub,
}

class TouchControls extends StatefulWidget {
  const TouchControls({
    super.key,
    required this.game,
    this.layout = TouchLayout.platformer,
    this.hidden,
    this.settings,
  });

  final FlameGame game;
  final TouchLayout layout;

  final ValueListenable<bool>? hidden;
  final GameSettings? settings;

  @override
  State<TouchControls> createState() => _TouchControlsState();
}

class _TouchControlsState extends State<TouchControls> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final frame in [
      SobreAssets.avatarFrame,
      SobreAssets.avatarFrameSelected,
    ]) {
      precacheImage(AssetImage(frame), context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings ?? GameSettings.instance;
    final hidden = widget.hidden;
    final layout = widget.layout;
    return ListenableBuilder(
      listenable: Listenable.merge([settings, ?hidden]),
      builder: (context, _) {
        if (!settings.touchControlsVisible || (hidden?.value ?? false)) {
          return const SizedBox.shrink();
        }
        final screen = MediaQuery.sizeOf(context);
        final unit = (screen.shortestSide * 0.13).clamp(48.0, 78.0);
        final stick = layout == TouchLayout.hub ||
            settings.touchStyle == TouchMoveStyle.stick;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.all(unit * 0.3 + 8),
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.bottomLeft,
                  child: stick
                      ? TouchStick(
                          key: const Key('touch-stick'),
                          diameter: unit * 2.5,
                          freeMove: layout == TouchLayout.hub,
                        )
                      : _DirectionPad(
                          key: const Key('touch-dpad'),
                          size: unit * 1.3,
                          gap: unit * 0.25,
                        ),
                ),
                Align(
                  alignment: Alignment.bottomRight,
                  child: layout == TouchLayout.hub
                      ? _button(GameAction.interact, unit * 1.1)
                      : _actions(unit),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _button(GameAction action, double size) => TouchActionButton(
    key: Key('touch-${action.name}'),
    action: action,
    label: touchLabel(action),
    size: size,
    onPressed: () {
      final game = widget.game;
      if (game is TouchActionTarget) {
        (game as TouchActionTarget).onTouchAction(action);
      }
    },
  );

  Widget _actions(double unit) {
    final jump = unit * 1.3;
    final attack = unit * 1.15;
    final dash = unit;
    final interact = unit * 0.8;
    final gap = unit * 0.2;
    return SizedBox(
      width: jump + gap + attack,
      height: jump + gap + dash,
      child: Stack(
        children: [
          Positioned(right: 0, bottom: 0, child: _button(GameAction.jump, jump)),
          Positioned(
            right: jump + gap,
            bottom: 0,
            child: _button(GameAction.attack, attack),
          ),
          Positioned(
            right: (jump - dash) / 2,
            bottom: jump + gap,
            child: _button(GameAction.dash, dash),
          ),
          Positioned(
            right: jump + gap + (attack - interact) / 2,
            bottom: attack + gap,
            child: _button(GameAction.interact, interact),
          ),
        ],
      ),
    );
  }
}

String touchLabel(GameAction action) => switch (action) {
  GameAction.jump => 'PULAR',
  GameAction.attack => 'ATAQUE',
  GameAction.dash => 'DASH',
  GameAction.interact => 'AÇÃO',
  _ => action.label,
};

class _Cap extends StatelessWidget {
  const _Cap({required this.size, required this.pressed, required this.child});

  final double size;
  final bool pressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: pressed ? 1 : 0.72,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PixelNineSlice(
              image: pressed
                  ? SobreAssets.avatarFrameSelected
                  : SobreAssets.avatarFrame,
              centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
              spriteScale: size / 96,
              minSourceSize: 34,
              fill: SettingsColors.capFill,
            ),
            Transform.translate(
              offset: Offset(0, pressed ? 2 : 0),
              child: Padding(
                padding: EdgeInsets.all(size * 0.16),
                child: Center(child: FittedBox(child: child)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TouchActionButton extends StatefulWidget {
  const TouchActionButton({
    super.key,
    required this.action,
    required this.label,
    required this.size,
    this.onPressed,
  });

  final GameAction action;
  final String label;
  final double size;
  final VoidCallback? onPressed;

  @override
  State<TouchActionButton> createState() => _TouchActionButtonState();
}

class _TouchActionButtonState extends State<TouchActionButton> {
  final Set<int> _pointers = {};

  @override
  void dispose() {
    if (_pointers.isNotEmpty) TouchInput.instance.release(widget.action);
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    final first = _pointers.isEmpty;
    setState(() => _pointers.add(event.pointer));
    if (!first) return;
    TouchInput.instance.press(widget.action);
    widget.onPressed?.call();
  }

  void _up(PointerEvent event) {
    if (!mounted || !_pointers.remove(event.pointer)) return;
    setState(() {});
    if (_pointers.isEmpty) TouchInput.instance.release(widget.action);
  }

  @override
  Widget build(BuildContext context) {
    final pressed = _pointers.isNotEmpty;
    return Semantics(
      button: true,
      label: widget.action.label,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: _Cap(
          size: widget.size,
          pressed: pressed,
          child: Text(
            widget.label,
            style: pixelText(
              widget.size * 0.18,
              pressed ? SettingsColors.accent : SettingsColors.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectionPad extends StatefulWidget {
  const _DirectionPad({super.key, required this.size, required this.gap});

  final double size;
  final double gap;

  @override
  State<_DirectionPad> createState() => _DirectionPadState();
}

class _DirectionPadState extends State<_DirectionPad> {
  final Map<int, int> _pointers = {};

  bool get _left => _pointers.containsValue(-1);
  bool get _right => _pointers.containsValue(1);

  @override
  void dispose() {
    TouchInput.instance
      ..release(GameAction.moveLeft)
      ..release(GameAction.moveRight);
    super.dispose();
  }

  void _track(PointerEvent event) {
    if (!mounted) return;
    final width = widget.size * 2 + widget.gap;
    _pointers[event.pointer] = event.localPosition.dx < width / 2 ? -1 : 1;
    _sync();
  }

  void _drop(PointerEvent event) {
    if (mounted && _pointers.remove(event.pointer) != null) _sync();
  }

  void _sync() {
    final touch = TouchInput.instance;
    _left ? touch.press(GameAction.moveLeft) : touch.release(GameAction.moveLeft);
    _right
        ? touch.press(GameAction.moveRight)
        : touch.release(GameAction.moveRight);
    setState(() {});
  }

  Widget _arrow(int direction, bool pressed) => _Cap(
    size: widget.size,
    pressed: pressed,
    child: CustomPaint(
      size: Size(widget.size * 0.34, widget.size * 0.4),
      painter: _ArrowPainter(
        direction: direction,
        color: pressed ? SettingsColors.accent : SettingsColors.text,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Andar para a esquerda ou para a direita',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _track,
        onPointerMove: _track,
        onPointerUp: _drop,
        onPointerCancel: _drop,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _arrow(-1, _left),
            SizedBox(width: widget.gap),
            _arrow(1, _right),
          ],
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter({required this.direction, required this.color});

  final int direction;
  final Color color;

  static const _rows = [
    'X...',
    'XX..',
    'XXX.',
    'XXXX',
    'XXX.',
    'XX..',
    'X...',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.height / (_rows.length + 0.5);
    final width = _rows.first.length * cell;
    final left = (size.width - width) / 2;
    final paint = Paint()..isAntiAlias = false;
    for (final (fill, shift) in [
      (SettingsColors.shadow, cell / 2),
      (color, 0.0),
    ]) {
      paint.color = fill;
      for (var y = 0; y < _rows.length; y++) {
        for (var x = 0; x < _rows[y].length; x++) {
          if (_rows[y][x] != 'X') continue;
          final column = direction > 0 ? x : _rows[y].length - 1 - x;
          canvas.drawRect(
            Rect.fromLTWH(
              left + column * cell + shift,
              y * cell + shift,
              cell,
              cell,
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_ArrowPainter old) =>
      old.direction != direction || old.color != color;
}

class TouchStick extends StatefulWidget {
  const TouchStick({super.key, required this.diameter, this.freeMove = false});

  final double diameter;
  final bool freeMove;

  @override
  State<TouchStick> createState() => _TouchStickState();
}

class _TouchStickState extends State<TouchStick> {
  int? _pointer;
  Offset _tilt = Offset.zero;

  static const double _travel = 0.55;

  @override
  void dispose() {
    if (_pointer != null) TouchInput.instance.setStick(Offset.zero);
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _move(event);
  }

  void _move(PointerEvent event) {
    if (!mounted || event.pointer != _pointer) return;
    final radius = widget.diameter / 2;
    var tilt = (event.localPosition - Offset(radius, radius)) /
        (radius * _travel);
    if (!widget.freeMove) tilt = Offset(tilt.dx, 0);
    if (tilt.distance > 1) tilt = tilt / tilt.distance;
    TouchInput.instance.setStick(tilt);
    setState(() => _tilt = tilt);
  }

  void _up(PointerEvent event) {
    if (!mounted || event.pointer != _pointer) return;
    _pointer = null;
    TouchInput.instance.setStick(Offset.zero);
    setState(() => _tilt = Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final active = _pointer != null;
    return Semantics(
      label: widget.freeMove ? 'Andar' : 'Andar para os lados',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: Opacity(
          opacity: active ? 1 : 0.72,
          child: CustomPaint(
            size: Size.square(widget.diameter),
            painter: _StickPainter(
              tilt: _tilt,
              active: active,
              freeMove: widget.freeMove,
            ),
          ),
        ),
      ),
    );
  }
}

class _StickPainter extends CustomPainter {
  _StickPainter({
    required this.tilt,
    required this.active,
    required this.freeMove,
  });

  final Offset tilt;
  final bool active;
  final bool freeMove;

  static const int _cells = 27;
  static const double _knobRadius = 5.5;

  static const _arrow = ['X..', 'XX.', 'XXX', 'XX.', 'X..'];

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _cells;
    const radius = _cells / 2;
    final paint = Paint()..isAntiAlias = false;

    void dot(double x, double y, Color color) {
      paint.color = color;
      canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), paint);
    }

    for (var y = 0; y < _cells; y++) {
      for (var x = 0; x < _cells; x++) {
        final d = Offset(x + 0.5 - radius, y + 0.5 - radius).distance;
        if (d > radius) continue;
        final Color color;
        if (d > radius - 1.5) {
          color = active ? SettingsColors.accent : SettingsColors.blockEdge;
        } else if (d > radius - 2.5) {
          color = SettingsColors.shadow;
        } else {
          color = SettingsColors.capFill;
        }
        dot(x.toDouble(), y.toDouble(), color);
      }
    }

    final directions = [
      (1, 0),
      (-1, 0),
      if (freeMove) ...[(0, 1), (0, -1)],
    ];
    const center = _cells ~/ 2;
    for (final (dx, dy) in directions) {
      for (var row = 0; row < _arrow.length; row++) {
        for (var col = 0; col < _arrow[row].length; col++) {
          if (_arrow[row][col] != 'X') continue;
          final along = center - 3 - (2 - col);
          final across = row - 2;
          dot(
            (center + dx * along - dy * across).toDouble(),
            (center + dy * along + dx * across).toDouble(),
            SettingsColors.muted,
          );
        }
      }
    }

    final travel = radius * _TouchStickState._travel;
    final cx = center + (tilt.dx * travel).round();
    final cy = center + (tilt.dy * travel).round();
    final reach = _knobRadius.ceil();
    for (final shadow in [true, false]) {
      for (var y = -reach; y <= reach; y++) {
        for (var x = -reach; x <= reach; x++) {
          final d = Offset(x.toDouble(), y.toDouble()).distance;
          if (d > _knobRadius) continue;
          final Color color;
          if (shadow) {
            color = SettingsColors.shadow;
          } else if (d > _knobRadius - 1.2) {
            color = active ? SettingsColors.accent : SettingsColors.text;
          } else if (x < 0 && y < 0 && d > _knobRadius - 2.4) {
            color = SettingsColors.blockLit;
          } else {
            color = SettingsColors.blockEdge;
          }
          final offset = shadow ? 1 : 0;
          dot(
            (cx + x + offset).toDouble(),
            (cy + y + offset).toDouble(),
            color,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_StickPainter old) =>
      old.tilt != tilt || old.active != active || old.freeMove != freeMove;
}
