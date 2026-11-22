// Minimapa no canto da tela: segue o jogador, mostra a rota e os professores.
// Tocar nele abre o mapa grande.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/key_labels.dart';
import '../../sobre/sobre_assets.dart';
import '../hub_game.dart';
import 'hub_map.dart';
import 'map_painter.dart';

const double _kFrameInset = 5;

class HubMinimap extends StatelessWidget {
  const HubMinimap({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HubMap?>(
      valueListenable: game.hubMap,
      builder: (context, map, _) {
        if (map == null) return const SizedBox.shrink();
        return ValueListenableBuilder<HubMapController?>(
          valueListenable: game.mapView,
          builder: (context, open, _) => open != null ? const SizedBox.shrink() : _content(context, map),
        );
      },
    );
  }

  Widget _content(BuildContext context, HubMap map) {
    final screen = MediaQuery.sizeOf(context);
    final side = (math.min(screen.width, screen.height) * 0.27).clamp(112.0, 200.0);
    final s = side / 180;
    return SizedBox(
      width: side,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const Key('hub-minimap'),
              onTap: game.openMap,
              child: SizedBox.square(
                dimension: side,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(_kFrameInset),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: CustomPaint(
                          painter: HubMapPainter(
                            game: game,
                            map: map,
                            mode: MapMode.minimap,
                            repaint: game.clock,
                          ),
                        ),
                      ),
                    ),
                    const IgnorePointer(
                      child: PixelNineSlice(
                        image: SobreAssets.avatarFrame,
                        centerSlice: Rect.fromLTWH(16, 16, 64, 64),
                        spriteScale: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: 6 * s),
          IgnorePointer(
            child: ListenableBuilder(
              listenable: Listenable.merge([map.navigator, GameSettings.instance]),
              builder: (context, _) => _status(map, s),
            ),
          ),
        ],
      ),
    );
  }

  Widget _status(HubMap map, double s) {
    final nav = map.navigator;
    final small = pixelText(math.max(8 * s, 7), SettingsColors.muted, height: 1.5);
    final strong = pixelText(math.max(9 * s, 7), SettingsColors.text, height: 1.5);
    final key = keyLabel(GameSettings.instance.keysFor(GameAction.map).firstOrNull);
    final lines = <Widget>[];
    final arrived = nav.arrived;
    final dest = nav.destination;
    if (arrived != null) {
      lines.add(Text('VOCÊ CHEGOU!', style: strong.copyWith(color: SettingsColors.accent)));
      lines.add(Text(arrived, style: small));
    } else if (dest != null) {
      lines.add(
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${dest.label}  ', style: strong.copyWith(color: kRouteColor)),
                TextSpan(text: formatMeters(nav.remainingMeters), style: strong),
              ],
            ),
          ),
        ),
      );
    }
    if (!GameSettings.instance.touchControlsVisible) {
      lines.add(Text('$key  MAPA', style: small));
      final trophyKey = keyLabel(GameSettings.instance.keysFor(GameAction.achievements).firstOrNull);
      lines.add(Text('$trophyKey  CONQUISTAS', style: small));
      lines.add(Text('I  INVENTÁRIO', style: small));
      lines.add(Text('E  CELULAR', style: small));
    }
    if (lines.isEmpty) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(color: SettingsColors.capFill, borderRadius: BorderRadius.circular(4)),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 6 * s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: lines,
        ),
      ),
    );
  }
}
