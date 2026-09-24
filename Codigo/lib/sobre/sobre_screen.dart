import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../menu/menu_layout.dart';
import 'sobre_assets.dart';
import 'sobre_background.dart';
import 'sobre_panel.dart';

class SobreScreen extends StatefulWidget {
  const SobreScreen({super.key});

  /// Panel area in the 1672 x 941 artwork.
  static const panelArea = Rect.fromLTRB(960, 110, 1620, 880);

  /// Opens the screen with a ~300 ms fade in and out.
  static Route<void> route() {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, _, _) => const SobreScreen(),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  State<SobreScreen> createState() => _SobreScreenState();
}

class _SobreScreenState extends State<SobreScreen>
    with SingleTickerProviderStateMixin {
  static const _keyboardScrollStep = 80.0;

  final _assets = SobreAssetSet.load();
  final _scrollController = ScrollController();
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
    _assets.then((_) {
      if (mounted) _panelEntry.forward();
    });
  }

  @override
  void dispose() {
    _panelCurve.dispose();
    _panelEntry.dispose();
    _scrollController.dispose();
    // The menu keeps its own layers cached; only this screen's art goes.
    for (final path in SobreAssets.owned) {
      AssetImage(path).evict();
    }
    super.dispose();
  }

  void _back() => Navigator.of(context).maybePop();

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    _scrollController.animateTo(
      (position.pixels + delta).clamp(0, position.maxScrollExtent),
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (event is KeyDownEvent &&
        (key == LogicalKeyboardKey.escape ||
            key == LogicalKeyboardKey.backspace)) {
      _back();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _scrollBy(_keyboardScrollStep);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _scrollBy(-_keyboardScrollStep);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1A33),
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: FutureBuilder<SobreAssetSet>(
          future: _assets,
          builder: (context, snapshot) {
            final assets = snapshot.data;
            if (assets == null) return const SizedBox.expand();
            return Stack(
              children: [
                SobreBackground(assets: assets),
                SafeArea(child: _panelLayer(assets)),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Places the panel at the same relative spot as in the artwork. The UI
  /// is not cropped by [BoxFit.cover] like the background, so it stays
  /// whole on 4:3 tablets and ultra-wide phones alike.
  Widget _panelLayer(SobreAssetSet assets) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvas = MenuLayout.canvasSize;
        final area = SobreScreen.panelArea;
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
                  child: SobrePanel(
                    scale: scale,
                    assets: assets,
                    scrollController: _scrollController,
                    onBack: _back,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
