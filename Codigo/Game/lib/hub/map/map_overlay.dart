// Mapa grande do hub: escolher um destino na lista ou clicar no mapa traça
// o menor caminho (Dijkstra) até lá.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/key_labels.dart';
import '../../sobre/sobre_assets.dart';
import '../hub_game.dart';
import 'hub_map.dart';
import 'hub_navigator.dart';
import 'hub_places.dart';
import 'map_painter.dart';

class HubMapOverlay extends StatelessWidget {
  const HubMapOverlay({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HubMapController?>(
      valueListenable: game.mapView,
      builder: (context, controller, _) => controller == null
          ? const SizedBox.shrink()
          : _MapScreen(key: ObjectKey(controller), game: game, controller: controller),
    );
  }
}

class _MapScreen extends StatefulWidget {
  const _MapScreen({super.key, required this.game, required this.controller});

  final HubGame game;
  final HubMapController controller;

  @override
  State<_MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<_MapScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))
    ..forward();

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final controller = widget.controller;
    return LayoutBuilder(
      builder: (context, box) {
        final s = math.min(box.maxWidth / 1280, box.maxHeight / 720);
        return AnimatedBuilder(
          animation: _entry,
          builder: (context, child) {
            final t = Curves.easeOutCubic.transform(_entry.value);
            return Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    onTap: game.closeMap,
                    child: Opacity(
                      opacity: t,
                      child: const ColoredBox(color: SettingsColors.dim),
                    ),
                  ),
                ),
                Center(
                  child: Opacity(
                    opacity: t,
                    child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
                  ),
                ),
              ],
            );
          },
          child: SizedBox(
            width: box.maxWidth * 0.95,
            height: box.maxHeight * 0.93,
            child: Stack(
              children: [
                Positioned.fill(
                  child: PixelNineSlice(
                    image: SobreAssets.panel,
                    centerSlice: const Rect.fromLTWH(32, 32, 128, 128),
                    spriteScale: 1.1 * s,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(34 * s, 28 * s, 34 * s, 22 * s),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(controller.map, s),
                      SizedBox(height: 14 * s),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _MapCanvas(game: game, controller: controller),
                            ),
                            SizedBox(width: 20 * s),
                            SizedBox(
                              width: math.max(320 * s, 200),
                              child: _Sidebar(game: game, controller: controller, s: s),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 12 * s),
                      ListenableBuilder(listenable: GameSettings.instance, builder: (context, _) => _hints(s)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(HubMap map, double s) {
    final graph = map.nav.graph;
    return Padding(
      padding: const EdgeInsets.only(right: 44),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('MAPA DO CAMPUS', style: pixelText(math.max(20 * s, 12), SettingsColors.accent)),
          const Spacer(),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                'GRAFO: ${formatThousands(graph.vertexCount)} VÉRTICES · '
                '${formatThousands(graph.edgeCount)} ARESTAS',
                style: pixelText(math.max(9 * s, 7), SettingsColors.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hints(double s) {
    final settings = GameSettings.instance;
    final touch = settings.touchControlsVisible;
    String first(GameAction action) => keyLabel(settings.keysFor(action).firstOrNull);
    final style = pixelText(math.max(9 * s, 7), SettingsColors.muted);
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              touch
                  ? 'TOQUE EM UM DESTINO OU NO MAPA PARA TRAÇAR ROTA'
                  : '${first(GameAction.moveUp)} ${first(GameAction.moveDown)} ESCOLHER   '
                      '${first(GameAction.interact)} IR   CLIQUE NO MAPA: MARCAR PONTO   '
                      'BACKSPACE LIMPAR ROTA',
              style: style,
            ),
          ),
        ),
        SizedBox(width: 20 * s),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: widget.game.closeMap,
            child: Text(
              touch ? 'FECHAR' : '${first(GameAction.map)} / ESC FECHAR',
              style: style.copyWith(color: SettingsColors.text),
            ),
          ),
        ),
      ],
    );
  }
}

class _MapCanvas extends StatelessWidget {
  const _MapCanvas({required this.game, required this.controller});

  final HubGame game;
  final HubMapController controller;

  static const double _pickRadius = 18;

  @override
  Widget build(BuildContext context) {
    final map = controller.map;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF050B18),
        border: Border.all(color: SettingsColors.blockEdge, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            final t = MapTransform.fit(map.bounds, size);
            return MouseRegion(
              cursor: SystemMouseCursors.precise,
              onHover: (e) => controller.hoverAt(t.toWorld(e.localPosition)),
              onExit: (_) => controller.hoverAt(null),
              child: GestureDetector(
                key: const Key('hub-map-canvas'),
                onTapUp: (d) => controller.pickAt(t.toWorld(d.localPosition), radius: _pickRadius / t.scale),
                child: CustomPaint(
                  size: size,
                  painter: HubMapPainter(
                    game: game,
                    map: map,
                    mode: MapMode.full,
                    controller: controller,
                    repaint: Listenable.merge([game.clock, controller]),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.game, required this.controller, required this.s});

  final HubGame game;
  final HubMapController controller;
  final double s;

  @override
  Widget build(BuildContext context) {
    final map = controller.map;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, map.navigator]),
      builder: (context, _) {
        final entries = controller.entries;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('DESTINOS', style: pixelText(math.max(10 * s, 7), SettingsColors.muted)),
            SizedBox(height: 8 * s),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0) SizedBox(height: 5 * s),
                      _EntryRow(
                        map: map,
                        destination: entries[i],
                        meters: controller.metersTo(entries[i].position),
                        selected: controller.hover == null && controller.selected == i,
                        current: map.navigator.destination == entries[i],
                        s: s,
                        onHover: () => controller.highlight(i),
                        onTap: () => controller.confirm(i),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(height: 10 * s),
            _RouteBox(game: game, controller: controller, s: s),
          ],
        );
      },
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.map,
    required this.destination,
    required this.meters,
    required this.selected,
    required this.current,
    required this.s,
    required this.onHover,
    required this.onTap,
  });

  final HubMap map;
  final NavDestination destination;
  final double? meters;
  final bool selected;
  final bool current;
  final double s;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? SettingsColors.accent : SettingsColors.text;
    final size = math.max(11 * s, 8.0);
    final icon = math.max(26 * s, 20.0);
    if (selected) _keepVisible(context);
    final face = destination.face;
    final image = destination.npc == null ? null : map.faces[destination.npc!.npc.nome];
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(),
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          height: math.max(40 * s, 32),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PixelNineSlice(
                image: selected ? SobreAssets.avatarFrameSelected : SobreAssets.avatarFrame,
                centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
                spriteScale: 0.5 * s,
                minSourceSize: 34,
                fill: SettingsColors.capFill,
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 14 * s),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: icon,
                      child: CustomPaint(
                        painter: face != null && image != null
                            ? _FaceIconPainter(face: face, image: image)
                            : const _PlaceIconPainter(),
                      ),
                    ),
                    SizedBox(width: 10 * s),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(destination.label, style: pixelText(size, color)),
                      ),
                    ),
                    SizedBox(width: 8 * s),
                    if (current)
                      Text('ROTA', style: pixelText(math.max(8 * s, 7), kRouteColor))
                    else
                      Text(
                        meters == null ? '---' : formatMeters(meters!),
                        style: pixelText(math.max(9 * s, 7), SettingsColors.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _keepVisible(BuildContext context) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    const duration = Duration(milliseconds: 120);
    Scrollable.ensureVisible(
      context,
      duration: duration,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    Scrollable.ensureVisible(
      context,
      duration: duration,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  });
}

class _RouteBox extends StatelessWidget {
  const _RouteBox({required this.game, required this.controller, required this.s});

  final HubGame game;
  final HubMapController controller;
  final double s;

  @override
  Widget build(BuildContext context) {
    final nav = controller.map.navigator;
    final dest = nav.destination;
    final small = pixelText(math.max(8 * s, 7), SettingsColors.muted, height: 1.6);
    final strong = pixelText(math.max(10 * s, 7), SettingsColors.text, height: 1.6);
    final preview = controller.previewMeters;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SettingsColors.capFill,
        border: Border.all(color: SettingsColors.blockEdge, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: EdgeInsets.all(12 * s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dest != null) ...[
              Text('ROTA ATUAL', style: small),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${dest.label}  ',
                      style: strong.copyWith(color: kRouteColor),
                    ),
                    TextSpan(text: formatMeters(nav.remainingMeters), style: strong),
                  ],
                ),
              ),
              Text('DIJKSTRA: ${formatThousands(nav.lastVisited)} VÉRTICES VISITADOS', style: small),
              SizedBox(height: 8 * s),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  key: const Key('hub-map-clear'),
                  onTap: game.clearRoute,
                  child: Text('× LIMPAR ROTA', style: strong.copyWith(color: SettingsColors.warning)),
                ),
              ),
            ] else ...[
              Text('SEM ROTA', style: strong),
              Text(
                GameSettings.instance.touchControlsVisible
                    ? 'ESCOLHA UM DESTINO OU TOQUE NO MAPA.'
                    : 'ESCOLHA UM DESTINO OU CLIQUE NO MAPA.',
                style: small,
              ),
            ],
            if (preview != null) ...[
              SizedBox(height: 6 * s),
              Text(
                'PRÉVIA: ${formatMeters(preview)} · ${formatThousands(controller.visited)} VÉRTICES',
                style: small.copyWith(color: kPreviewColor),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FaceIconPainter extends CustomPainter {
  const _FaceIconPainter({required this.face, required this.image});

  final NpcFace face;
  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) {
    paintFace(canvas, image, face, size.center(Offset.zero), size.shortestSide / 2 - 2);
  }

  @override
  bool shouldRepaint(_FaceIconPainter old) => old.face != face || old.image != image;
}

class _PlaceIconPainter extends CustomPainter {
  const _PlaceIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.36;
    final diamond = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - r, c.dy)
      ..close();
    canvas.drawPath(diamond, Paint()..color = kRouteOutline);
    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = kPlaceColor,
    );
    canvas.drawCircle(c, 2, Paint()..color = kPlaceColor);
  }

  @override
  bool shouldRepaint(_PlaceIconPainter old) => false;
}
