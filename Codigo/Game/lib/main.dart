import 'dart:async';

import 'package:flutter/material.dart';

import 'hub/hub_screen.dart';
import 'menu/menu_screen.dart';
import 'shared/audio/ui_sounds.dart';
import 'shared/settings/game_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GameSettings.instance.load();
  unawaited(UiSounds.instance.load());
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
      routes: {HubScreen.routeName: (_) => const HubScreen()},
    );
  }
}
