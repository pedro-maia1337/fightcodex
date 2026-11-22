/// Suavização das texturas da fase da lista encadeada.
///
/// As artes desta fase são ilustrações grandes (fundos de ~3200px, boss
/// em células de 300px, vagões de 307px) exibidas em escalas fracionárias
/// — o vagão a ~93%, os fundos a 1/[backdropSupersample], tudo sob o zoom
/// da câmera. Sem filtro, a amostragem vizinho-mais-próximo serrilha as
/// bordas e faz a arte tremular quando a câmera anda. [TextureSmoothing]
/// liga a filtragem bilinear com mipmaps ([linkedListTextureQuality]) em
/// tudo o que é imagem no mundo da fase.
///
/// **O personagem fica de fora** — ele e os efeitos que ele mesmo gera
/// (rastro do dash, arco da espada, estouro do pulo duplo) mantêm o
/// visual de sempre, igual nas outras fases.
library;

import 'dart:ui' show FilterQuality;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

import '../../../shared/fx/parallax_backdrop.dart';
import '../../../shared/player/player.dart';
import '../../../shared/player/player_fx.dart';

/// Filtro das texturas da fase. No desktop usa `medium` (bilinear + mipmaps);
/// no mobile usa `low` (bilinear leve sem geração pesada de mipmaps por GPU).
FilterQuality get linkedListTextureQuality =>
    (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)
        ? FilterQuality.low
        : FilterQuality.medium;

/// Aplica [quality] a cada componente com imagem sob [root].
class TextureSmoothing extends Component {
  TextureSmoothing({
    required this.root,
    FilterQuality? quality,
  })  : quality = quality ?? linkedListTextureQuality,
        super(priority: -1 << 20);

  final Component root;
  final FilterQuality quality;
  double _accum = 1.0;

  @override
  void update(double dt) {
    super.update(dt);
    _accum += dt;
    if (_accum >= 0.25) {
      _accum = 0;
      apply();
    }
  }

  /// Uma passada completa (também chamada direto pelos testes/snapshots).
  void apply() => _visit(root);

  void _visit(Component component) {
    if (component is Player || component is PlayerFxSprite) {
      return; // o personagem não muda.
    }
    if (component is HasPaint) {
      final paint = component.paint;
      if (paint.filterQuality != quality) {
        paint.filterQuality = quality;
      }
    }
    if (component is ParallaxLayer && component.filterQuality != quality) {
      component.filterQuality = quality;
    }
    for (final child in component.children) {
      _visit(child);
    }
  }
}
