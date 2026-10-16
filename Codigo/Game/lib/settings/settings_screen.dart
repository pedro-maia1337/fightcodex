import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../menu/menu_layout.dart';
import '../shared/audio/ui_sounds.dart';
import '../sobre/sobre_assets.dart';
import '../sobre/sobre_background.dart';
import '../sobre/sobre_screen.dart';
import 'settings_panel.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  static Route<void> route() {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, _, _) => const SettingsScreen(),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  final _assets = SobreAssetSet.load();
  late final AnimationController _panelEntry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );
  late final _panelCurve = CurvedAnimation(
    parent: _panelEntry,
    curve: Curves.easeOut,
  );

  @override
  void initState() {
    super.initState();
    UiSounds.instance.play(UiSound.open);
    _assets.then((_) {
      if (mounted) _panelEntry.forward();
    });
  }

  bool _closing = false;

  @override
  void dispose() {
    _panelCurve.dispose();
    _panelEntry.dispose();
    super.dispose();
  }

  void _back() {
    if (_closing) return;
    _closing = true;
    UiSounds.instance.play(UiSound.close);
    Navigator.of(context).maybePop();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _back();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1A33),
      body: Focus(
        onKeyEvent: _onKey,
        child: FutureBuilder<SobreAssetSet>(
          future: _assets,
          builder: (context, snapshot) {
            final assets = snapshot.data;
            if (assets == null) return const SizedBox.expand();
            return Stack(
              children: [
                SobreBackground(assets: assets),
                SafeArea(child: _panelLayer()),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _panelLayer() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvas = MenuLayout.canvasSize;
        const area = SobreScreen.panelArea;
        final sx = constraints.maxWidth / canvas.width;
        final sy = constraints.maxHeight / canvas.height;
        final rect = Rect.fromLTRB(
          area.left * sx,
          area.top * sy,
          area.right * sx,
          area.bottom * sy,
        );
        final scale = math.min(
          rect.width / area.width,
          rect.height / area.height,
        );
        return Stack(
          children: [
            Positioned.fromRect(
              rect: rect,
              child: FadeTransition(
                opacity: _panelCurve,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0.06, 0),
                    end: Offset.zero,
                  ).animate(_panelCurve),
                  child: SettingsPanel(scale: scale, onBack: _back),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
