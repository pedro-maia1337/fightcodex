import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:flame/text.dart';

import '../../../shared/player/player.dart';
import '../logica_assets.dart';
import '../logica_fx_config.dart';
import 'flat_ground.dart';
import 'temple_platform.dart';

/// Um banco de pontes: a rota alta (suspensa) e a baixa, as duas firmes.
class BridgeBank {
  BridgeBank(this.platforms);

  final List<TemplePlatform> platforms;
}

/// O cristal laranja num pedestal, no refúgio 2: é a condição do
/// `while (cristal_laranja)` (golpeado, apaga e o laço acaba). A arte tem 4
/// quadros: apagado, aceso, golpeado e aceso calmo (o aceso alterna os
/// dois). A folha ciano fica para um cristal de outra cor.
class BridgeCrystal extends PositionComponent {
  BridgeCrystal({
    required this.index,
    required this.player,
    required super.position,
    required this.active,
  }) : super(
         anchor: Anchor.bottomCenter,
         size: index < 2
             ? Vector2(crystalCyanWidth, crystalCyanHeight) * crystalScale
             : Vector2(crystalOrangeWidth, crystalOrangeHeight) * crystalScale,
         priority: logicPriorityGroundFx,
       );

  static const double crystalScale = 1.1;
  static const double struckDuration = 0.35;

  final int index;
  final Player player;
  final bool Function() active;
  bool get orange => index >= 2;

  /// Mostra a dica quando o jogador chega perto.
  bool hint = true;
  String hintText = 'CONDICAO DO WHILE';

  double cooldown = 0;
  double _struck = 0;
  double _clock = 0;
  late final List<Sprite> _frames;

  final TextPaint _hint = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 8,
      color: logicCyanHot,
      shadows: [
        Shadow(color: Color(0xFF1B0F2E), offset: Offset(1, 1), blurRadius: 2),
      ],
    ),
  );
  final Paint _paint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  @override
  Future<void> onLoad() async {
    final image = await Flame.images.load(
      orange ? crystalOrangeAssetPath : crystalCyanAssetPath,
    );
    final sheet = SpriteSheet(
      image: image,
      srcSize: orange
          ? Vector2(crystalOrangeWidth, crystalOrangeHeight)
          : Vector2(crystalCyanWidth, crystalCyanHeight),
    );
    _frames = [for (var i = 0; i < 4; i++) sheet.getSprite(0, i)];
    await add(
      RectangleHitbox(
        position: Vector2(size.x / 2 - 22, 0),
        size: Vector2(44, size.y),
        isSolid: true,
        collisionType: CollisionType.passive,
      ),
    );
  }

  /// Golpeado: toca o quadro do estilhaço.
  void strike() => _struck = struckDuration;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    cooldown = math.max(0, cooldown - dt);
    _struck = math.max(0, _struck - dt);
  }

  int get frame {
    if (_struck > 0) return 2;
    if (!active()) return 0;
    return (_clock / 0.45).floor().isEven ? 1 : 3;
  }

  @override
  void render(Canvas canvas) {
    _frames[frame].render(canvas, size: size, overridePaint: _paint);
    if (hint &&
        !player.controlsLocked &&
        !player.isDefeated &&
        (player.position.x - position.x).abs() < 120 &&
        (player.position.y - position.y).abs() < 110) {
      _hint.render(
        canvas,
        hintText,
        Vector2(size.x / 2, -14),
        anchor: Anchor.center,
      );
    }
  }
}

/// Uma das cinco pontes da luta (0..4, da esquerda para a direita): onde
/// ela fica e o que explode quando o `for` chega nela.
class FightBridge {
  const FightBridge(
    this.index,
    this.left,
    this.right,
    this.surfaces, {
    this.anchorX,
  });

  final int index;
  final double left;
  final double right;

  /// O que se pisa nela (as duas rotas de um banco, um refúgio, o chão).
  final List<PositionComponent> surfaces;

  double get centerX => (left + right) / 2;

  /// Onde ficam a placa e o orbe (nas pontas, sobre o refúgio, não no
  /// meio da ponte alargada pelas plataformas laterais).
  final double? anchorX;

  /// O piso mais alto da ponte (rota alta ou plataforma lateral).
  double get topSurface =>
      surfaces.map((s) => s.position.y).reduce(math.min);

  /// A área da explosão: a largura da ponte, do alto do piso mais alto até
  /// abaixo da rota baixa (as plataformas laterais não são esconderijo).
  Rect get blastArea =>
      Rect.fromLTRB(left - 6, math.min(470, topSurface - 85), right + 6, 770);

  /// O piso mais alto que passa por [x].
  double _topAt(double x) {
    double? top;
    for (final s in surfaces) {
      final (l, r) = s is FlatGround
          ? (s.position.x - s.groundWidth / 2, s.position.x + s.groundWidth / 2)
          : (s.position.x, s.position.x + s.size.x);
      if (x >= l && x <= r && (top == null || s.position.y < top)) {
        top = s.position.y;
      }
    }
    return top ?? topSurface;
  }

  /// Onde o orbe do `for` paira: acima do piso mais alto embaixo dele (no
  /// chão central, deslocado para não cobrir a Sentinela).
  Vector2 get orbPosition {
    final x = anchorX ?? (index == 2 ? centerX - 130 : centerX);
    return Vector2(x, math.min(480, _topAt(x) - 110));
  }

  /// Onde a placa com o número fica pendurada (acima do orbe).
  Vector2 get numberPosition {
    final x = anchorX ?? centerX;
    return Vector2(x, math.min(395, math.min(480, _topAt(x) - 110) - 80));
  }
}

/// A placa com o número da ponte (Ato II em diante), pendurada acima dela.
class BridgeNumber extends PositionComponent {
  BridgeNumber({required this.index, required super.position, required this.sprite})
    : super(
        anchor: Anchor.center,
        size: Vector2(bridgeNumberWidth, bridgeNumberHeight) * 0.9,
        priority: logicPriorityNumbers,
      );

  final int index;
  final Sprite sprite;

  /// 0..1: aparece no Ato II.
  double visibility = 0;
  bool shown = false;

  /// Acende quando o `i` do laço chega nesta ponte.
  double highlight = 0;

  /// A ponte é segura neste laço (fica verde por um instante no fim).
  final Paint _paint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  final Paint _line = Paint()
    ..color = const Color(0xFF665044)
    ..strokeWidth = 2;

  @override
  void update(double dt) {
    super.update(dt);
    final target = shown ? 1.0 : 0.0;
    visibility += (target - visibility) * (1 - math.exp(-5 * dt));
    highlight = math.max(0, highlight - dt * 1.6);
  }

  @override
  void render(Canvas canvas) {
    if (visibility < 0.02) return;
    _line.color = const Color(0xFF665044).withValues(alpha: visibility);
    canvas.drawLine(Offset(size.x / 2, -400), Offset(size.x / 2, 4), _line);
    _paint
      ..color = Color.fromRGBO(255, 255, 255, visibility)
      ..colorFilter = highlight > 0
          ? ColorFilter.mode(
              logicAmberHot.withValues(alpha: 0.6 * highlight),
              BlendMode.srcATop,
            )
          : null;
    sprite.render(canvas, size: size, overridePaint: _paint);
  }
}

class LogicBridgeArena extends Component {
  LogicBridgeArena({required this.player, required this.onActivated});

  static const width = 2400.0;
  static const centerX = width / 2;
  static const centerWidth = 400.0;

  /// A luta vai das plataformas laterais esquerdas às direitas (os
  /// refúgios 1 e 2 ficam logo para dentro delas).
  /// Alturas das duas rotas dos bancos de ponte.
  static const bankUpperTop = 525.0;
  static const bankLowerTop = 745.0;

  static const fightLeft = 300.0;
  static const fightRight = 2100.0;

  /// Os refúgios das bordas da arena: 1 (esquerdo, onde o jogador começa)
  /// e 2 (direito, o do cristal laranja).
  static Vector2 spawnFor(int refuge) =>
      Vector2(refuge == 2 ? 1670 : 730, logicFloorTop);

  final Player player;
  final void Function(BridgeCrystal) onActivated;

  /// A condição do `while` (no refúgio 2).
  late final BridgeCrystal orangeCrystal;

  late final FlatGround ground;
  final List<TemplePlatform> refuges = [];
  final List<BridgeBank> banks = [];

  /// Plataformas laterais (fora dos refúgios): um degrau de pedra e uma
  /// ponte suspensa mais alta de cada lado, ocupando as pontas da arena.
  final List<TemplePlatform> leftSide = [];
  final List<TemplePlatform> rightSide = [];
  List<TemplePlatform> get sidePlatforms => [...leftSide, ...rightSide];

  /// Todas as plataformas (sem o chão central).
  List<TemplePlatform> get platforms => [
    ...refuges,
    for (final bank in banks) ...bank.platforms,
    ...sidePlatforms,
  ];
  final List<FightBridge> bridges = [];
  final List<BridgeNumber> numbers = [];

  bool orangeActive = true;

  @override
  Future<void> onLoad() async {
    ground = FlatGround(
      groundWidth: centerWidth,
      top: logicFloorTop,
      texture: logicaGroundAssetPath,
      textureTileWidth: 1086,
    )..position.x = centerX;
    // Só a arena: os refúgios e bancos das pontas (da antiga travessia)
    // saíram — eles atravessavam as paredes da arena e pareciam um caminho.
    refuges.addAll([
      TemplePlatform(x: 640, top: 660, width: 180),
      TemplePlatform(x: 1580, top: 660, width: 180),
    ]);
    banks.addAll([
      // Rota alta e baixa bem separadas (220 px): dá para passar por
      // baixo da alta sem bater a cabeça, e a alta segue a um pulo do chão.
      BridgeBank([
        TemplePlatform(x: 860, top: bankUpperTop, width: 140, route: TempleRoute.upper, suspended: true),
        TemplePlatform(x: 850, top: bankLowerTop, width: 150, route: TempleRoute.lower),
      ]),
      BridgeBank([
        TemplePlatform(x: 1400, top: bankUpperTop, width: 140, route: TempleRoute.upper, suspended: true),
        TemplePlatform(x: 1400, top: bankLowerTop, width: 150, route: TempleRoute.lower),
      ]),
    ]);
    // Lado a lado, em escada: um degrau de pedra junto ao refúgio e, mais
    // para a ponta, a ponte suspensa (nenhuma fica em cima de outra).
    leftSide.addAll([
      TemplePlatform(x: 320, top: 520, width: 150, route: TempleRoute.upper, suspended: true),
      TemplePlatform(x: 490, top: 610, width: 130),
    ]);
    rightSide.addAll([
      TemplePlatform(x: 1930, top: 520, width: 150, route: TempleRoute.upper, suspended: true),
      TemplePlatform(x: 1780, top: 610, width: 130),
    ]);
    await add(ground);
    await addAll(platforms);
    orangeCrystal = BridgeCrystal(
      index: 2,
      player: player,
      position: Vector2(refuges[1].position.x + 80, logicFloorTop),
      active: () => orangeActive,
    );
    await add(orangeCrystal);
    bridges.addAll([
      // As pontes das pontas levam junto as plataformas laterais.
      FightBridge(0, fightLeft, 820, [...leftSide, refuges[0]], anchorX: 730),
      FightBridge(1, 850, 1000, banks[0].platforms),
      FightBridge(2, 1000, 1400, [ground]),
      FightBridge(3, 1400, 1550, banks[1].platforms),
      FightBridge(4, 1580, fightRight, [...rightSide, refuges[1]], anchorX: 1670),
    ]);
    final numberImage = await Flame.images.load(bridgeNumbersAssetPath);
    final numberSheet = SpriteSheet(
      image: numberImage,
      srcSize: Vector2(bridgeNumberWidth, bridgeNumberHeight),
    );
    for (final bridge in bridges) {
      final number = BridgeNumber(
        index: bridge.index,
        position: bridge.numberPosition,
        sprite: numberSheet.getSprite(0, bridge.index),
      );
      numbers.add(number);
      await add(number);
    }
  }

  /// Refúgio onde renascer (1 = esquerdo, 2 = direito; o chão central
  /// conta como o 1).
  int? refugeOf(Object? platform) {
    if (identical(platform, ground)) return 1;
    final i = refuges.indexWhere((r) => identical(r, platform));
    if (i >= 0) return i + 1;
    // As plataformas laterais contam como o refúgio vizinho.
    if (leftSide.any((p) => identical(p, platform))) return 1;
    if (rightSide.any((p) => identical(p, platform))) return 2;
    return null;
  }

  /// Ponto firme logo acima de onde renascer.
  Vector2 standPoint(int refuge) => spawnFor(refuge);

  /// A ponte (0..4) que contém [x], ou null fora da arena.
  int? bridgeAt(double x) {
    for (final bridge in bridges) {
      if (x >= bridge.left - 15 && x <= bridge.right + 15) return bridge.index;
    }
    return null;
  }

  /// Marca as superfícies das pontes [indices] como prestes a explodir.
  void warnBridges(Iterable<int> indices, bool value) {
    for (final i in indices) {
      for (final surface in bridges[i].surfaces) {
        _warn(surface, value);
      }
    }
  }

  /// Marca tudo o que fica de um lado da Sentinela.
  void warnSide({required bool left, required bool value}) {
    for (final bridge in bridges) {
      for (final surface in bridge.surfaces) {
        if (surface is FlatGround) continue;
        final cx = surface.position.x + surface.size.x / 2;
        if ((cx < centerX) == left) _warn(surface, value);
      }
    }
  }

  void clearWarnings() {
    for (final bridge in bridges) {
      for (final surface in bridge.surfaces) {
        _warn(surface, false);
      }
    }
  }

  void _warn(PositionComponent surface, bool value) {
    if (surface is TemplePlatform) surface.combatWarning = value;
    if (surface is FlatGround) surface.combatWarning = value;
  }

  /// Mostra ou esconde as placas 0..4.
  set numbered(bool value) {
    for (final number in numbers) {
      number.shown = value;
    }
  }

  /// Golpe no cristal laranja: troca a condição do `while`.
  bool activate(BridgeCrystal crystal) {
    if (player.controlsLocked ||
        player.isDefeated ||
        crystal.cooldown > 0 ||
        crystal != orangeCrystal) {
      return false;
    }
    orangeActive = !orangeActive;
    crystal
      ..cooldown = 0.9
      ..strike();
    onActivated(crystal);
    return true;
  }

  /// Fim da luta: some com os avisos e as placas.
  void stabilize() {
    clearWarnings();
    numbered = false;
  }

  /// O chão "de baixo" em [x]: o caminho principal (refúgios, chão
  /// central e a rota baixa dos bancos), por onde a onda do martelo corre.
  double mainFloorAt(double x) {
    final floors = floorsAt(x);
    return floors.isEmpty ? logicFloorTop : floors.reduce(math.max);
  }

  /// Todos os níveis firmes em [x] (as duas rotas de um banco).
  List<double> floorsAt(double x) => [
    if ((x - centerX).abs() <= centerWidth / 2) logicFloorTop,
    for (final platform in platforms)
      if (platform.isSolid &&
          x >= platform.position.x &&
          x <= platform.position.x + platform.size.x)
        platform.position.y,
  ];

  /// O chão sob [x] (o mais alto entre as superfícies firmes).
  double? surfaceYAt(double x) {
    // O chão central entra como mais um piso: os mirantes acima dele ganham.
    double? top = (x >= centerX - centerWidth / 2 && x <= centerX + centerWidth / 2)
        ? logicFloorTop
        : null;
    for (final platform in platforms) {
      if (platform.isSolid &&
          x >= platform.position.x &&
          x <= platform.position.x + platform.size.x) {
        if (top == null || platform.platformTopY < top) {
          top = platform.platformTopY;
        }
      }
    }
    return top;
  }

}
