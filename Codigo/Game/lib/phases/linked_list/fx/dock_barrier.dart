// Barreira que impede o player de subir no tampo da doca do boss.

library;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';

import '../../../shared/physics/arena_wall.dart';
import '../../../shared/player/player.dart';

/// Native x (em `doca-v2.png`) do pilar frontal do tampo da doca — onde a
/// largura da linha 560 começa, depois das correntes.
const double bossDockDeckFrontNativeX = 272;

/// Parede sólida e invisível na frente do tampo da doca.
///
/// O vagão da cabeça encosta na doca, então visualmente o tampo parece a
/// continuação da trilha; mas ele não tem colisor (o player cairia através
/// dele) e é o território do boss. A barreira é uma [ArenaWall] comum — o
/// [Player] já sabe se empurrar para fora dela e ela cancela o dash — que
/// cobre a altura toda da arena, para nem um pulo duplo passar por cima.
///
/// O único acréscimo é o aviso: ao encostar, [onBump] recebe o ponto de
/// contato para a arena tocar o feedback (faíscas + som), limitado por
/// [bumpCooldown] para não repetir enquanto o player segura contra ela.
class DockBarrier extends ArenaWall with CollisionCallbacks {
  DockBarrier({
    required super.left,
    required super.height,
    this.onBump,
    this.bumpCooldown = 0.6,
  }) : super(top: 0, thickness: 80);

  final void Function(Vector2 contact)? onBump;
  final double bumpCooldown;

  double _cooldown = 0;

  @override
  void update(double dt) {
    super.update(dt);
    if (_cooldown > 0) _cooldown -= dt;
  }

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    super.onCollisionStart(intersectionPoints, other);
    if (other is! Player || _cooldown > 0) return;
    _cooldown = bumpCooldown;
    onBump?.call(Vector2(position.x, other.position.y - 50));
  }
}
