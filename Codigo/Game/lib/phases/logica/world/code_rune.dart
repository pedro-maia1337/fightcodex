// Uma runa de código golpeável (`world/code_runes.png`): a pedra com o
// símbolo aceso, que a espada acerta. A arte não tem texto — o jogo
// escreve o que ela guarda (o operador `=` do bug do Ato I, o
// `x = x + 1` do laço infinito do Ato III).

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:flame/text.dart';

import '../logica_assets.dart';
import '../logica_fx_config.dart';

enum RuneState { idle, struck, solved }

class CodeRune extends PositionComponent {
  CodeRune({
    required super.position,
    required this.label,
    this.caption = 'GOLPEIE',
  }) : super(
         anchor: Anchor.center,
         size: Vector2(codeRuneWidth, codeRuneHeight) * runeScale,
         priority: logicPriorityRune,
       );

  static const double runeScale = 1.5;
  static const double struckDuration = 0.25;

  /// O texto na runa (`=`, `x = x + 1`).
  String label;

  /// A dica embaixo (some depois do primeiro golpe).
  String caption;

  RuneState state = RuneState.idle;
  double cooldown = 0;
  double _struck = 0;
  double _clock = 0;
  double _appear = 0;

  /// Some (encolhendo) e se remove.
  bool _leaving = false;

  late final List<Sprite> _frames;
  final Paint _paint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  final Paint _glow = Paint()..blendMode = BlendMode.plus;

  bool get isActive => !_leaving && state != RuneState.solved;

  @override
  Future<void> onLoad() async {
    final image = await Flame.images.load(codeRunesAssetPath);
    final sheet = SpriteSheet(
      image: image,
      srcSize: Vector2(codeRuneWidth, codeRuneHeight),
    );
    _frames = [for (var i = 0; i < 3; i++) sheet.getSprite(0, i)];
    await add(
      RectangleHitbox(
        size: size.clone(),
        isSolid: true,
        collisionType: CollisionType.passive,
      ),
    );
  }

  /// Golpeada (sem resolver ainda).
  void strike() {
    _struck = struckDuration;
    cooldown = 0.35;
    caption = '';
  }

  /// Resolvida: fica verde e some depois de [after] s.
  void solve({double after = 0.9}) {
    state = RuneState.solved;
    caption = '';
    add(TimerComponent(period: after, removeOnFinish: true, onTick: leave));
  }

  void leave() => _leaving = true;

  /// Vai para [target] (o laço infinito muda a runa de ponte).
  void moveTo(Vector2 target) {
    position.setFrom(target);
    _appear = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    cooldown = math.max(0, cooldown - dt);
    _struck = math.max(0, _struck - dt);
    if (_leaving) {
      _appear -= dt * 3;
      if (_appear <= 0) removeFromParent();
    } else {
      _appear = math.min(1, _appear + dt * 4);
    }
  }

  @override
  void render(Canvas canvas) {
    final k = _appear.clamp(0.0, 1.0);
    if (k <= 0) return;
    final bob = math.sin(_clock * 2.6) * 4;
    canvas
      ..save()
      ..translate(size.x / 2, size.y / 2 + bob)
      ..scale(0.6 + 0.4 * k)
      ..translate(-size.x / 2, -size.y / 2);
    final solved = state == RuneState.solved;
    final color = solved ? logicGreen : logicCyan;
    _glow.shader = Gradient.radial(
      Offset(size.x / 2, size.y / 2),
      size.x * 0.9,
      [
        color.withValues(alpha: 0.35 * k + 0.1 * math.sin(_clock * 5).abs()),
        color.withValues(alpha: 0),
      ],
    );
    canvas.drawCircle(Offset(size.x / 2, size.y / 2), size.x * 0.9, _glow);
    _paint.color = Color.fromRGBO(255, 255, 255, k);
    final frame = solved ? 2 : (_struck > 0 ? 1 : 0);
    _frames[frame].render(canvas, size: size, overridePaint: _paint);
    // O operador curto (`=`, `==`) vai em cima, grande; o comando longo
    // (`x = x + 1`) vai embaixo, para não cobrir a placa da ponte.
    final short = label.length <= 2;
    final textSize = short ? 22.0 : 12.0;
    _label(textSize, solved ? logicGreen : logicAmberHot, k).render(
      canvas,
      label,
      Vector2(size.x / 2, short ? -textSize * 0.9 : size.y + 14),
      anchor: Anchor.center,
    );
    if (caption.isNotEmpty) {
      _label(8, logicCyanHot, k).render(
        canvas,
        caption,
        Vector2(size.x / 2, size.y + (short ? 12 : 34)),
        anchor: Anchor.center,
      );
    }
    canvas.restore();
  }

  TextPaint _label(double size, Color color, double alpha) => TextPaint(
    style: TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: size,
      color: color.withValues(alpha: alpha),
      shadows: const [Shadow(color: Color(0xFF07020D), offset: Offset(2, 2))],
    ),
  );
}
