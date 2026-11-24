import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'hub/hub_screen.dart';
import 'hub/inventory/hub_inventory.dart';
import 'menu/character_select_screen.dart';
import 'menu/menu_screen.dart';
import 'menu/save_slots_screen.dart';
import 'phases/phase_registry.dart';
import 'shared/audio/game_audio.dart';
import 'shared/audio/ui_sounds.dart';
import 'shared/player/playable_character.dart';
import 'shared/progression/progression_service.dart';
import 'shared/save/save_slot_service.dart';
import 'shared/settings/game_settings.dart';
import 'shared/sync/sync_badge.dart';
import 'shared/sync/sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  await GameSettings.instance.load();
  await GameAudio.configurePlatformAudio();
  await SaveSlotService.instance.init();
  await SelectedCharacterService.instance.load();
  await HubInventoryService.instance.load();
  unawaited(UiSounds.instance.load());
  unawaited(ProgressionService.instance.start(campanhaPadrao));
  unawaited(SyncService.instance.start());
  runApp(const FightCodexApp());
}

class FightCodexApp extends StatelessWidget {
  const FightCodexApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FightCodex',
      debugShowCheckedModeBanner: false,
      home: const MenuScreen(),
      routes: {
        SaveSlotsScreen.routeName: (_) => const SaveSlotsScreen(),
        CharacterSelectScreen.routeName: (_) => const CharacterSelectScreen(),
        HubScreen.routeName: (_) => const HubScreen(),
      },
      builder: (context, child) => Stack(
        children: [
          ?child,
          const Positioned(left: 8, bottom: 8, child: SafeArea(child: SyncBadge())),
        ],
      ),
    );
  }
}
