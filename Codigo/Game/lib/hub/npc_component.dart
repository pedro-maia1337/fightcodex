import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import '../shared/database/npc_repository.dart';
import 'hub_game.dart';

typedef SheetCell = (int, int);

class NpcSheet {
  const NpcSheet(
    this.path, {
    required this.frameW,
    required this.frameH,
    required this.bodyH,
    required this.footY,
  });

  final String path;
  final double frameW;
  final double frameH;
  final double bodyH;
  final double footY;
}

class NpcAnim {
  const NpcAnim(this.sheet, this.cells, {this.stepTime = 1});

  final NpcSheet sheet;
  final List<SheetCell> cells;
  final double stepTime;
}

class NpcSpriteDef {
  const NpcSpriteDef({
    this.front,
    this.walkLeft,
    this.walkRight,
    this.standLeft,
    this.standRight,
    this.poses = const [],
    this.wave,
    this.walkSpeed = 18,
    this.restMin = 3,
    this.restMax = 8,
    this.heightScale = 1,
  });

  final NpcAnim? front;
  final NpcAnim? walkLeft;
  final NpcAnim? walkRight;
  final NpcAnim? standLeft;
  final NpcAnim? standRight;

  final List<NpcAnim> poses;

  final NpcAnim? wave;

  final double walkSpeed;
  final double restMin;
  final double restMax;
  final double heightScale;
}

const NpcSheet _kMaxSheet = NpcSheet(
  'npcs/max/max_sheet.png',
  frameW: 64,
  frameH: 96,
  bodyH: 88,
  footY: 96,
);

const NpcSheet _kTheldoRight = NpcSheet(
  'npcs/theldo/direita.png',
  frameW: 128,
  frameH: 128,
  bodyH: 117,
  footY: 122,
);

const NpcSheet _kTheldoLeft = NpcSheet(
  'npcs/theldo/esquerda.png',
  frameW: 256,
  frameH: 256,
  bodyH: 236,
  footY: 250,
);

const NpcSheet _kSilvioSheet = NpcSheet(
  'npcs/silvio/silvio_sheet.png',
  frameW: 80,
  frameH: 108,
  bodyH: 95,
  footY: 104,
);

const NpcSheet _kIloSheet = NpcSheet(
  'npcs/ilo/ilo_sheet.png',
  frameW: 80,
  frameH: 108,
  bodyH: 94,
  footY: 104,
);

const Map<String, NpcSpriteDef> kNpcSprites = {
  'Max': NpcSpriteDef(
    front: NpcAnim(_kMaxSheet, [(0, 2), (1, 2), (2, 2)], stepTime: 0.45),
    walkLeft: NpcAnim(_kMaxSheet, [(0, 1), (1, 1), (2, 1), (1, 1)], stepTime: 0.16),
    standLeft: NpcAnim(_kMaxSheet, [(2, 0)]),
    poses: [
      NpcAnim(_kMaxSheet, [(1, 3)]),
      NpcAnim(_kMaxSheet, [(2, 3)]),
      NpcAnim(_kMaxSheet, [(3, 3)]),
    ],
    wave: NpcAnim(_kMaxSheet, [(0, 3)]),
  ),
  'Theldo': NpcSpriteDef(
    walkRight: NpcAnim(
      _kTheldoRight,
      [(0, 0), (1, 0), (2, 0), (3, 0), (4, 0), (5, 0), (6, 0), (7, 0)],
      stepTime: 0.14,
    ),
    walkLeft: NpcAnim(
      _kTheldoLeft,
      [(0, 0), (1, 0), (2, 0), (3, 0), (4, 0), (5, 0), (6, 0), (7, 0)],
      stepTime: 0.14,
    ),
    standRight: NpcAnim(_kTheldoRight, [(2, 0)]),
    standLeft: NpcAnim(_kTheldoLeft, [(1, 0)]),
    walkSpeed: 11,
    restMin: 4,
    restMax: 10,
    heightScale: 0.85,
  ),
  'Silvio': NpcSpriteDef(
    front: NpcAnim(_kSilvioSheet, [(0, 3), (3, 3)], stepTime: 0.6),
    walkLeft: NpcAnim(_kSilvioSheet, [(0, 2), (1, 2), (2, 2), (1, 2)], stepTime: 0.16),
    standLeft: NpcAnim(_kSilvioSheet, [(2, 0)]),
    poses: [
      NpcAnim(_kSilvioSheet, [(2, 3)]),
      NpcAnim(_kSilvioSheet, [(3, 0)]),
    ],
    wave: NpcAnim(_kSilvioSheet, [(1, 3)]),
  ),
  'Ilo': NpcSpriteDef(
    front: NpcAnim(_kIloSheet, [(0, 0), (0, 2)], stepTime: 0.6),
    walkLeft: NpcAnim(_kIloSheet, [(0, 1), (1, 1), (2, 1), (1, 1)], stepTime: 0.16),
    standLeft: NpcAnim(_kIloSheet, [(2, 0)]),
    poses: [
      NpcAnim(_kIloSheet, [(1, 3)]),
      NpcAnim(_kIloSheet, [(2, 3)]),
      NpcAnim(_kIloSheet, [(3, 3)]),
    ],
    wave: NpcAnim(_kIloSheet, [(0, 3)]),
  ),
};

const double kNpcBodyH = kPlayerDrawSize * 64 / kPlayerFrameSize;

const double kNpcFootW = 10;
const double kNpcFootH = 5;

const double kNpcTouchMargin = 2;

const double kNpcWanderRadius = 40;

const double kNpcSpacing = 6;

const double kNpcNoticeRadius = 34;
const double kNpcForgetRadius = 46;

const double kNpcWaveCooldown = 12;

class _Clip {
  const _Clip(this.animation, this.sheet, {this.mirrored = false});

  final SpriteAnimation animation;
  final NpcSheet sheet;
  final bool mirrored;
}

class NpcComponent extends SpriteAnimationComponent with HasGameReference<HubGame> {
  NpcComponent(this.npc) : super(anchor: Anchor.bottomCenter);

  final Npc npc;

  final Random _rng = Random();
  late final NpcSpriteDef _def;
  late final Vector2 _home;
  _Clip? _clip;
  _Clip? _front;
  _Clip? _walkLeft;
  _Clip? _walkRight;
  _Clip? _standLeft;
  _Clip? _standRight;
  _Clip? _wave;
  final List<_Clip> _poses = [];

  bool _facingLeft = true;

  Vector2? _target;

  double _restTimer = 0;

  double _poseTimer = 0;

  bool _attending = false;
  double _waveCooldown = 0;

  Rect get footRect => _footAt(position);

  Rect get touchRect => footRect.inflate(kNpcTouchMargin);

  Rect _footAt(Vector2 p) => Rect.fromLTWH(p.x - kNpcFootW / 2, p.y - kNpcFootH, kNpcFootW, kNpcFootH);

  bool get _canWalk => _walkLeft != null && _walkRight != null;

  _Clip? get _stand => _facingLeft ? _standLeft : _standRight;

  @override
  Future<void> onLoad() async {
    final data = game.mapData!;
    position = Vector2(
      npc.x * data.tileWidth * kMapScale,
      npc.y * data.tileHeight * kMapScale,
    );
    _snapToFree();
    _home = position.clone();

    final def = kNpcSprites[npc.nome];
    if (def == null) {
      print('AVISO: NPC "${npc.nome}" sem sprite cadastrado');
      removeFromParent();
      return;
    }
    _def = def;

    _front = await _load(def.front);
    _walkLeft = await _load(def.walkLeft) ?? await _load(def.walkRight, mirrored: true);
    _walkRight = await _load(def.walkRight) ?? await _load(def.walkLeft, mirrored: true);
    _standLeft = await _load(def.standLeft) ?? await _load(def.standRight, mirrored: true);
    _standRight = await _load(def.standRight) ?? await _load(def.standLeft, mirrored: true);
    _wave = await _load(def.wave);
    for (final pose in def.poses) {
      _poses.add((await _load(pose))!);
    }

    paint.filterQuality = FilterQuality.medium;
    _idle();

    _restTimer = _between(1, 6);
  }

  Future<_Clip?> _load(NpcAnim? anim, {bool mirrored = false}) async {
    if (anim == null) return null;
    final sheet = anim.sheet;
    final image = await game.images.load(sheet.path);
    final frameSize = Vector2(sheet.frameW, sheet.frameH);
    final sprites = [
      for (final (col, row) in anim.cells)
        Sprite(image, srcPosition: Vector2(col * sheet.frameW, row * sheet.frameH), srcSize: frameSize),
    ];
    return _Clip(SpriteAnimation.spriteList(sprites, stepTime: anim.stepTime), sheet, mirrored: mirrored);
  }

  void _snapToFree() {
    if (game.groundFree(footRect)) return;
    final origin = position.clone();
    for (var r = 2.0; r <= 60; r += 2) {
      for (var i = 0; i < 16; i++) {
        final a = i * 2 * pi / 16;
        final p = origin + Vector2(cos(a), sin(a)) * r;
        if (game.groundFree(_footAt(p))) {
          position.setFrom(p);
          return;
        }
      }
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _updatePriority();
    if (!_canWalk) return;

    _waveCooldown -= dt;
    final near = _playerDistance();
    final talking = game.dialog.value != null;
    if (talking || near < (_attending ? kNpcForgetRadius : kNpcNoticeRadius)) {
      if (!_attending) {
        _attend(greet: !talking);
      } else if (_poseTimer <= 0 && _front == null) {
        _lookAtPlayer();
        _idle();
      }
      _tickPose(dt);
      return;
    }
    if (_attending) {
      _attending = false;
      _rest();
    }

    if (_target == null) {
      _tickRest(dt);
    } else {
      _tickWalk(dt);
    }
  }

  void _updatePriority() {
    final playerFeet = game.player.position.y + kPlayerH;
    final next = playerFeet < position.y ? kPlayerPriority + 1 : kPlayerPriority - 1;
    if (priority != next) priority = next;
  }

  Vector2 get _playerFeet {
    final p = game.player.position;
    return Vector2(p.x + kPlayerW / 2, p.y + kPlayerH);
  }

  double _playerDistance() => _playerFeet.distanceTo(position);

  void _lookAtPlayer() {
    final dx = _playerFeet.x - position.x;
    if (dx.abs() > 1) _facingLeft = dx < 0;
  }

  void _attend({required bool greet}) {
    _attending = true;
    _target = null;
    _lookAtPlayer();
    if (greet && _wave != null && _waveCooldown <= 0) {
      _waveCooldown = kNpcWaveCooldown;
      _pose(_wave!, 1.6);
    } else {
      _idle();
    }
  }

  void _rest() {
    _target = null;
    _restTimer = _between(_def.restMin, _def.restMax);
    if (_poses.isNotEmpty && _rng.nextDouble() < 0.3) {
      _pose(_poses[_rng.nextInt(_poses.length)], _restTimer * _between(0.5, 0.9));
    } else if (_front != null && _stand != null) {
      _pose(_stand!, _between(0.6, 2));
    } else {
      _idle();
    }
  }

  void _tickRest(double dt) {
    _tickPose(dt);
    _restTimer -= dt;
    if (_restTimer > 0) return;
    final target = _pickTarget();
    if (target == null) {
      _rest();
      return;
    }
    _target = target;
    _poseTimer = 0;
    final dx = target.x - position.x;
    if (dx != 0) _facingLeft = dx < 0;
    _play(_facingLeft ? _walkLeft! : _walkRight!);
  }

  void _tickWalk(double dt) {
    final target = _target!;
    final delta = target - position;
    final dist = delta.length;
    final step = _def.walkSpeed * dt;
    final arrived = dist <= step;
    final next = arrived ? target : position + delta * (step / dist);
    if (!_canStand(next)) {
      _rest();
      return;
    }
    position.setFrom(next);
    if (arrived) _rest();
  }

  Vector2? _pickTarget() {
    for (var i = 0; i < 12; i++) {
      final dx = _between(10, 32) * (_rng.nextBool() ? 1 : -1);
      final dy = dx.abs() * _between(-0.6, 0.6);
      final candidate = position + Vector2(dx, dy);
      if (candidate.distanceTo(_home) > kNpcWanderRadius) continue;
      if (_pathFree(position, candidate)) return candidate;
    }
    return null;
  }

  bool _pathFree(Vector2 from, Vector2 to) {
    final steps = (from.distanceTo(to) / 3).ceil();
    for (var i = 1; i <= steps; i++) {
      final p = from + (to - from) * (i / steps);
      if (!_canStand(p)) return false;
    }
    return true;
  }

  bool _canStand(Vector2 p) {
    final feet = _footAt(p);
    if (!game.groundFree(feet)) return false;
    final crowded = game.npcs.any(
      (n) => n != this && n.isMounted && n.footRect.inflate(kNpcSpacing).overlaps(feet),
    );
    if (crowded) return false;
    final player = game.player.footRectAt(game.player.position);
    return !feet.inflate(kNpcTouchMargin + 2).overlaps(player);
  }

  void _pose(_Clip clip, double duration) {
    _play(clip);
    _poseTimer = duration;
  }

  void _tickPose(double dt) {
    if (_poseTimer <= 0) return;
    _poseTimer -= dt;
    if (_poseTimer <= 0) _idle();
  }

  void _idle() {
    _poseTimer = 0;
    final clip = _front ?? _stand ?? (_facingLeft ? _walkLeft : _walkRight);
    if (clip != null) _play(clip);
  }

  void _play(_Clip clip) {
    if (_clip == clip) return;
    _clip = clip;
    animation = clip.animation;
    final sheet = clip.sheet;
    final drawScale = kNpcBodyH * _def.heightScale / sheet.bodyH;
    size = Vector2(sheet.frameW * drawScale, sheet.frameH * drawScale);
    anchor = Anchor(0.5, sheet.footY / sheet.frameH);
    scale.x = clip.mirrored ? -1 : 1;
  }

  double _between(double a, double b) => a + _rng.nextDouble() * (b - a);
}
