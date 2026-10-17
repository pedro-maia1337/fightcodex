// Cobre um jogo Flame com a tela de carregamento até ele terminar de carregar.

import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'pixel_loading_screen.dart';

class GameLoadingCover extends StatefulWidget {
  const GameLoadingCover({
    super.key,
    required this.game,
    required this.label,
    required this.child,
    this.onFinished,
  });

  final FlameGame game;
  final String label;
  final Widget child;
  final VoidCallback? onFinished;

  static const Duration minDuration = Duration(milliseconds: 1400);
  static const Duration timeout = Duration(seconds: 20);
  static const double fadeSeconds = 0.45;

  @override
  State<GameLoadingCover> createState() => _GameLoadingCoverState();
}

class _GameLoadingCoverState extends State<GameLoadingCover> with SingleTickerProviderStateMixin {
  final LoadingClock _clock = LoadingClock();
  late final Ticker _ticker = createTicker(_tick);

  double _stage = 0.05;
  bool _ready = false;
  bool _pausedGame = false;
  bool _fading = false;
  bool _done = false;
  double _opacity = 1;
  double _progress = 0;
  double _speed = 0;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker.start();
    unawaited(_waitForGame());
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    if (_pausedGame && !_fading) widget.game.resumeEngine();
    super.dispose();
  }

  Future<void> _waitForGame() async {
    final game = widget.game;
    final deadline = DateTime.now().add(GameLoadingCover.timeout);
    Duration left() => deadline.difference(DateTime.now());
    try {
      await game.loaded.timeout(left());
      _stage = 0.6;
      while (game.hasLifecycleEvents && left() > Duration.zero) {
        await game.lifecycleEventsProcessed.timeout(left());
        await Future<void>.delayed(Duration.zero);
      }
      await SchedulerBinding.instance.endOfFrame;
    } on TimeoutException {
      _stage = 1;
    }
    if (!mounted) return;
    if (!game.paused) {
      game.pauseEngine();
      _pausedGame = true;
    }
    _stage = 1;
    _ready = true;
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final t = elapsed.inMicroseconds / 1e6;

    final creep = 0.88 * (1 - math.exp(-t / 2.2));
    final goal = _ready ? 1.0 : math.min(0.92, math.max(_stage, creep));
    final before = _progress;
    _progress += (goal - _progress) * math.min(1.0, dt * (_ready ? 4.5 : 2.2));
    if (_ready && goal - _progress < 0.002) _progress = 1;
    if (dt > 0) _speed = _speed * 0.85 + (_progress - before) / dt * 0.15;
    _clock.tick(t, _progress, walking: _speed > 0.015);

    final minSeconds = GameLoadingCover.minDuration.inMicroseconds / 1e6;
    if (!_fading && _ready && _progress >= 1 && t >= minSeconds) {
      _fading = true;
      if (_pausedGame) widget.game.resumeEngine();
    }
    if (_fading) {
      setState(() => _opacity = math.max(0, _opacity - dt / GameLoadingCover.fadeSeconds));
      if (_opacity <= 0) {
        _ticker.stop();
        setState(() => _done = true);
        widget.onFinished?.call();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_done)
          IgnorePointer(
            ignoring: _fading,
            child: Opacity(
              opacity: _opacity,
              child: PixelLoadingScreen(label: widget.label, clock: _clock),
            ),
          ),
      ],
    );
  }
}
