// O boss da fase da Árvore Binária: animação parada, soco e tremor.

import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../../../shared/fx/game_curves.dart';
import '../binary_tree_assets.dart';
import 'root_strike_config.dart';

const String bossSpriteAssetPath = '${binaryTreeAssetRoot}boss/sprite.png';
const double bossFrameWidth = 2097 / 4;
const double bossFrameHeight = 750;

const int bossIdleFrameCount = 4;
const double bossIdleStepTime = 0.15;

const double bossDisplayScale = 0.26;

const double bossBasePadNative = 130;

const double bossHeadTopNative = 128;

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

  final math.Random _random = math.Random();

  bool _punching = false;
  void Function()? _onRelease;
  void Function()? _onFinished;

  double _slamSquash = 0;

  bool get isPunching => _punching;

  double get baseY => position.y - bossBasePadNative * bossDisplayScale;

  double get headY =>
      position.y - size.y + bossHeadTopNative * bossDisplayScale;

  Vector2 get _footLocal => Vector2(size.x / 2, size.y);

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
  }

  void playPunch({
    required void Function() onRelease,
    void Function()? onFinished,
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
  }

  void cancelPunch() {
    if (_punching) {
      _onRelease = null;
      _onFinished = null;
      _endPunch();
    }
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

    _slamSquash = math.max(0, _slamSquash - dt / 0.22);

    final holding =
        _punching &&
        _visual.animationTicker?.currentIndex == bossPunchHoldFrame;
    final tremble = holding ? bossHoldTremble : 0.0;
    _visual.position = _footLocal +
        Vector2(
          (_random.nextDouble() * 2 - 1) * tremble,
          (_random.nextDouble() * 2 - 1) * tremble * 0.5,
        );

    final squash = 0.09 * (1 - GameCurves.softOutAt(1 - _slamSquash));
    _visual.scale = Vector2(1 + squash, 1 - squash);
  }
}
