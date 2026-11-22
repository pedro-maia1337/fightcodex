// Cartão discreto no HUD mostrando a mini-missão ativa e o aviso de moedas ganhas.

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/hud/coin_icon.dart';
import '../../sobre/sobre_assets.dart';
import '../hub_game.dart';

class HubQuestHud extends StatelessWidget {
  const HubQuestHud({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.quests,
        game.dialog,
        game.lesson,
        game.quiz,
        game.phoneOpen,
        game.mapView,
        game.achievementsOpen,
        game.inventoryOpen,
        game.introCutscene,
        game.graduationCutscene,
        game.periodBanner,
        game.cinematic,
        game.sleeping,
      ]),
      builder: (context, _) {
        if (game.dialog.value != null ||
            game.lesson.value != null ||
            game.quiz.value != null ||
            game.phoneOpen.value ||
            game.mapView.value != null ||
            game.achievementsOpen.value ||
            game.inventoryOpen.value ||
            game.introCutscene.value != null ||
            game.graduationCutscene.value != null ||
            game.periodBanner.value != null ||
            game.cinematic.value != null ||
            game.sleeping.value != null) {
          return const SizedBox.shrink();
        }
        final active = game.quests.active;
        final notice = game.quests.notice;
        if (active == null && notice == null) return const SizedBox.shrink();

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (notice != null)
              _QuestCard(
                borderColor: notice.isReward ? const Color(0xFFFFD54F) : SettingsColors.accent,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ItemSlot(iconPath: notice.icon, size: 28),
                    const SizedBox(width: 8),
                    if (notice.isReward) ...[
                      const PixelCoinIcon(size: 16),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      notice.text,
                      style: pixelText(10, notice.isReward ? const Color(0xFFFFD54F) : SettingsColors.accent),
                    ),
                  ],
                ),
              ),
            if (active != null) ...[
              if (notice != null) const SizedBox(height: 6),
              _QuestCard(
                borderColor: game.quests.hasItem ? SettingsColors.accent : const Color(0xFFFFD54F),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: game.quests.hasItem ? 1.0 : 0.65,
                      child: _ItemSlot(iconPath: active.itemIcon, size: 38),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          game.quests.hasItem
                              ? 'CARREGANDO: ${active.itemName.toUpperCase()}'
                              : 'BUSCAR: ${active.itemName.toUpperCase()}',
                          style: pixelText(
                            10,
                            game.quests.hasItem ? SettingsColors.accent : const Color(0xFFFFD54F),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              game.quests.hasItem
                                  ? 'ENTREGAR PARA ${active.target.toUpperCase()}'
                                  : 'IR ATÉ ${active.pickupSummary}',
                              style: pixelText(9, SettingsColors.text),
                            ),
                            const SizedBox(width: 8),
                            const PixelCoinIcon(size: 14),
                            const SizedBox(width: 4),
                            Text('+${active.reward}', style: pixelText(9, const Color(0xFFFFD54F))),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ItemSlot extends StatelessWidget {
  const _ItemSlot({required this.iconPath, required this.size});

  final String iconPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1426),
        border: Border.all(color: const Color(0xFF3E5A82), width: 1.5),
      ),
      child: Image.asset(
        iconPath,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
      ),
    );
  }
}

class _QuestCard extends StatelessWidget {
  const _QuestCard({required this.child, this.borderColor});

  final Widget child;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: PixelNineSlice(
            image: SobreAssets.avatarFrame,
            centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
            spriteScale: 0.5,
            fill: SettingsColors.capFill,
          ),
        ),
        if (borderColor != null)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: borderColor!, width: 1.5)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: child,
        ),
      ],
    );
  }
}
