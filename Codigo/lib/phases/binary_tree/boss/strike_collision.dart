// Detecta se a bola de fogo ou a explosão acertou o jogador.

import 'dart:ui';

import 'package:flame/components.dart';

import '../../../shared/player/player.dart';
import 'root_strike_config.dart';

class StrikeCollision {
  StrikeCollision(this.player);

  final Player player;

  Rect get _body => Rect.fromLTWH(
    player.position.x - rootStrikePlayerBodyWidth / 2,
    player.position.y - rootStrikePlayerBodyHeight,
    rootStrikePlayerBodyWidth,
    rootStrikePlayerBodyHeight,
  );

  bool hitByCircle(Vector2 center, double radius) {
    final body = _body;
    final dx = center.x - center.x.clamp(body.left, body.right);
    final dy = center.y - center.y.clamp(body.top, body.bottom);
    return dx * dx + dy * dy <= radius * radius;
  }

  bool hitByExplosion(Vector2 impact) {
    final body = _body;
    final cx = impact.x;
    final cy = impact.y - rootExplosionHitRadiusY * 0.5;
    final nx =
        (cx.clamp(body.left, body.right) - cx) / rootExplosionHitRadiusX;
    final ny =
        (cy.clamp(body.top, body.bottom) - cy) / rootExplosionHitRadiusY;
    return nx * nx + ny * ny <= 1;
  }
}
