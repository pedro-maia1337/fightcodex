// Cinemática que quebra o cadeado de uma área, desfaz a névoa em blocos e aponta o professor liberado.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../shared/audio/game_audio.dart';
import '../../shared/audio/ui_sounds.dart';
import '../hub_game.dart';
import 'hub_zones.dart';
import 'pixel_sprites.dart';

const double kCinePanIn = 1.5;
const double kCineBreakEnd = 3.0;
const double kCineRevealEnd = 6.4;
const double kCineFocusStart = 3.3;
const double kCineFocusEnd = 5.2;
const double kCineHoldEnd = 7.0;
const double kCineReturnEnd = 8.3;
const double kCineTotal = 8.5;
const double kCineSkipAfter = 0.4;

const double kCineBreakZoom = 2.1;
const double kCineWideZoom = 1.55;

const double kCinePixel = 1.5;
const double kArrowPixel = 2;
const double kDebrisGravity = 260;

const String kSealRumble = 'seal_rumble.mp3';
const String kSealBurst = 'seal_burst.mp3';
const String kAreaFanfare = 'area_fanfare.mp3';
const String kAreaFound = 'area_found.wav';

double _ease(double t) {
  final x = t.clamp(0.0, 1.0);
  return x < 0.5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;
}

double _window(double t, double a, double b, {double fade = 0.35}) {
  if (t <= a || t >= b) return 0;
  return math.min(1, math.min((t - a) / fade, (b - t) / fade));
}

class _Debris {
  _Debris(this.p, this.v, this.life, this.color, this.size);

  Offset p;
  Offset v;
  double age = 0;
  final double life;
  final Color color;
  final double size;

  bool get dead => age >= life;
}

class ZoneUnlockCinematic extends Component with HasGameReference<HubGame> {
  ZoneUnlockCinematic({required this.zone, required this.onDone, this.audio}) : super(priority: 1002);

  final HubZone zone;
  final void Function(ZoneUnlockCinematic cinematic) onDone;
  final GameAudio? audio;

  double time = 0;
  bool _finished = false;

  late Vector2 _start;
  late double _startZoom;
  late Offset gate;
  late Offset focus;
  late double maxRadius;

  final List<_Debris> _debris = [];
  final math.Random _rng = math.Random(11);
  final Set<int> _cues = {};

  final Paint _pixel = Paint()..isAntiAlias = false;

  bool get finished => _finished;

  double get breakProgress => ((time - kCinePanIn) / (kCineBreakEnd - kCinePanIn)).clamp(0.0, 1.0);

  bool get burst => time >= kCineBreakEnd;

  double get sinceBurst => time - kCineBreakEnd;

  double get revealProgress => ((time - kCineBreakEnd) / (kCineRevealEnd - kCineBreakEnd)).clamp(0.0, 1.0);

  double get revealRadius => burst ? 14 + maxRadius * math.pow(revealProgress, 2.3) : 0;

  double get letterbox {
    if (time < 0.5) return _ease(time / 0.5);
    if (time > kCineTotal - 0.7) return _ease((kCineTotal - time) / 0.7);
    return 1;
  }

  double get flash => burst && sinceBurst < 0.12 ? 1 : 0;

  double get bannerOpacity => _window(time, kCineBreakEnd + 0.1, kCineHoldEnd + 0.6, fade: 0.3);

  double get subtitleOpacity => _window(time, kCineFocusEnd - 0.5, kCineHoldEnd + 0.6, fade: 0.3);

  double get pointer => _window(time, kCineFocusEnd - 0.6, kCineHoldEnd + 0.5, fade: 0.2);

  double get skipHint => time > kCineSkipAfter ? letterbox : 0;

  @override
  void onMount() {
    super.onMount();
    final seals = game.seals!;
    final viewfinder = game.camera.viewfinder;
    _start = viewfinder.position.clone();
    _startZoom = viewfinder.zoom;
    game.camera.stop();
    gate = seals.toWorld(zone.gate);
    focus = _npcFocus() ?? seals.toWorld(zone.focus);
    var far = 0.0;
    for (final p in zone.points) {
      far = math.max(far, (seals.toWorld(p) - gate).distance);
    }
    maxRadius = far * 1.15;
  }

  Offset? _npcFocus() {
    for (final npc in game.npcs) {
      if (npc.npc.nome == zone.npc && npc.isMounted) return Offset(npc.position.x, npc.position.y - 10);
    }
    return null;
  }

  void skip() {
    if (time < kCineSkipAfter) return;
    finish();
  }

  void finish() {
    if (_finished) return;
    _finished = true;
    final viewfinder = game.camera.viewfinder;
    viewfinder.zoom = kZoom;
    viewfinder.position = game.player.position.clone();
    game.camera.follow(game.player);
    removeFromParent();
    onDone(this);
  }

  void _cue(int id, double at, void Function() action) {
    if (time >= at && _cues.add(id)) action();
  }

  void _sound(String file, {double volume = 1}) => audio?.play(file, volume: volume);

  @override
  void update(double dt) {
    super.update(dt);
    if (_finished) return;
    time += dt;

    _cue(0, 0.05, () => UiSounds.instance.play(UiSound.open));
    _cue(1, kCinePanIn, () => _sound(kSealRumble, volume: 0.9));
    _cue(2, kCinePanIn + 0.45, () => UiSounds.instance.play(UiSound.tick));
    _cue(3, kCinePanIn + 0.85, () => UiSounds.instance.play(UiSound.tick));
    _cue(4, kCinePanIn + 1.15, () => UiSounds.instance.play(UiSound.capture));
    _cue(5, kCineBreakEnd, _explode);
    _cue(6, kCineBreakEnd + 0.15, () => _sound(kAreaFanfare, volume: 0.85));
    _cue(7, kCineFocusEnd - 0.2, () => _sound(kAreaFound, volume: 0.8));
    _cue(8, kCineHoldEnd, () => UiSounds.instance.play(UiSound.close));

    _moveCamera();
    for (final d in _debris) {
      d.age += dt;
      d.v = Offset(d.v.dx * math.exp(-1.5 * dt), d.v.dy + kDebrisGravity * dt);
      d.p += d.v * dt;
    }
    _debris.removeWhere((d) => d.dead);

    if (time >= kCineTotal) finish();
  }

  void _moveCamera() {
    final viewfinder = game.camera.viewfinder;
    final home = game.player.position;
    final g = Vector2(gate.dx, gate.dy);
    final f = Vector2(focus.dx, focus.dy);
    Vector2 at;
    double zoom;
    if (time < kCinePanIn) {
      final k = _ease(time / kCinePanIn);
      at = _start + (g - _start) * k;
      zoom = _startZoom + (kCineBreakZoom - _startZoom) * k;
    } else if (time < kCineFocusStart) {
      at = g;
      zoom = kCineBreakZoom;
    } else if (time < kCineFocusEnd) {
      final k = _ease((time - kCineFocusStart) / (kCineFocusEnd - kCineFocusStart));
      at = g + (f - g) * k;
      zoom = kCineBreakZoom + (kCineWideZoom - kCineBreakZoom) * k;
    } else if (time < kCineHoldEnd) {
      at = f;
      zoom = kCineWideZoom;
    } else {
      final k = _ease((time - kCineHoldEnd) / (kCineReturnEnd - kCineHoldEnd));
      at = f + (home - f) * k;
      zoom = kCineWideZoom + (kZoom - kCineWideZoom) * k;
    }
    if (burst && sinceBurst < 0.35) {
      final step = (time * 30).floor().isEven ? 1.5 : -1.5;
      at = at + Vector2(step, -step);
    }
    viewfinder.position = at;
    viewfinder.zoom = zoom;
  }

  void _explode() {
    _sound(kSealBurst);
    UiSounds.instance.play(UiSound.confirm);
    for (final (p, color) in lockPixels(gate, kCinePixel)) {
      final away = p - gate;
      final dir = away.distance < 0.01 ? const Offset(0, -1) : away / away.distance;
      final speed = 40 + _rng.nextDouble() * 90;
      _debris.add(_Debris(
        p,
        Offset(dir.dx * speed, dir.dy * speed - 70 - _rng.nextDouble() * 60),
        0.7 + _rng.nextDouble() * 0.6,
        color,
        kCinePixel * (_rng.nextBool() ? 1 : 2),
      ));
    }
  }

  @override
  void render(Canvas canvas) {
    for (final d in _debris) {
      _pixel.color = d.age > d.life * 0.7 && (d.age * 20).floor().isEven ? const Color(0x00000000) : d.color;
      canvas.drawRect(Rect.fromCenter(center: d.p, width: d.size, height: d.size), _pixel);
    }
    if (pointer > 0) {
      final bounce = (time * 3).floor().isEven ? 0.0 : kArrowPixel;
      final top = Offset(focus.dx - 3.5 * kArrowPixel, focus.dy - 26 + bounce);
      drawPixels(canvas, kArrowDown, top, kArrowPixel, recolor: {'g': zone.color});
    }
  }
}
