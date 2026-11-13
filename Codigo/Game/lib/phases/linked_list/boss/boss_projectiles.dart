/// Os dois projéteis que acompanham as primitivas do Vagoneiro:
///
///  * [BrasaShot] + [BrasaScorch] — a **Brasa da Locomotiva**: durante o
///    apito do InserirNo a chaminé cospe brasas em arco que pousam no teto
///    dos vagões perto da cabeça e ficam queimando um instante.
///  * [PonteiroSolto] — o **Ponteiro Solto**: o elo que o RemoverNo
///    arrebenta sai girando pelo trilho como bumerangue e volta para a mão
///    do boss. A espada rebate; rebatido, ele volta contra o boss.
///
/// Não são um terceiro ataque ([BossAttack] continua com dois nomes): quem
/// decide *quando* eles saem é o `AttackDirector`, dentro de `inserirNo` e
/// `removerNo`. Aqui só mora o voo, o desenho e o teste de contato — o dano
/// em si é um callback, para continuar passando por `takeCombatDamage` /
/// `boss.takeDamage` como todo o resto da luta.
///
/// Arte: as tiras `brasa.png`, `brasa-scorch.png` e `ponteiro-solto.png`
/// (ver `linked_list_effects.dart`). O telegraph da sombra, os rastros e os
/// halos continuam procedurais, por baixo dos sprites.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/sprite.dart';

import '../../../shared/fx/game_curves.dart';
import '../../../shared/fx/sprite_burst.dart';
import '../../../shared/player/player.dart';
import '../fx/linked_list_effects.dart';
import '../fx/texture_smoothing.dart';
import '../wagon/vagao.dart';

/// Caixa do corpo do player para o contato com projéteis: o collider real
/// do player é só a faixa dos pés (50x10), então o corpo é medido aqui a
/// partir do ponto do pé (âncora `bottomCenter`), contra os 110px
/// calibrados — um pouco menor que o desenho, para o acerto ser justo.
const double projectileBodyHalfWidth = 20;
const double projectileBodyHeight = 92;

Rect playerBodyRect(Player player) => Rect.fromLTRB(
      player.position.x - projectileBodyHalfWidth,
      player.position.y - projectileBodyHeight,
      player.position.x + projectileBodyHalfWidth,
      player.position.y,
    );

/// Um ticker próprio sobre a animação em cache do [ParticleSheets]: cada
/// projétil anda no seu ritmo, sem avançar o quadro dos outros.
Future<SpriteAnimationTicker> _loopTicker(String path, double stepTime) async {
  final animation = await ParticleSheets.animation(
    path,
    stepTime: stepTime,
    loop: true,
  );
  return animation.createTicker();
}

Paint _spritePaint() => Paint()..filterQuality = linkedListTextureQuality;

bool _circleHitsRect(Offset c, double r, Rect rect) {
  final dx = c.dx - c.dx.clamp(rect.left, rect.right);
  final dy = c.dy - c.dy.clamp(rect.top, rect.bottom);
  return dx * dx + dy * dy <= r * r;
}

// ---------------------------------------------------------------------------
// Brasa da Locomotiva
// ---------------------------------------------------------------------------

/// Uma brasa cuspida pela chaminé: voa em parábola de [from] até [to] (o
/// teto de um vagão) em [flightTime], com uma sombra crescendo no ponto de
/// pouso como telegraph, e chama [onLand] ao tocar.
///
/// Não fere em voo — o perigo é o que ela deixa aceso ([BrasaScorch]).
class BrasaShot extends Component {
  BrasaShot({
    required this.from,
    required this.to,
    required this.flightTime,
    required this.isCancelled,
    this.arcHeight = 260,
    this.onLand,
    super.priority = fxPriorityPhaseEffects,
  });

  final Vector2 from;
  final Vector2 to;
  final double flightTime;
  final double arcHeight;
  final bool Function() isCancelled;
  final void Function(Vector2 at)? onLand;

  double _age = 0;
  final List<Offset> _trail = [];
  final Paint _paint = Paint()..blendMode = BlendMode.plus;
  final Paint _sprite = _spritePaint();
  SpriteAnimationTicker? _ticker;

  @override
  Future<void> onLoad() async {
    _ticker = await _loopTicker(fxBrasaAssetPath, brasaStepTime);
  }

  Vector2 positionAt(double t) {
    final k = t.clamp(0.0, 1.0);
    return Vector2(
      from.x + (to.x - from.x) * k,
      from.y + (to.y - from.y) * k - arcHeight * 4 * k * (1 - k),
    );
  }

  Vector2 get position => positionAt(_age / flightTime);

  @override
  void update(double dt) {
    super.update(dt);
    if (isCancelled()) {
      removeFromParent();
      return;
    }
    _age += dt;
    _ticker?.update(dt);
    _trail.insert(0, position.toOffset());
    if (_trail.length > 7) {
      _trail.removeLast();
    }
    if (_age >= flightTime) {
      onLand?.call(to.clone());
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / flightTime).clamp(0.0, 1.0);

    // Telegraph: a sombra no teto do vagão, crescendo e esquentando.
    final shadowW = 18 + 34 * GameCurves.softOutAt(k);
    canvas.drawOval(
      Rect.fromCenter(
        center: to.toOffset(),
        width: shadowW * 2,
        height: shadowW * 0.55,
      ),
      Paint()..color = const Color(0xFF1A0500).withValues(alpha: 0.25 + 0.3 * k),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: to.toOffset(),
        width: shadowW * 1.6,
        height: shadowW * 0.4,
      ),
      _paint
        ..color = const Color(0xFFFF5A1E)
            .withValues(alpha: 0.12 + 0.35 * k * (0.7 + 0.3 * math.sin(_age * 30))),
    );

    // Rastro de fagulhas.
    for (var i = _trail.length - 1; i >= 1; i--) {
      final fade = 1 - i / _trail.length;
      canvas.drawCircle(
        _trail[i],
        6 * fade,
        _paint..color = const Color(0xFFFF7A2A).withValues(alpha: 0.5 * fade),
      );
    }

    // A brasa: halo de luz por baixo, o sprite por cima.
    final p = position.toOffset();
    final flicker = 0.85 + 0.15 * math.sin(_age * 42);
    canvas.drawCircle(
      p,
      24 * flicker,
      _paint..color = const Color(0xFFFF4A10).withValues(alpha: 0.3),
    );
    final ticker = _ticker;
    if (ticker == null) {
      return;
    }
    const size = brasaSpriteWidth;
    ticker.getSprite().render(
          canvas,
          position: Vector2(p.dx - size / 2, p.dy - size / 2),
          size: Vector2.all(size),
          overridePaint: _sprite,
        );
  }
}

/// A brasa acesa no teto de [vagao], em [at]. Queima por [duration]; se o
/// player estiver de pé sobre ela, chama [onTouch] (o dano e a imunidade
/// pós-golpe ficam com o player). Apaga sozinha se o vagão deixar de ser
/// chão — caiu, foi removido ou trocado pelo empurrão.
class BrasaScorch extends Component {
  BrasaScorch({
    required this.vagao,
    required this.at,
    required this.player,
    required this.onTouch,
    required this.isCancelled,
    this.duration = 1.1,
    this.radius = 30,
    super.priority = fxPriorityPhaseEffects,
  });

  final Vagao vagao;
  final Vector2 at;
  final Player player;
  final void Function() onTouch;
  final bool Function() isCancelled;
  final double duration;

  /// Meia largura da área que queima, em px de mundo.
  final double radius;

  /// Quanto acima do teto o pé ainda conta como "pisando" nela.
  static const double footTolerance = 16;

  /// Tempo de fade no fim, quando ela já não queima.
  static const double fadeOut = 0.2;

  double _age = 0;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;
  final Paint _sprite = _spritePaint();
  SpriteAnimationTicker? _ticker;

  bool get burning => _age < duration;

  @override
  Future<void> onLoad() async {
    _ticker = await _loopTicker(fxBrasaScorchAssetPath, brasaScorchStepTime);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    _ticker?.update(dt);
    final gone = isCancelled() ||
        vagao.isRemoved ||
        !vagao.isSolid ||
        _age >= duration + fadeOut;
    if (gone) {
      removeFromParent();
      return;
    }
    if (burning && touchesPlayer) {
      onTouch();
    }
  }

  /// Se o pé do player está sobre a brasa agora.
  bool get touchesPlayer {
    if (player.isDefeated || player.isRespawning) {
      return false;
    }
    final dx = (player.position.x - at.x).abs();
    final dy = at.y - player.position.y;
    return dx <= radius + projectileBodyHalfWidth * 0.5 &&
        dy >= -footTolerance &&
        dy <= footTolerance;
  }

  @override
  void render(Canvas canvas) {
    final life = burning
        ? 1.0
        : (1 - (_age - duration) / fadeOut).clamp(0.0, 1.0);
    final ignite = GameCurves.softOutAt((_age / 0.12).clamp(0.0, 1.0));
    final c = at.toOffset();
    final w = radius * 2 * ignite;
    // Mancha de calor no teto.
    canvas.drawOval(
      Rect.fromCenter(center: c, width: w * 1.3, height: 12),
      _paint..color = const Color(0xFFFF4A10).withValues(alpha: 0.45 * life),
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: w * 0.7, height: 6),
      _paint..color = const Color(0xFFFFC060).withValues(alpha: 0.8 * life),
    );
    // O fogo: acende crescendo de baixo para cima e some em fade. A base
    // do sprite fica no teto; a largura acompanha a área que queima.
    final ticker = _ticker;
    if (ticker == null || life <= 0) {
      return;
    }
    final width = brasaScorchSpriteWidth * (0.6 + 0.4 * ignite);
    final height = width / brasaScorchAspect * ignite;
    _sprite.color = const Color(0xFFFFFFFF).withValues(alpha: life);
    ticker.getSprite().render(
          canvas,
          position: Vector2(c.dx - width / 2, c.dy - height + 2),
          size: Vector2(width, height),
          overridePaint: _sprite,
        );
  }
}

// ---------------------------------------------------------------------------
// Ponteiro Solto
// ---------------------------------------------------------------------------

/// O elo que o RemoverNo arrebentou, voando como bumerangue.
///
/// Sai de [start] na direção [direction] (+1 / -1 em x) a [speed], freia
/// até parar depois de [reach] px e volta acelerando para [returnTo] (a mão
/// do boss). A altura acompanha [flightY] — a altura do peito de quem está
/// de pé no trilho naquele x —, então o elo percorre o ziguezague da lista
/// em vez de passar por cima ou por baixo dos vagões. Fere o player
/// uma vez ao cruzar o corpo dele ([onHitPlayer]).
///
/// Se a espada acertar o elo ([Player.swordHitbox] vivo), ele é **rebatido**:
/// deixa de ferir o player, dispara de volta para o boss e, ao chegar,
/// chama [onReturnDeflected] — quem decide se isso dá dano é o diretor.
class PonteiroSolto extends Component {
  PonteiroSolto({
    required Vector2 start,
    required this.direction,
    required this.speed,
    required this.reach,
    required this.flightY,
    required this.returnTo,
    required this.player,
    required this.isCancelled,
    this.onHitPlayer,
    this.onDeflected,
    this.onReturnDeflected,
    this.onCaught,
    this.radius = 18,
    this.maxLife = 5,
    super.priority = fxPriorityPhaseEffects,
  }) : _position = start.clone();

  final double direction;
  final double speed;
  final double reach;
  final double Function(double x) flightY;
  final Vector2 Function() returnTo;
  final Player player;
  final bool Function() isCancelled;
  final void Function(Vector2 at)? onHitPlayer;
  final void Function(Vector2 at)? onDeflected;
  final void Function(Vector2 at)? onReturnDeflected;
  final void Function(Vector2 at)? onCaught;

  /// Raio de contato, em px de mundo.
  final double radius;

  /// Segurança: some depois disso, aconteça o que acontecer.
  final double maxLife;

  /// Velocidade da volta depois de rebatido.
  static const double deflectSpeed = 1100;

  /// Quanto o giro acelera depois de rebatido.
  static const double deflectSpinBoost = 1.6;

  final Vector2 _position;
  Vector2 get position => _position.clone();

  late double _vx = direction * speed;
  late final double _decel = speed * speed / (2 * reach);
  bool _returning = false;
  bool _deflected = false;
  bool _hitPlayer = false;
  double _age = 0;
  final List<Offset> _trail = [];

  bool get isReturning => _returning;
  bool get isDeflected => _deflected;
  bool get hasHitPlayer => _hitPlayer;

  SpriteAnimationTicker? _ticker;
  final Paint _sprite = _spritePaint();
  final Paint _glow = Paint()..blendMode = BlendMode.plus;

  @override
  Future<void> onLoad() async {
    _ticker = await _loopTicker(fxPonteiroSoltoAssetPath, ponteiroSoltoStepTime);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isCancelled()) {
      removeFromParent();
      return;
    }
    _age += dt;
    if (_age >= maxLife) {
      removeFromParent();
      return;
    }
    // O giro está nos quadros da tira; rebatido, ele gira mais rápido.
    _ticker?.update(dt * (_deflected ? deflectSpinBoost : 1));

    final home = returnTo();
    if (_deflected) {
      // Linha reta e rápida de volta ao boss.
      final to = home - _position;
      final step = deflectSpeed * dt;
      if (to.length <= step + radius) {
        _position.setFrom(home);
        onReturnDeflected?.call(home.clone());
        removeFromParent();
        return;
      }
      _position.addScaled(to.normalized(), step);
    } else {
      // Bumerangue: freia indo, acelera voltando.
      final homeSign = (home.x - _position.x).sign;
      if (!_returning) {
        final before = _vx;
        _vx -= direction * _decel * dt;
        if (before.sign != _vx.sign || _vx == 0) {
          _returning = true;
        }
      } else {
        _vx += homeSign * _decel * dt;
        _vx = _vx.clamp(-speed * 1.1, speed * 1.1);
      }
      _position.x += _vx * dt;
      // Assenta na altura de voo e ondula um pouco.
      // Perto da mão, sobe/desce para ela; no resto, segue o trilho.
      final nearHome = (home.x - _position.x).abs() < 120;
      final targetY =
          (nearHome ? home.y : flightY(_position.x)) + math.sin(_age * 7) * 8;
      _position.y += (targetY - _position.y) * math.min(1, dt * 6);

      if (_returning && (home.x - _position.x).sign != homeSign) {
        // Passou da mão: o boss pegou de volta.
        onCaught?.call(home.clone());
        removeFromParent();
        return;
      }

      _checkContacts();
    }

    _trail.insert(0, _position.toOffset());
    if (_trail.length > 5) {
      _trail.removeLast();
    }
  }

  void _checkContacts() {
    if (player.isDefeated || player.isRespawning) {
      return;
    }
    final c = _position.toOffset();
    final sword = player.swordHitbox;
    if (sword.isLoaded &&
        sword.isLive &&
        _circleHitsRect(c, radius + 6, sword.hitbox.toAbsoluteRect())) {
      _deflected = true;
      _trail.clear();
      onDeflected?.call(_position.clone());
      return;
    }
    if (!_hitPlayer && _circleHitsRect(c, radius, playerBodyRect(player))) {
      _hitPlayer = true;
      onHitPlayer?.call(_position.clone());
    }
  }

  @override
  void render(Canvas canvas) {
    final hot = _deflected
        ? const Color(0xFF9FD4FF)
        : const Color(0xFFFF8A3A);
    // Fantasmas do giro.
    for (var i = _trail.length - 1; i >= 1; i--) {
      final fade = 1 - i / _trail.length;
      canvas.drawCircle(
        _trail[i],
        radius * 0.9 * fade,
        _glow..color = hot.withValues(alpha: 0.28 * fade),
      );
    }
    final p = _position.toOffset();
    canvas.drawCircle(
      p,
      radius * 1.25,
      _glow..color = hot.withValues(alpha: 0.32),
    );

    final ticker = _ticker;
    if (ticker == null) {
      return;
    }
    const size = ponteiroSoltoSpriteWidth;
    ticker.getSprite().render(
          canvas,
          position: Vector2(p.dx - size / 2, p.dy - size / 2),
          size: Vector2.all(size),
          overridePaint: _sprite,
        );
  }
}
