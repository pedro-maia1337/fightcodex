import 'package:flutter/services.dart';

import '../menu/menu_assets.dart';

/// Asset paths used by the "Sobre" screen (and by the SOBRE menu item).
abstract final class SobreAssets {
  static const root = 'assets/sobre/';

  static const title = '${root}texto-titulo-sobre.png';
  static const subtitle = '${root}texto-subtitulo-codex.png';
  static const menuItem = '${root}texto-sobre.png';
  static const menuItemSelected = '${root}texto-sobre-selecionado.png';
  static const back = '${root}texto-voltar.png';
  static const backSelected = '${root}texto-voltar-selecionado.png';

  static const panel = '${root}ui-painel-9slice.png';
  static const panelOrnament = '${root}ui-painel-ornamento.png';
  static const divider = '${root}ui-divisor.png';
  static const avatarFrame = '${root}ui-moldura-avatar.png';
  static const avatarFrameSelected = '${root}ui-moldura-avatar-selecionada.png';
  static const arrowUp = '${root}ui-seta-cima.png';
  static const arrowDown = '${root}ui-seta-baixo.png';

  static String avatar(String id) => '${root}avatares/avatar-$id.png';

  // Planned art that may not be in the repository yet. Each one has a
  // fallback, resolved at runtime by [SobreAssetSet.load].
  static const nightBackground = '${root}camada-1-fundo-sobre.png';
  static const nightCampus = '${root}camada-2-campus-sobre.png';
  static const nightForeground = '${root}camada-3-frente-sobre.png';
  static const star = '${root}fx-estrela.png';
  static const glyphs = '${root}fx-glifos-estruturas.png';
  static const logo = '${root}logo-puc-minas-mono.png';

  /// Images owned by this screen, evicted from the cache when it closes.
  static const owned = [
    title,
    subtitle,
    back,
    backSelected,
    panel,
    panelOrnament,
    divider,
    avatarFrame,
    avatarFrameSelected,
    arrowUp,
    arrowDown,
    nightBackground,
    nightCampus,
    nightForeground,
    star,
    glyphs,
    logo,
  ];
}

/// Which optional assets are bundled, with the fallback chosen for each.
class SobreAssetSet {
  const SobreAssetSet._(this._available);

  final Set<String> _available;

  static Future<SobreAssetSet> load([AssetBundle? bundle]) async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(
        bundle ?? rootBundle,
      );
      return SobreAssetSet._(manifest.listAssets().toSet());
    } catch (_) {
      return const SobreAssetSet._({});
    }
  }

  bool has(String path) => _available.contains(path);

  /// Night layer when bundled; otherwise the menu layer, darkened.
  ({String path, bool darken}) background() => has(SobreAssets.nightBackground)
      ? (path: SobreAssets.nightBackground, darken: false)
      : (path: MenuAssets.background, darken: true);

  ({String path, bool darken}) campus() => has(SobreAssets.nightCampus)
      ? (path: SobreAssets.nightCampus, darken: false)
      : (path: MenuAssets.campus, darken: true);

  String foreground() => has(SobreAssets.nightForeground)
      ? SobreAssets.nightForeground
      : MenuAssets.foreground;

  String? get star => has(SobreAssets.star) ? SobreAssets.star : null;
  String? get glyphs => has(SobreAssets.glyphs) ? SobreAssets.glyphs : null;
  String? get logo => has(SobreAssets.logo) ? SobreAssets.logo : null;
}
