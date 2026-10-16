// O boss da fase da Árvore Binária.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../../../shared/fx/game_curves.dart';
import '../binary_tree_assets.dart';
import '../combat/tree_combat_config.dart';
import 'root_strike_config.dart';

const String bossSpriteAssetPath = '${binaryTreeAssetRoot}boss/sprite.png';
const double bossFrameWidth = 2097 / 4;
const double bossFrameHeight = 750;

const int bossIdleFrameCount = 4;
const double bossIdleStepTime = 0.15;

const double bossDisplayScale = 0.26;

const double bossBasePadNative = 130;

const double bossHeadTopNative = 128;

const double _hitFlashDuration = 0.12;
const double _hitKickDuration = 0.22;
const double _collapseDuration = 1.8;

class BinaryTreeBoss extends PositionComponent {
  BinaryTreeBoss({required Vector2 position})
    : super(
        position: position,
        anchor: Anchor.bottomCenter,
        size: Vector2(
          bossFrameWidth * bossDisplayScale,
          bossFrameHeight * bossDisplayScale,
        ),
      );

  late final SpriteAnimation _idle;
  late final SpriteAnimation _punch;
  late final SpriteAnimationComponent _visual;
  late final RectangleHitbox bodyHitbox;

  final math.Random _random = math.Random();

  bool _punching = false;
  void Function()? _onRelease;
  void Function()? _onFinished;

  double _slamSquash = 0;

  bool exposed = false;
  double _exposedGlow = 0;
  double _clock = 0;

  double _hitFlash = 0;
  double _hitKick = 0;
  double _hitKickDir = 1;
  bool _flashWhite = true;

  bool _collapsed = false;
  double _collapse = 0;

  bool get isPunching => _punching;
  bool get isCollapsed => _collapsed;

  double get baseY => position.y - bossBasePadNative * bossDisplayScale;

  double get headY =>
      position.y - size.y + bossHeadTopNative * bossDisplayScale;

  Vector2 get corePosition =>
      position -
      Vector2(size.x / 2, size.y) +
      Vector2(treeBossCoreXNative, treeBossCoreYNative) * bossDisplayScale;

  Rect get bodyRect => Rect.fromLTWH(
    position.x - size.x / 2 + treeBossBodyLeftNative * bossDisplayScale,
    position.y - size.y + treeBossBodyTopNative * bossDisplayScale,
    treeBossBodyWidthNative * bossDisplayScale,
    treeBossBodyHeightNative * bossDisplayScale,
  );

  Vector2 get _footLocal => Vector2(size.x / 2, size.y);

  Vector2 get _coreLocal =>
      Vector2(treeBossCoreXNative, treeBossCoreYNative) * bossDisplayScale;

  @override
  Future<void> onLoad() async {
    final idleSheet = SpriteSheet(
      image: await Flame.images.load(bossSpriteAssetPath),
      srcSize: Vector2(bossFrameWidth, bossFrameHeight),
    );
    _idle = idleSheet.createAnimation(
      row: 0,
      stepTime: bossIdleStepTime,
      to: bossIdleFrameCount,
      loop: true,
    );

    final punchSheet = SpriteSheet(
      image: await Flame.images.load(bossPunchAssetPath),
      srcSize: Vector2(bossPunchCellWidth, bossPunchCellHeight),
    );
    _punch = SpriteAnimation.variableSpriteList(
      [
        for (var i = 0; i < bossPunchFrameCount; i++)
          punchSheet.getSprite(i ~/ bossPunchColumns, i % bossPunchColumns),
      ],
      stepTimes: bossPunchStepTimes,
      loop: false,
    );

    _visual = SpriteAnimationComponent(
      animation: _idle,
      anchor: Anchor.bottomCenter,
      position: _footLocal,
      size: size.clone(),
    );
    await add(_visual);

    bodyHitbox = RectangleHitbox(
      position: Vector2(treeBossBodyLeftNative, treeBossBodyTopNative) *
          bossDisplayScale,
      size: Vector2(treeBossBodyWidthNative, treeBossBodyHeightNative) *
          bossDisplayScale,
      collisionType: CollisionType.passive,
    );
    await add(bodyHitbox);

    await add(_CoreGlow(this));
  }

  int get punchFrame =>
      _punching ? _visual.animationTicker?.currentIndex ?? -1 : -1;

  void playPunch({
    required void Function() onRelease,
    void Function()? onFinished,
    int fromFrame = 0,
  }) {
    _punching = true;
    _onRelease = onRelease;
    _onFinished = onFinished;
    _visual
      ..animation = _punch
      ..size = Vector2(bossPunchCellWidth, bossPunchCellHeight) *
          (bossDisplayScale * bossPunchDensityRatio);
    final ticker = _visual.animationTicker!;
    ticker.reset();
    ticker.onFrame = _onPunchFrame;
    ticker.onComplete = _endPunch;
    if (fromFrame > 0) {
      ticker
        ..currentIndex = fromFrame
        ..clock = 0;
    }
  }

  void rushPunch(int frame) {
    final ticker = _visual.animationTicker;
    if (!_punching || ticker == null || ticker.currentIndex >= frame) {
      return;
    }
    ticker
      ..currentIndex = frame
      ..clock = 0;
  }

  void cancelPunch() {
    if (_punching) {
      _onRelease = null;
      _onFinished = null;
      _endPunch();
    }
  }

  void flashHit({required double fromX, bool heavy = false}) {
    _flashWhite = true;
    _hitFlash = heavy ? 1.0 : 0.8;
    _hitKick = heavy ? 1.0 : 0.6;
    _hitKickDir = fromX <= position.x ? 1 : -1;
  }

  void flashDeflect() {
    _flashWhite = false;
    _hitFlash = 0.45;
  }

  void collapse() {
    if (_collapsed) {
      return;
    }
    cancelPunch();
    _collapsed = true;
    _collapse = 0;
    exposed = false;
    bodyHitbox.collisionType = CollisionType.inactive;
    _visual.playing = false;
  }

  void _onPunchFrame(int index) {
    if (index == bossPunchReleaseFrame) {
      _slamSquash = 1;
      final release = _onRelease;
      _onRelease = null;
      release?.call();
    }
  }

  void _endPunch() {
    _punching = false;
    _visual
      ..animation = _idle
      ..size = size.clone();
    _visual.animationTicker?.reset();
    final finished = _onFinished;
    _onFinished = null;
    finished?.call();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;

    _slamSquash = math.max(0, _slamSquash - dt / 0.22);
    _hitFlash = math.max(0, _hitFlash - dt / _hitFlashDuration);
    _hitKick = math.max(0, _hitKick - dt / _hitKickDuration);
    final glowTarget = exposed && !_collapsed ? 1.0 : 0.0;
    _exposedGlow += (glowTarget - _exposedGlow) * (1 - math.exp(-6 * dt));

    if (_collapsed) {
      _updateCollapse(dt);
      return;
    }

    final holding =
        _punching &&
        _visual.animationTicker?.currentIndex == bossPunchHoldFrame;
    final tremble = holding
        ? bossHoldTremble
        : (exposed ? 0.7 * _exposedGlow : 0.0);
    final kick = _hitKick * _hitKick;
    _visual.position = _footLocal +
        Vector2(
          (_random.nextDouble() * 2 - 1) * tremble + _hitKickDir * 4 * kick,
          (_random.nextDouble() * 2 - 1) * tremble * 0.5,
        );

    final squash = 0.09 * (1 - GameCurves.softOutAt(1 - _slamSquash));
    final stretch = 0.05 * kick;
    _visual.scale = Vector2(1 + squash - stretch, 1 - squash + stretch);

    _applyTint();
  }

  void _updateCollapse(double dt) {
    _collapse = math.min(1, _collapse + dt / _collapseDuration);
    final k = GameCurves.softOutAt(_collapse);
    final tremble = 3 * (1 - _collapse);
    _visual
      ..position = _footLocal +
          Vector2(
            (_random.nextDouble() * 2 - 1) * tremble,
            14 * k,
          )
      ..scale = Vector2(1 + 0.04 * k, 1 - 0.08 * k);
    _visual.paint.colorFilter = ColorFilter.mode(
      const Color(0xFF140A1E).withValues(alpha: 0.6 * k),
      BlendMode.srcATop,
    );
  }

  void _applyTint() {
    if (_hitFlash > 0) {
      final color = _flashWhite
          ? const Color(0xFFFFFFFF)
          : const Color(0xFF9A8FB0);
      _visual.paint.colorFilter = ColorFilter.mode(
        color.withValues(alpha: 0.85 * _hitFlash),
        BlendMode.srcATop,
      );
    } else if (_exposedGlow > 0.01) {
      final pulse = 0.5 + 0.5 * math.sin(_clock * 7);
      _visual.paint.colorFilter = ColorFilter.mode(
        rootStrikeViolet.withValues(
          alpha: _exposedGlow * (0.10 + 0.12 * pulse),
        ),
        BlendMode.srcATop,
      );
    } else {
      _visual.paint.colorFilter = null;
    }
  }
}

class _CoreGlow extends Component {
  _CoreGlow(this.boss) : super(priority: 1);

  final BinaryTreeBoss boss;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;

  @override
  void render(Canvas canvas) {
    final k = boss._exposedGlow;
    if (k < 0.01 || boss._punching) {
      return;
    }
    final pulse = 0.5 + 0.5 * math.sin(boss._clock * 7);
    final center = boss._coreLocal.toOffset();
    final radius = 20 + 8 * pulse;
    _paint.shader = Gradient.radial(center, radius, [
      rootStrikeVioletHot.withValues(alpha: k * (0.55 + 0.3 * pulse)),
      rootStrikeViolet.withValues(alpha: k * 0.35),
      rootStrikeViolet.withValues(alpha: 0),
    ], [0, 0.4, 1]);
    canvas.drawCircle(center, radius, _paint);
  }
}
