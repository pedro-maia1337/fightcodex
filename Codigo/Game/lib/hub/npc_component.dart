import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

import '../shared/database/npc_repository.dart';
import 'hub_game.dart';

typedef SheetCell = (int, int);

class NpcSpriteDef {
  const NpcSpriteDef({
    required this.sheet,
    required this.frameSize,
    required this.idleRow,
    required this.idleFrames,
    this.stepTime = 0.45,
    this.walkFrames = const [],
    this.walkStepTime = 0.16,
    this.walkFacesLeft = true,
    this.stand,
    this.poses = const [],
    this.wave,
  });

  final String sheet;
  final Vector2 frameSize;
  final int idleRow;
  final int idleFrames;
  final double stepTime;

  final List<SheetCell> walkFrames;
  final double walkStepTime;
  final bool walkFacesLeft;

  final SheetCell? stand;

  final List<SheetCell> poses;

  final SheetCell? wave;
}

final Map<String, NpcSpriteDef> kNpcSprites = {
  'Max': NpcSpriteDef(
    sheet: 'npcs/max/max_sheet.png',
    frameSize: Vector2(64, 96),
    idleRow: 2,
    idleFrames: 3,
    walkFrames: const [(0, 1), (1, 1), (2, 1), (1, 1)],
    stand: (2, 0),
    poses: const [(1, 3), (2, 3), (3, 3)],
    wave: (0, 3),
  ),
};

const double kNpcDrawH = kPlayerDrawSize * 64 / kPlayerFrameSize * 96 / 88;

const double kNpcFootW = 10;
const double kNpcFootH = 5;

const double kNpcTouchMargin = 2;

const double kNpcWanderRadius = 40;

const double kNpcWalkSpeed = 18;

const double kNpcNoticeRadius = 34;
const double kNpcForgetRadius = 46;

const double kNpcWaveCooldown = 12;

class NpcComponent extends SpriteAnimationComponent with HasGameReference<HubGame> {
  NpcComponent(this.npc) : super(anchor: Anchor.bottomCenter);

  final Npc npc;

  final Random _rng = Random();
  late final NpcSpriteDef _def;
  late final Vector2 _home;
  late final SpriteAnimation _idleAnim;
  SpriteAnimation? _walkAnim;
  SpriteAnimation? _standAnim;
  SpriteAnimation? _waveAnim;
  final List<SpriteAnimation> _poseAnims = [];

  Vector2? _target;

  double _restTimer = 0;

  double _poseTimer = 0;

  bool _attending = false;
  double _waveCooldown = 0;

  Rect get footRect => _footAt(position);

  Rect get touchRect => footRect.inflate(kNpcTouchMargin);

  Rect _footAt(Vector2 p) => Rect.fromLTWH(p.x - kNpcFootW / 2, p.y - kNpcFootH, kNpcFootW, kNpcFootH);

  @override
  Future<void> onLoad() async {
    final data = game.mapData!;
    position = Vector2(
      npc.x * data.tileWidth * kMapScale,
      npc.y * data.tileHeight * kMapScale,
    );
    _home = position.clone();

    final def = kNpcSprites[npc.nome];
    if (def == null) {
      print('AVISO: NPC "${npc.nome}" sem sprite cadastrado');
      removeFromParent();
      return;
    }
    _def = def;
    final image = await game.images.load(def.sheet);
    Sprite cell(SheetCell c) => Sprite(
          image,
          srcPosition: Vector2(c.$1 * def.frameSize.x, c.$2 * def.frameSize.y),
          srcSize: def.frameSize,
        );
    SpriteAnimation still(SheetCell c) => SpriteAnimation.spriteList([cell(c)], stepTime: 1);

    _idleAnim = SpriteAnimation.spriteList(
      [for (var i = 0; i < def.idleFrames; i++) cell((i, def.idleRow))],
      stepTime: def.stepTime,
    );
    if (def.walkFrames.isNotEmpty) {
      _walkAnim = SpriteAnimation.spriteList(def.walkFrames.map(cell).toList(), stepTime: def.walkStepTime);
    }
    if (def.stand != null) _standAnim = still(def.stand!);
    if (def.wave != null) _waveAnim = still(def.wave!);
    _poseAnims.addAll(def.poses.map(still));

    animation = _idleAnim;
    size = Vector2(kNpcDrawH * def.frameSize.x / def.frameSize.y, kNpcDrawH);
    paint.filterQuality = FilterQuality.medium;

    _restTimer = _between(1, 6);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _updatePriority();
    if (_walkAnim == null) return;

    _waveCooldown -= dt;
    final near = _playerDistance();
    final talking = game.dialog.value != null;
    if (talking || near < (_attending ? kNpcForgetRadius : kNpcNoticeRadius)) {
      if (!_attending) _attend(greet: !talking);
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

  double _playerDistance() {
    final p = game.player.position;
    return Vector2(p.x + kPlayerW / 2, p.y + kPlayerH).distanceTo(position);
  }

  void _attend({required bool greet}) {
    _attending = true;
    _target = null;
    if (greet && _waveAnim != null && _waveCooldown <= 0) {
      _waveCooldown = kNpcWaveCooldown;
      _pose(_waveAnim!, 1.6, front: true);
    } else {
      _front();
    }
  }

  void _rest() {
    _target = null;
    _restTimer = _between(3, 8);
    if (_poseAnims.isNotEmpty && _rng.nextDouble() < 0.3) {
      final pose = _poseAnims[_rng.nextInt(_poseAnims.length)];
      _pose(pose, _restTimer * _between(0.5, 0.9), front: true);
    } else if (_standAnim != null) {
      _pose(_standAnim!, _between(0.6, 2), front: false);
    } else {
      _front();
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
    _setAnimation(_walkAnim!);
    _faceTowards(target.x - position.x);
  }

  void _tickWalk(double dt) {
    final target = _target!;
    final delta = target - position;
    final dist = delta.length;
    final step = kNpcWalkSpeed * dt;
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
    if (game.npcs.any((n) => n != this && n.isMounted && n.footRect.overlaps(feet))) return false;
    final player = game.player.footRectAt(game.player.position);
    return !feet.inflate(kNpcTouchMargin + 2).overlaps(player);
  }

  void _pose(SpriteAnimation anim, double duration, {required bool front}) {
    if (front) scale.x = 1;
    _setAnimation(anim);
    _poseTimer = duration;
  }

  void _tickPose(double dt) {
    if (_poseTimer <= 0) return;
    _poseTimer -= dt;
    if (_poseTimer <= 0) _front();
  }

  void _front() {
    _poseTimer = 0;
    scale.x = 1;
    _setAnimation(_idleAnim);
  }

  void _faceTowards(double dx) {
    if (dx == 0) return;
    scale.x = (dx < 0) == _def.walkFacesLeft ? 1 : -1;
  }

  void _setAnimation(SpriteAnimation anim) {
    if (animation != anim) animation = anim;
  }

  double _between(double a, double b) => a + _rng.nextDouble() * (b - a);
}
