// O Cartógrafo Perdido: figura encapuzada com um mapa. Flutua (idle), lança
// tinta (ataque), conjura com o mapa, corta com um compasso gigante, some e
// reaparece na tinta (teleporte), mergulha, fica tonto e cai derrotado.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../grafos_assets.dart';
import '../grafos_fx_config.dart';

enum CartographerPose {
  hidden,
  hovering,
  blinking,
  exposed,
  defeated,

  /// No mergulho (de ilha em ilha): o frame vem de
  /// [CartographerBoss.diveFrame].
  diving,
}

/// `boss/idle.png` e `boss/ataque.png`: uma linha de 4 frames de 81×92 cada
/// (virados para a direita). As duas folhas usam o mesmo quadro, com os
/// olhos no centro horizontal, então trocar de animação não desloca o
/// boss. O corpo ocupa as colunas 20..61 e as linhas 2..88 de cada frame.
const int cartographerIdleFrames = 4;
const int cartographerAttackFrames = 4;
const double cartographerFrameWidth = 81;
const double cartographerFrameHeight = 92;
const double cartographerBodyLeftNative = 20;
const double cartographerBodyRightNative = 61;
const double cartographerBodyTopNative = 2;
const double cartographerBodyBottomNative = 88;

/// Ataque: duração de cada frame, o frame em que a tinta sai e a ponta da
/// mão nesse frame (px nativos, virado para a direita).
const double cartographerAttackStep = 0.12;
const int cartographerAttackReleaseFrame = 3;
const double cartographerHandXNative = 67;
const double cartographerHandYNative = 38;

/// Tempo do início do ataque até a tinta sair.
const double cartographerAttackReleaseDelay =
    cartographerAttackReleaseFrame * cartographerAttackStep;

/// `boss/derrotado.png`: 4 frames de 113×87 (ele perde a força, cai e vira
/// uma pilha de capa). Quadro próprio, mais largo que o do idle: o cinto
/// fica no centro horizontal e a base de todos os frames é a linha de
/// baixo, então ele é desenhado com o pé do quadro no chão da ilha.
const int cartographerDefeatFrames = 4;
const double cartographerDefeatWidth = 113;
const double cartographerDefeatHeight = 87;
const double cartographerDefeatStep = 0.22;

/// Linha (px nativos) do frame da derrota que encosta no chão da ilha: a
/// borda de baixo da capa na pilha. Bolsa, cinto e pingente ficam abaixo
/// dela e caem sobre a frente da pedra.
const double cartographerDefeatGroundRow = 81;

/// `boss/mergulho.png`: 4 frames de 268×102, virados para a direita, olhos
/// no centro horizontal (como no idle). A linha [cartographerDiveFeetRow]
/// é a dos pés nos frames de agachar e pousar: ela fica no chão.
/// 0 agachado, 1 saltando, 2 investida esticada, 3 pouso com respingo.
const int cartographerDiveFrames = 4;
const double cartographerDiveWidth = 268;
const double cartographerDiveHeight = 102;
const double cartographerDiveFeetRow = 94;
const int cartographerDiveCrouch = 0;
const int cartographerDiveLeap = 1;
const int cartographerDiveStretch = 2;
const int cartographerDiveLand = 3;

/// Uma folha de 4 frames virados para a direita, com os olhos no centro
/// horizontal de cada frame. [baseRow] é a linha do frame que fica na
/// altura da base do idle ([cartographerBodyBottomNative]): a borda de
/// baixo do manto ou, no golpe, os pés. Assim trocar de animação não
/// desloca o boss.
class CartographerSheet {
  const CartographerSheet({
    required this.width,
    required this.height,
    required this.baseRow,
  });

  final double width;
  final double height;
  final double baseRow;
}

const CartographerSheet cartographerIdleSheet = CartographerSheet(
  width: cartographerFrameWidth,
  height: cartographerFrameHeight,
  baseRow: cartographerBodyBottomNative,
);

/// `boss/teleporte.png`: o manto vira tinta, um redemoinho e uma poça.
/// Some tocando para a frente; reaparece tocando ao contrário.
const CartographerSheet cartographerWarpSheet = CartographerSheet(
  width: 107,
  height: 91,
  baseRow: 86,
);
const double cartographerWarpStep = 0.07;

/// Tempo para sumir (ou reaparecer) na tinta.
const double cartographerWarpDuration = 4 * cartographerWarpStep;

/// `boss/conjurar.png`: abre o mapa, ergue, o mapa brilha e ele o empurra
/// para a frente. O feitiço sai no 4º frame, da ponta do mapa
/// ([cartographerCastHandXNative]/[cartographerCastHandYNative], em px do
/// quadro do idle).
const CartographerSheet cartographerCastSheet = CartographerSheet(
  width: 180,
  height: 135,
  baseRow: 133,
);
const List<double> cartographerCastSteps = [0.16, 0.16, 0.18, 0.22];
const int cartographerCastReleaseFrame = 3;
const double cartographerCastHandXNative = 76;
const double cartographerCastHandYNative = 34;

/// Tempo do começo do feitiço até ele sair.
const double cartographerCastReleaseDelay = 0.5;

/// `boss/golpe.png`: saca o compasso (o 1º frame segura mais, é o aviso),
/// avança, corta num arco e recolhe. O corte machuca no 3º frame.
const CartographerSheet cartographerSlashSheet = CartographerSheet(
  width: 200,
  height: 100,
  baseRow: 98,
);
const List<double> cartographerSlashSteps = [0.34, 0.08, 0.16, 0.26];
const int cartographerSlashHitFrame = 2;

/// `boss/atordoado.png`: tonto (olhos fechados, abrindo), em loop. A
/// bússola do cinto caiu e gira abaixo dele.
const CartographerSheet cartographerDazedSheet = CartographerSheet(
  width: 114,
  height: 93,
  baseRow: 86,
);
const double cartographerDazedStep = 0.22;

/// `boss/tracado.png`: segura o mapa, ergue, o mapa arde e despeja o rio
/// de tinta. O rio sai no 4º frame, que fica parado enquanto o rio corre.
const CartographerSheet cartographerTraceSheet = CartographerSheet(
  width: 92,
  height: 88,
  baseRow: 83,
);
const List<double> cartographerTraceSteps = [0.16, 0.16, 0.18, 0.3];

/// `boss/furia.png`: amassa o mapa, joga a cabeça para trás, abre os braços
/// e aponta para o player (abertura de cada ato).
const CartographerSheet cartographerFurySheet = CartographerSheet(
  width: 92,
  height: 82,
  baseRow: 82,
);
const List<double> cartographerFurySteps = [0.3, 0.35, 0.45, 0.9];

/// `boss/dano.png`: recua com o golpe e se recompõe, irritado.
const CartographerSheet cartographerHurtSheet = CartographerSheet(
  width: 104,
  height: 80,
  baseRow: 80,
);
const List<double> cartographerHurtSteps = [0.06, 0.1, 0.12, 0.16];

/// O que ele está fazendo por cima da pose (cada um com a sua folha).
enum CartographerAction {
  none,
  throwInk,
  cast,
  slash,
  warpIn,
  warpOut,
  trace,
  fury,
  hurt,
}

/// Um pixel da arte vira 1,15 px de mundo: ~105 px de altura, quase 2× o
/// player (55 px). A arte é pixel art desenhada com filtro "nearest", então
/// ampliar não borra.
const double cartographerDisplayScale = 1.15;

/// Duração de cada frame do idle.
const double cartographerIdleStep = 0.3;

/// As poses e ações vêm das spritesheets; flutuar, balançar tonto e piscar
/// ao levar dano são feitos aqui, por transformação do frame.
class CartographerBoss extends PositionComponent {
  CartographerBoss({required Vector2 position})
    : super(
        position: position,
        size: Vector2(
          cartographerFrameWidth * cartographerDisplayScale,
          cartographerFrameHeight * cartographerDisplayScale,
        ),
        anchor: Anchor.bottomCenter,
        priority: grafosPriorityBoss,
      );

  CartographerPose pose = CartographerPose.hidden;

  /// Escudo da bússola: some quando ele está exposto.
  bool get shielded => pose == CartographerPose.hovering;

  bool get canBeHit => pose == CartographerPose.exposed;

  /// Rota perfeita: o próximo golpe é crítico (brilho dourado).
  bool critical = false;

  /// Frame do mergulho mostrado com a pose [CartographerPose.diving].
  int diveFrame = cartographerDiveCrouch;

  /// Mergulhando de ilha em ilha (a espada o apara no pouso).
  bool get diving => pose == CartographerPose.diving;

  /// "Forma gigante" do Traçado: quanto ele cresce a mais (0 = normal), com
  /// uma aura da cor de [auraColor]. Ele chega lá aos poucos.
  double grandeur = 0;
  Color auraColor = grafosInkGlow;
  double _grandeur = 0;

  double _clock = 0;
  double _hitFlash = 0;
  double _deflectFlash = 0;
  double _opacity = 0;
  double _targetOpacity = 0;
  double _facing = 1;

  /// Onde ele quer estar; [position] persegue esse ponto.
  final Vector2 anchorPoint = Vector2.zero();

  /// Quão rápido [position] alcança [anchorPoint].
  double followRate = 6;

  late final SpriteAnimationTicker _idle;
  late final SpriteAnimationTicker _attack;
  late final SpriteAnimationTicker _defeat;
  late final SpriteAnimationTicker _dazed;
  late final SpriteAnimationTicker _cast;
  late final SpriteAnimationTicker _slash;
  late final SpriteAnimationTicker _warpOut;
  late final SpriteAnimationTicker _warpIn;
  late final SpriteAnimationTicker _trace;
  late final SpriteAnimationTicker _fury;
  late final SpriteAnimationTicker _hurt;
  late final SpriteSheet _dive;
  final Vector2 _diveSize = Vector2(
    cartographerDiveWidth * cartographerDisplayScale,
    cartographerDiveHeight * cartographerDisplayScale,
  );
  final Vector2 _defeatSize = Vector2(
    cartographerDefeatWidth * cartographerDisplayScale,
    cartographerDefeatHeight * cartographerDisplayScale,
  );

  /// A animação de derrota já chegou à pilha no chão.
  bool get collapsed => pose == CartographerPose.defeated && _defeat.done();

  /// Ação em andamento, o frame em que ela "solta" (a tinta, o feitiço, o
  /// corte) e o que fazer nesse frame.
  CartographerAction _action = CartographerAction.none;
  CartographerAction get action => _action;
  SpriteAnimationTicker? _actionTicker;
  int _releaseFrame = 0;

  /// A ação fica parada no último frame até alguém pará-la (o Traçado).
  bool _hold = false;
  void Function()? _onRelease;

  /// Lançando tinta (a animação de ataque).
  bool get isAttacking => _action == CartographerAction.throwInk;

  /// Qualquer ação em andamento (tinta, feitiço, corte, teleporte).
  bool get isActing => _action != CartographerAction.none;

  /// No frame do corte com o compasso: é quando ele machuca.
  bool get slashActive =>
      _action == CartographerAction.slash &&
      _slash.currentIndex == cartographerSlashHitFrame;

  /// Sumindo ou reaparecendo na tinta.
  bool get isWarping =>
      _action == CartographerAction.warpIn ||
      _action == CartographerAction.warpOut;
  final Paint _spritePaint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  final Paint _layerPaint = Paint();
  final Paint _flashPaint = Paint()
    ..color = const Color(0xD9FFFFFF)
    ..blendMode = BlendMode.srcATop;
  final Paint _shieldPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _fxPaint = Paint();
  final Paint _glowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

  Vector2 get bodyCenter => position - Vector2(0, size.y / 2);

  @override
  Future<void> onLoad() async {
    anchorPoint.setFrom(position);
    final frame = Vector2(cartographerFrameWidth, cartographerFrameHeight);
    _idle =
        SpriteSheet(
              image: await Flame.images.load(grafosBossIdleAssetPath),
              srcSize: frame,
            )
            .createAnimation(
              row: 0,
              stepTime: cartographerIdleStep,
              to: cartographerIdleFrames,
            )
            .createTicker();
    _attack =
        SpriteSheet(
              image: await Flame.images.load(grafosBossAttackAssetPath),
              srcSize: frame,
            )
            .createAnimation(
              row: 0,
              stepTime: cartographerAttackStep,
              to: cartographerAttackFrames,
              loop: false,
            )
            .createTicker();
    _defeat =
        SpriteSheet(
              image: await Flame.images.load(grafosBossDefeatAssetPath),
              srcSize: Vector2(
                cartographerDefeatWidth,
                cartographerDefeatHeight,
              ),
            )
            .createAnimation(
              row: 0,
              stepTime: cartographerDefeatStep,
              to: cartographerDefeatFrames,
              loop: false,
            )
            .createTicker();
    _dive = SpriteSheet(
      image: await Flame.images.load(grafosBossDiveAssetPath),
      srcSize: Vector2(cartographerDiveWidth, cartographerDiveHeight),
    );
    Future<List<Sprite>> frames(String path, CartographerSheet sheet) async {
      final image = await Flame.images.load(path);
      return [
        for (var i = 0; i < 4; i++)
          Sprite(
            image,
            srcPosition: Vector2(i * sheet.width, 0),
            srcSize: Vector2(sheet.width, sheet.height),
          ),
      ];
    }

    _dazed = SpriteAnimation.spriteList(
      await frames(grafosBossDazedAssetPath, cartographerDazedSheet),
      stepTime: cartographerDazedStep,
    ).createTicker();
    _cast = SpriteAnimation.variableSpriteList(
      await frames(grafosBossCastAssetPath, cartographerCastSheet),
      stepTimes: cartographerCastSteps,
      loop: false,
    ).createTicker();
    _slash = SpriteAnimation.variableSpriteList(
      await frames(grafosBossSlashAssetPath, cartographerSlashSheet),
      stepTimes: cartographerSlashSteps,
      loop: false,
    ).createTicker();
    final warp = await frames(grafosBossWarpAssetPath, cartographerWarpSheet);
    _warpOut = SpriteAnimation.spriteList(
      warp,
      stepTime: cartographerWarpStep,
      loop: false,
    ).createTicker();
    _warpIn = SpriteAnimation.spriteList(
      warp.reversed.toList(),
      stepTime: cartographerWarpStep,
      loop: false,
    ).createTicker();
    _trace = SpriteAnimation.variableSpriteList(
      await frames(grafosBossTraceAssetPath, cartographerTraceSheet),
      stepTimes: cartographerTraceSteps,
      loop: false,
    ).createTicker();
    _fury = SpriteAnimation.variableSpriteList(
      await frames(grafosBossFuryAssetPath, cartographerFurySheet),
      stepTimes: cartographerFurySteps,
      loop: false,
    ).createTicker();
    _hurt = SpriteAnimation.variableSpriteList(
      await frames(grafosBossHurtAssetPath, cartographerHurtSheet),
      stepTimes: cartographerHurtSteps,
      loop: false,
    ).createTicker();
    const s = cartographerDisplayScale;
    await add(
      RectangleHitbox(
        position: Vector2(
          cartographerBodyLeftNative * s,
          cartographerBodyTopNative * s,
        ),
        size: Vector2(
          (cartographerBodyRightNative - cartographerBodyLeftNative) * s,
          (cartographerBodyBottomNative - cartographerBodyTopNative) * s,
        ),
        collisionType: CollisionType.passive,
      ),
    );
  }

  /// Reaparece em [at] sem deslizar até lá (some e volta com fade).
  void teleportTo(Vector2 at) {
    anchorPoint.setFrom(at);
    position.setFrom(at);
    _opacity = 0;
  }

  /// Reaparece em [at] saindo da tinta (o teleporte ao contrário), já
  /// visível e com a pose [next].
  void warpTo(Vector2 at, {CartographerPose next = CartographerPose.hovering}) {
    anchorPoint.setFrom(at);
    position.setFrom(at);
    pose = next;
    _opacity = 1;
    _targetOpacity = 1;
    _start(CartographerAction.warpIn, _warpIn);
  }

  /// Some na tinta; no fim da animação ele fica escondido.
  void warpOut() {
    if (_action == CartographerAction.warpOut) return;
    pose = CartographerPose.hidden;
    _targetOpacity = 0;
    if (_opacity < 0.3) {
      _stop();
      _opacity = 0;
      return;
    }
    _start(CartographerAction.warpOut, _warpOut);
  }

  /// Fica exatamente em [at], sem a suavização de [anchorPoint] (preso a
  /// uma ilha que se move).
  void pinTo(Vector2 at) {
    anchorPoint.setFrom(at);
    position.setFrom(at);
  }

  void show(CartographerPose next) {
    if (next == CartographerPose.defeated && pose != next) _defeat.reset();
    // Sumir: se ele está à vista, some na tinta.
    if (next == CartographerPose.blinking && _opacity > 0.3 && !isWarping) {
      warpOut();
      pose = next;
      return;
    }
    if (_action == CartographerAction.warpOut) _stop();
    pose = next;
    _targetOpacity = next == CartographerPose.hidden ? 0 : 1;
    if (next == CartographerPose.blinking) _targetOpacity = 0;
  }

  /// Vira para o lado de [x]. Derrotado, ele fica caído para o lado em que
  /// estava quando caiu.
  void faceTowards(double x) {
    if (pose == CartographerPose.defeated) return;
    if ((x - position.x).abs() > 8) _facing = x < position.x ? -1 : 1;
  }

  /// Quanto ele está visível (0 sumido, 1 inteiro): some no teleporte.
  double get visibility => _opacity.clamp(0.0, 1.0);

  /// -1 virado para a esquerda, 1 para a direita.
  double get facing => _facing;

  /// Toca o ataque (puxa o braço, gira sobre a cabeça e lança). [onRelease]
  /// roda uma vez, no frame em que a mão estica para a frente: é a hora de
  /// soltar a tinta, de [handPosition]. Um ataque novo substitui o atual.
  void attack({required void Function() onRelease}) {
    _start(
      CartographerAction.throwInk,
      _attack,
      releaseFrame: cartographerAttackReleaseFrame,
      onRelease: onRelease,
    );
  }

  /// Conjura com o mapa: [onRelease] roda quando ele empurra o mapa para a
  /// frente (o feitiço sai de [castHandPosition]).
  void cast({required void Function() onRelease}) {
    _start(
      CartographerAction.cast,
      _cast,
      releaseFrame: cartographerCastReleaseFrame,
      onRelease: onRelease,
    );
  }

  /// Corte com o compasso: [onStrike] roda no frame do corte (enquanto ele
  /// dura, [slashActive]).
  void slash({void Function()? onStrike}) {
    _start(
      CartographerAction.slash,
      _slash,
      releaseFrame: cartographerSlashHitFrame,
      onRelease: onStrike,
    );
  }

  /// O Traçado: ergue o mapa, que arde, e no 4º frame despeja o rio
  /// ([onRelease]). Fica nesse frame até [endTrace] (ou outra ação).
  void trace({required void Function() onRelease}) {
    _start(
      CartographerAction.trace,
      _trace,
      releaseFrame: cartographerCastReleaseFrame,
      onRelease: onRelease,
      hold: true,
    );
  }

  /// O rio acabou: ele larga a pose do Traçado.
  void endTrace() {
    if (_action == CartographerAction.trace) _stop();
  }

  /// Fúria na abertura do ato: amassa o mapa e aponta para o player.
  void fury() => _start(CartographerAction.fury, _fury);

  /// Recua com o golpe da espada (só se não estiver fazendo outra coisa).
  void hurt() {
    if (_action == CartographerAction.none ||
        _action == CartographerAction.hurt) {
      _start(CartographerAction.hurt, _hurt);
    }
  }

  /// Interrompe a ação sem soltar nada (fuga, derrota, vitória). O
  /// teleporte continua: é só visual.
  void cancelAttack() {
    if (isWarping) return;
    _stop();
  }

  void _start(
    CartographerAction action,
    SpriteAnimationTicker ticker, {
    int releaseFrame = 0,
    void Function()? onRelease,
    bool hold = false,
  }) {
    _action = action;
    _actionTicker = ticker..reset();
    _releaseFrame = releaseFrame;
    _onRelease = onRelease;
    _hold = hold;
  }

  void _stop() {
    _hold = false;
    _action = CartographerAction.none;
    _actionTicker = null;
    _onRelease = null;
  }

  /// Ponta da mão no frame do lançamento, em coordenadas de mundo.
  Vector2 get handPosition {
    const s = cartographerDisplayScale;
    final local = _facing > 0
        ? cartographerHandXNative * s
        : size.x - cartographerHandXNative * s;
    return Vector2(
      position.x - size.x / 2 + local,
      position.y - size.y + cartographerHandYNative * s,
    );
  }

  /// Ponta do mapa no frame em que ele conjura, em coordenadas de mundo.
  Vector2 get castHandPosition {
    const s = cartographerDisplayScale;
    final local = _facing > 0
        ? cartographerCastHandXNative * s
        : size.x - cartographerCastHandXNative * s;
    return Vector2(
      position.x - size.x / 2 + local,
      position.y - size.y + cartographerCastHandYNative * s,
    );
  }

  void flashHit() => _hitFlash = 0.12;

  void flashDeflect() => _deflectFlash = 0.25;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    final ticker = _actionTicker;
    if (ticker != null) {
      ticker.update(dt);
      if (_onRelease != null && ticker.currentIndex >= _releaseFrame) {
        final release = _onRelease!;
        _onRelease = null;
        release();
      }
      if (_actionTicker == ticker && ticker.done() && !_hold) {
        if (_action == CartographerAction.warpOut) _opacity = 0;
        _stop();
      }
    }
    // Derrotado ele cai uma vez e fica na pilha; tonto, anima em loop.
    if (pose == CartographerPose.defeated) {
      _defeat.update(dt);
    } else if (pose == CartographerPose.exposed) {
      _dazed.update(dt);
    } else {
      _idle.update(dt);
    }
    _grandeur += (grandeur - _grandeur) * (1 - math.exp(-4 * dt));
    _hitFlash = math.max(0, _hitFlash - dt);
    _deflectFlash = math.max(0, _deflectFlash - dt);
    // No teleporte a própria animação faz o sumir/aparecer.
    if (!isWarping) {
      final fadeRate = pose == CartographerPose.blinking ? 10.0 : 5.0;
      _opacity += (_targetOpacity - _opacity) * (1 - math.exp(-fadeRate * dt));
    }
    final t = 1 - math.exp(-followRate * dt);
    position.add((anchorPoint - position)..scale(t));
    _trackGhosts();
  }

  /// O frame da ação (ou da pose) e a folha dele.
  (Sprite, CartographerSheet) _frame() {
    final ticker = _actionTicker;
    if (ticker == null) {
      return pose == CartographerPose.exposed
          ? (_dazed.getSprite(), cartographerDazedSheet)
          : (_idle.getSprite(), cartographerIdleSheet);
    }
    return (
      ticker.getSprite(),
      switch (_action) {
        CartographerAction.cast => cartographerCastSheet,
        CartographerAction.slash => cartographerSlashSheet,
        CartographerAction.warpIn ||
        CartographerAction.warpOut => cartographerWarpSheet,
        CartographerAction.trace => cartographerTraceSheet,
        CartographerAction.fury => cartographerFurySheet,
        CartographerAction.hurt => cartographerHurtSheet,
        _ => cartographerIdleSheet,
      },
    );
  }

  @override
  void render(Canvas canvas) {
    final alpha = isWarping ? 1.0 : _opacity;
    if (alpha < 0.02) return;
    final grow = _grandeur;
    if (grow < 0.005) {
      _renderBody(canvas, alpha);
      return;
    }
    // Forma gigante: cresce a partir dos pés, com a aura atrás.
    _renderAura(canvas, grow, alpha);
    canvas.save();
    canvas.translate(size.x / 2, size.y);
    canvas.scale(1 + grow);
    canvas.translate(-size.x / 2, -size.y);
    _renderBody(canvas, alpha);
    canvas.restore();
  }

  /// Aura da forma gigante: um halo pulsando e raios girando atrás dele.
  void _renderAura(Canvas canvas, double grow, double alpha) {
    final k = (grow / 0.45).clamp(0.0, 1.0) * alpha;
    final center = Offset(size.x / 2, size.y * (0.45 - 0.5 * grow));
    final radius = size.y * (0.75 + grow);
    final pulse = 0.8 + 0.2 * math.sin(_clock * 5);
    _glowPaint.color = auraColor.withValues(alpha: 0.32 * k * pulse);
    canvas.drawCircle(center, radius, _glowPaint);
    _glowPaint.color = const Color(0xFFFFFFFF).withValues(alpha: 0.12 * k);
    canvas.drawCircle(center, radius * 0.55, _glowPaint);
    _shieldPaint
      ..strokeWidth = 4
      ..color = auraColor.withValues(alpha: 0.55 * k);
    const rays = 12;
    for (var i = 0; i < rays; i++) {
      final a = -_clock * 0.6 + i * 2 * math.pi / rays;
      final inner = radius * 0.7;
      final outer = radius * (1.05 + 0.12 * math.sin(_clock * 4 + i));
      canvas.drawLine(
        center + Offset(math.cos(a), math.sin(a)) * inner,
        center + Offset(math.cos(a), math.sin(a)) * outer,
        _shieldPaint,
      );
    }
  }

  void _renderBody(Canvas canvas, double alpha) {
    final exposed = pose == CartographerPose.exposed;
    final defeated = pose == CartographerPose.defeated;
    if (pose == CartographerPose.diving) {
      _renderDive(canvas);
      return;
    }

    // Cada folha tem o seu quadro; a base de todas fica na base do idle.
    // A derrota tem quadro próprio, com o pé no chão da ilha.
    final Sprite sprite;
    final Vector2 frame;
    final double top;
    if (defeated) {
      sprite = _defeat.getSprite();
      frame = _defeatSize;
      top = -cartographerDefeatGroundRow * cartographerDisplayScale;
    } else {
      final (art, sheet) = _frame();
      sprite = art;
      frame = Vector2(sheet.width, sheet.height) * cartographerDisplayScale;
      top = -(cartographerFrameHeight -
              cartographerBodyBottomNative +
              sheet.baseRow) *
          cartographerDisplayScale;
    }

    canvas.save();
    // Flutua; no corte ele está de pé e tonto ele balança.
    final grounded =
        exposed || defeated || _action == CartographerAction.slash;
    final bob = grounded ? 0.0 : math.sin(_clock * 2.4) * 4;
    canvas.translate(size.x / 2, size.y + bob);
    if (exposed) canvas.rotate(math.sin(_clock * 5) * 0.05);
    canvas.scale(_facing, 1);
    canvas.translate(-frame.x / 2, top);

    _layerPaint.color = Color.fromRGBO(255, 255, 255, alpha);
    canvas.saveLayer(
      Rect.fromLTWH(-4, -4, frame.x + 8, frame.y + 8),
      _layerPaint,
    );
    sprite.render(canvas, size: frame, overridePaint: _spritePaint);
    if (_hitFlash > 0) {
      canvas.drawRect(Rect.fromLTWH(0, 0, frame.x, frame.y), _flashPaint);
    }
    canvas.restore();
    canvas.restore();

    if (pose == CartographerPose.hovering && !isWarping) _renderShield(canvas);
    if (exposed) _renderDizzy(canvas);
  }

  /// Posições recentes no mergulho, para o rastro (mundo).
  final List<(Vector2, int)> _ghosts = [];
  final Paint _ghostPaint = Paint();

  void _trackGhosts() {
    if (pose != CartographerPose.diving ||
        diveFrame == cartographerDiveCrouch) {
      if (_ghosts.isNotEmpty) _ghosts.removeLast();
      return;
    }
    _ghosts.insert(0, (position.clone(), diveFrame));
    if (_ghosts.length > 10) _ghosts.removeLast();
  }

  /// Mergulho: o frame de [diveFrame] com os pés em [position] (o chão) e
  /// os olhos sobre o centro dele; espelha para o lado em que ele vai.
  /// No ar, cópias violetas ficam para trás (o rastro do mergulho).
  void _renderDive(Canvas canvas) {
    for (var i = 2; i < _ghosts.length; i += 3) {
      final (at, frame) = _ghosts[i];
      final offset = at - position;
      canvas.save();
      canvas.translate(size.x / 2 + offset.x, size.y + offset.y);
      canvas.scale(_facing, 1);
      canvas.translate(
        -_diveSize.x / 2,
        -cartographerDiveFeetRow * cartographerDisplayScale,
      );
      _ghostPaint.colorFilter = ColorFilter.mode(
        grafosInkGlow.withValues(alpha: 0.45 * (1 - i / 10) * _opacity),
        BlendMode.srcIn,
      );
      _dive
          .getSpriteById(frame.clamp(0, cartographerDiveFrames - 1))
          .render(canvas, size: _diveSize, overridePaint: _ghostPaint);
      canvas.restore();
    }
    canvas.save();
    canvas.translate(size.x / 2, size.y);
    canvas.scale(_facing, 1);
    canvas.translate(
      -_diveSize.x / 2,
      -cartographerDiveFeetRow * cartographerDisplayScale,
    );
    _layerPaint.color = Color.fromRGBO(255, 255, 255, _opacity);
    canvas.saveLayer(
      Rect.fromLTWH(-4, -4, _diveSize.x + 8, _diveSize.y + 8),
      _layerPaint,
    );
    _dive
        .getSpriteById(diveFrame.clamp(0, cartographerDiveFrames - 1))
        .render(canvas, size: _diveSize, overridePaint: _spritePaint);
    if (_hitFlash > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, _diveSize.x, _diveSize.y),
        _flashPaint,
      );
    }
    canvas.restore();
    canvas.restore();
  }

  /// Vira para o lado de [dx] (mergulho: para onde ele está indo).
  void faceDirection(double dx) {
    if (dx.abs() > 1) _facing = dx < 0 ? -1 : 1;
  }

  /// Anel da bússola girando em volta dele: o escudo.
  void _renderShield(Canvas canvas) {
    final center = Offset(size.x / 2, size.y / 2);
    final radius = size.y * 0.58;
    final hit = _deflectFlash > 0;
    final color = hit ? const Color(0xFFFFFFFF) : grafosEdgeBfs;
    // Brilho suave atrás do anel.
    _glowPaint.color = color.withValues(
      alpha: (hit ? 0.35 : 0.12 + 0.05 * math.sin(_clock * 3)) * _opacity,
    );
    canvas.drawCircle(center, radius + 6, _glowPaint);
    _shieldPaint
      ..strokeWidth = 2
      ..color = color.withValues(alpha: (hit ? 0.9 : 0.35) * _opacity);
    canvas.drawCircle(center, radius, _shieldPaint);
    _shieldPaint
      ..strokeWidth = 3
      ..color = color.withValues(alpha: 0.7 * _opacity);
    const ticks = 8;
    for (var i = 0; i < ticks; i++) {
      final a = _clock * 0.8 + i * 2 * math.pi / ticks;
      final from = Offset(
        center.dx + math.cos(a) * (radius - 5),
        center.dy + math.sin(a) * (radius - 5),
      );
      final to = Offset(
        center.dx + math.cos(a) * (radius + 5),
        center.dy + math.sin(a) * (radius + 5),
      );
      canvas.drawLine(from, to, _shieldPaint);
    }
  }

  /// Pontos de interrogação girando: ele se perdeu. Com golpe crítico
  /// pronto, um brilho dourado em volta dele.
  void _renderDizzy(Canvas canvas) {
    if (critical) {
      _glowPaint.color = grafosEdgePath.withValues(
        alpha: (0.25 + 0.15 * math.sin(_clock * 8)) * _opacity,
      );
      canvas.drawCircle(Offset(size.x / 2, size.y / 2), size.y * 0.55, _glowPaint);
    }
    for (var i = 0; i < 3; i++) {
      final a = _clock * 3 + i * 2 * math.pi / 3;
      const s = cartographerDisplayScale;
      final at = Offset(
        size.x / 2 + math.cos(a) * 22 * s,
        -6 * s + math.sin(a) * 6 * s,
      );
      _fxPaint.color = grafosEdgePath.withValues(alpha: _opacity);
      _drawQuestion(canvas, at, 2.5 * s);
    }
  }

  void _drawQuestion(Canvas canvas, Offset at, double px) {
    const glyph = ['.##.', '#..#', '..#.', '.#..', '....', '.#..'];
    for (var r = 0; r < glyph.length; r++) {
      for (var c = 0; c < glyph[r].length; c++) {
        if (glyph[r][c] != '#') continue;
        canvas.drawRect(
          Rect.fromLTWH(at.dx + (c - 2) * px, at.dy + (r - 3) * px, px, px),
          _fxPaint,
        );
      }
    }
  }
}
