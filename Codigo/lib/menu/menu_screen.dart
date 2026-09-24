import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hub/hub_screen.dart';
import '../sobre/sobre_screen.dart';
import 'menu_assets.dart';
import 'menu_layout.dart';
import 'menu_pixel_text.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, this.onPlay, this.onExit});

  final VoidCallback? onPlay;
  final VoidCallback? onExit;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final _aboutFocus = FocusNode(debugLabel: 'menu-about');

  @override
  void dispose() {
    _aboutFocus.dispose();
    super.dispose();
  }

  void _play(BuildContext context) {
    final callback = widget.onPlay;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.of(context).pushReplacementNamed(HubScreen.routeName);
  }

  void _showHowToPlay(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Como jogar'),
        content: const Text(
          'Use W, A, S e D ou as setas para se movimentar pelo mapa. '
          'No celular, use o controle exibido na tela.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAbout(BuildContext context) async {
    await Navigator.of(context).push(SobreScreen.route());
    // Coming back from "Sobre" leaves the SOBRE item selected.
    if (mounted) _aboutFocus.requestFocus();
  }

  void _exit(BuildContext context) {
    final callback = widget.onExit;
    if (callback != null) {
      callback();
      return;
    }
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Feche esta aba para sair do jogo.')),
      );
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF071A2F),
      body: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: MenuLayout.canvasSize.width,
            height: MenuLayout.canvasSize.height,
            child: Stack(
              children: [
                for (final layer in MenuAssets.layers)
                  Positioned.fill(child: Image.asset(layer, fit: BoxFit.fill)),
                const Positioned(
                  left: 1043,
                  top: 222,
                  child: MenuPixelText('FIGHTCODEX', width: 560, height: 64),
                ),
                _MenuButton(
                  key: const Key('menu-play'),
                  bounds: MenuLayout.playButton,
                  semanticLabel: 'Jogar',
                  onTap: () => _play(context),
                ),
                _MenuButton(
                  key: const Key('menu-how-to-play'),
                  bounds: MenuLayout.howToPlayButton,
                  semanticLabel: 'Como jogar',
                  onTap: () => _showHowToPlay(context),
                ),
                _MenuButton(
                  key: const Key('menu-about'),
                  bounds: MenuLayout.aboutButton,
                  semanticLabel: 'Sobre',
                  focusNode: _aboutFocus,
                  onTap: () => _showAbout(context),
                ),
                _MenuButton(
                  key: const Key('menu-exit'),
                  bounds: MenuLayout.exitButton,
                  semanticLabel: 'Sair',
                  onTap: () => _exit(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuButton extends StatefulWidget {
  const _MenuButton({
    super.key,
    required this.bounds,
    required this.semanticLabel,
    required this.onTap,
    this.focusNode,
  });
  final Rect bounds;
  final String semanticLabel;
  final VoidCallback onTap;
  final FocusNode? focusNode;
  @override
  State<_MenuButton> createState() => _MenuButtonState();
}

class _MenuButtonState extends State<_MenuButton> {
  bool _hovered = false;
  bool _focused = false;
  @override
  Widget build(BuildContext context) {
    final highlighted = _hovered || _focused;
    final color = highlighted
        ? const Color(0xFF00E5F5)
        : const Color(0xFFF4F7FA);
    final label = widget.semanticLabel.toUpperCase();
    final width = switch (label) {
      'JOGAR' => 140.0,
      'COMO JOGAR' => 280.0,
      'SOBRE' => 140.0,
      _ => 112.0,
    };
    return Positioned.fromRect(
      rect: widget.bounds,
      child: Semantics(
        button: true,
        label: widget.semanticLabel,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            focusNode: widget.focusNode,
            onHover: (value) => setState(() => _hovered = value),
            onFocusChange: (value) => setState(() => _focused = value),
            mouseCursor: SystemMouseCursors.click,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            child: ExcludeSemantics(
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  if (highlighted)
                    Positioned(
                      left: 60,
                      child: MenuPixelText(
                        '>',
                        width: 28,
                        height: 32,
                        color: color,
                      ),
                    ),
                  Positioned(
                    left: 114,
                    child: MenuPixelText(
                      label,
                      width: width,
                      height: 32,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
