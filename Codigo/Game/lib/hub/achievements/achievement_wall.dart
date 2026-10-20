// Mural de conquistas do hub: todas as conquistas, com as ganhas em destaque.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/achievements/achievement_icon.dart';
import '../../shared/database/conquista_repository.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/key_labels.dart';
import '../../sobre/sobre_assets.dart';
import '../hub_game.dart';

class HubAchievementWall extends StatelessWidget {
  const HubAchievementWall({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: game.achievementsOpen,
      builder: (context, open, _) => open ? _WallScreen(game: game) : const SizedBox.shrink(),
    );
  }
}

/// Botão do troféu no canto da tela, que abre o mural.
class HubAchievementButton extends StatelessWidget {
  const HubAchievementButton({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      // GRAFO: voltar `game.mapView` na lista e `game.mapView.value != null ||` no if.
      listenable: Listenable.merge([/* game.mapView, */ game.achievementsOpen, GameSettings.instance]),
      builder: (context, _) {
        if (/* game.mapView.value != null || */ game.achievementsOpen.value) return const SizedBox.shrink();
        final key = keyLabel(GameSettings.instance.keysFor(GameAction.achievements).firstOrNull);
        return Tooltip(
          message: 'Conquistas ($key)',
          child: PixelButton(
            key: const Key('hub-achievements-open'),
            label: 'Conquistas',
            tapSound: null,
            onTap: game.openAchievements,
            builder: (context, highlighted) => SizedBox.square(
              dimension: 48,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PixelNineSlice(
                    image: highlighted ? SobreAssets.avatarFrameSelected : SobreAssets.avatarFrame,
                    centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
                    spriteScale: 0.5,
                    fill: SettingsColors.capFill,
                  ),
                  Center(
                    child: PixelTrophyIcon(
                      size: 24,
                      color: highlighted ? SettingsColors.accent : SettingsColors.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WallScreen extends StatefulWidget {
  const _WallScreen({required this.game});

  final HubGame game;

  @override
  State<_WallScreen> createState() => _WallScreenState();
}

class _WallScreenState extends State<_WallScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))
    ..forward();
  final Future<List<Conquista>> _conquistas = const ConquistaRepository().findAll();

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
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
                    onTap: game.closeAchievements,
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
            width: math.min(box.maxWidth * 0.95, 1100 * math.max(s, 0.5)),
            height: box.maxHeight * 0.88,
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
                  child: FutureBuilder<List<Conquista>>(
                    future: _conquistas,
                    builder: (context, snapshot) {
                      final conquistas = snapshot.data;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _header(conquistas, s),
                          SizedBox(height: 18 * s),
                          Expanded(child: _body(snapshot, s)),
                          SizedBox(height: 12 * s),
                          ListenableBuilder(listenable: GameSettings.instance, builder: (context, _) => _hints(s)),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(List<Conquista>? conquistas, double s) {
    // A engrenagem das configurações fica por cima do canto do painel.
    return Padding(
      padding: const EdgeInsets.only(right: 44),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('MURAL DE CONQUISTAS', style: pixelText(math.max(20 * s, 12), SettingsColors.accent)),
            ),
          ),
          if (conquistas != null)
            Text(
              '${conquistas.where((c) => c.desbloqueada).length}/${conquistas.length} DESBLOQUEADAS',
              style: pixelText(math.max(9 * s, 7), SettingsColors.muted),
            ),
        ],
      ),
    );
  }

  Widget _body(AsyncSnapshot<List<Conquista>> snapshot, double s) {
    final message = pixelText(math.max(10 * s, 8), SettingsColors.muted, height: 1.6);
    if (snapshot.hasError) {
      return Center(child: Text('NÃO FOI POSSÍVEL CARREGAR AS CONQUISTAS.', style: message));
    }
    final conquistas = snapshot.data;
    if (conquistas == null) return Center(child: Text('CARREGANDO...', style: message));
    if (conquistas.isEmpty) return Center(child: Text('NENHUMA CONQUISTA CADASTRADA.', style: message));
    return LayoutBuilder(
      builder: (context, box) {
        final gap = 14 * s;
        final columns = box.maxWidth > 700 ? 2 : 1;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return SingleChildScrollView(
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final conquista in conquistas)
                SizedBox(width: width, child: _AchievementCard(conquista: conquista, s: s)),
            ],
          ),
        );
      },
    );
  }

  Widget _hints(double s) {
    final key = keyLabel(GameSettings.instance.keysFor(GameAction.achievements).firstOrNull);
    final style = pixelText(math.max(9 * s, 7), SettingsColors.muted);
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('CONCLUA AS FASES PARA DESBLOQUEAR CONQUISTAS', style: style),
          ),
        ),
        SizedBox(width: 20 * s),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: widget.game.closeAchievements,
            child: Text('$key / ESC FECHAR', style: style.copyWith(color: SettingsColors.text)),
          ),
        ),
      ],
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({required this.conquista, required this.s});

  final Conquista conquista;
  final double s;

  @override
  Widget build(BuildContext context) {
    final unlocked = conquista.desbloqueada;
    final icon = math.max(112 * s, 64.0);
    final data = conquista.data;
    return SizedBox(
      height: icon + 36 * s,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PixelNineSlice(
            image: unlocked ? SobreAssets.avatarFrameSelected : SobreAssets.avatarFrame,
            centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
            spriteScale: 0.5 * s,
            minSourceSize: 34,
            fill: SettingsColors.capFill,
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 18 * s, vertical: 14 * s),
            child: Row(
              children: [
                AchievementIcon(conquista: conquista, size: icon),
                SizedBox(width: 18 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          conquista.nome.toUpperCase(),
                          style: pixelText(
                            math.max(13 * s, 9),
                            unlocked ? SettingsColors.text : SettingsColors.muted,
                          ),
                        ),
                      ),
                      if (conquista.descricao case final descricao?) ...[
                        SizedBox(height: 10 * s),
                        Text(
                          descricao.toUpperCase(),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: pixelText(math.max(8 * s, 7), SettingsColors.muted, height: 1.6),
                        ),
                      ],
                      SizedBox(height: 10 * s),
                      Text(
                        data == null ? 'BLOQUEADA' : 'GANHA EM ${_formatDate(data)}',
                        style: pixelText(
                          math.max(8 * s, 7),
                          unlocked ? SettingsColors.accent : SettingsColors.warning,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}
