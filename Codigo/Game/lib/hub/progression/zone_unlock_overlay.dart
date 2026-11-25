// Faixas de cinema, clarão e letreiro da área liberada, mais o aviso de quando o jogador encosta na névoa.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/input/touch_controls.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/key_labels.dart';
import '../hub_game.dart';
import 'hub_zones.dart';
import 'pixel_sprites.dart';
import 'zone_unlock_cinematic.dart';

class ZoneUnlockOverlay extends StatelessWidget {
  const ZoneUnlockOverlay({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ZoneUnlockCinematic?>(
      valueListenable: game.cinematic,
      builder: (context, cine, _) {
        if (cine == null) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: game.clock,
          builder: (context, _) => _frame(context, cine),
        );
      },
    );
  }

  Widget _frame(BuildContext context, ZoneUnlockCinematic cine) {
    final size = MediaQuery.sizeOf(context);
    final s = math.min(size.width / 1280, size.height / 720).clamp(0.5, 1.4);
    final bar = size.height * 0.12 * cine.letterbox;
    final zone = cine.zone;
    final settings = GameSettings.instance;
    final key = settings.touchControlsVisible
        ? touchLabel(GameAction.interact)
        : keysLabel(settings.keysFor(GameAction.interact));
    return GestureDetector(
      key: const Key('zone-unlock-cinematic'),
      behavior: HitTestBehavior.opaque,
      onTap: cine.skip,
      child: Stack(
        children: [
          if (cine.flash > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(color: Colors.white.withValues(alpha: 0.7 * cine.flash)),
              ),
            ),
          Positioned(left: 0, right: 0, top: 0, height: bar, child: const ColoredBox(color: Colors.black)),
          Positioned(left: 0, right: 0, bottom: 0, height: bar, child: const ColoredBox(color: Colors.black)),
          if (cine.bannerOpacity > 0)
            Positioned(
              left: 0,
              right: 0,
              top: bar + 24 * s,
              child: Opacity(opacity: cine.bannerOpacity, child: _banner(zone, cine, s)),
            ),
          if (cine.skipHint > 0)
            Positioned(
              right: 24 * s,
              bottom: math.max(8.0, bar / 2 - 8 * s),
              child: Opacity(
                opacity: 0.75 * cine.skipHint,
                child: Text(
                  settings.touchControlsVisible ? 'TOQUE NA TELA PARA PULAR' : '$key PULAR',
                  style: pixelText(math.max(10 * s, 8), SettingsColors.muted),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _banner(HubZone zone, ZoneUnlockCinematic cine, double s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'NOVA ÁREA DESBLOQUEADA',
          textAlign: TextAlign.center,
          style: pixelText(math.max(26 * s, 13), kSealGold),
        ),
        SizedBox(height: 14 * s),
        Container(height: math.max(4 * s, 2), width: 520 * s, color: zone.color),
        SizedBox(height: 14 * s),
        Text(
          zone.area,
          textAlign: TextAlign.center,
          style: pixelText(math.max(16 * s, 10), Colors.white),
        ),
        SizedBox(height: 12 * s),
        Opacity(
          opacity: cine.subtitleOpacity,
          child: Text(
            '${zone.professor} TE ESPERA  ·  ${zone.phaseTitle}',
            textAlign: TextAlign.center,
            style: pixelText(math.max(12 * s, 8), zone.color),
          ),
        ),
      ],
    );
  }
}

class SealNoticeToast extends StatelessWidget {
  const SealNoticeToast({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HubZone?>(
      valueListenable: game.sealNotice,
      builder: (context, zone, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, -0.3), end: Offset.zero).animate(animation),
              child: child,
            ),
          ),
          child: zone == null ? const SizedBox.shrink(key: ValueKey('none')) : _toast(context, zone),
        );
      },
    );
  }

  Widget _toast(BuildContext context, HubZone zone) {
    final size = MediaQuery.sizeOf(context);
    final s = math.min(size.width / 1280, size.height / 720).clamp(0.55, 1.2);
    return Container(
      key: ValueKey(zone.faseId),
      constraints: BoxConstraints(maxWidth: math.min(size.width - 32, 620 * s)),
      padding: EdgeInsets.symmetric(horizontal: 20 * s, vertical: 14 * s),
      decoration: BoxDecoration(
        color: const Color(0xE6000000),
        border: Border.all(color: kSealGold, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${zone.area} ESTÁ SELADA',
            textAlign: TextAlign.center,
            style: pixelText(math.max(13 * s, 9), Colors.white, height: 1.4),
          ),
          SizedBox(height: 8 * s),
          Text(
            'VENÇA ${game.requirementFor(zone).toUpperCase()} PARA DISSIPAR A NÉVOA',
            textAlign: TextAlign.center,
            style: pixelText(math.max(10 * s, 8), kSealGold, height: 1.5),
          ),
        ],
      ),
    );
  }
}
