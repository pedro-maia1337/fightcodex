import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hub/hub_screen.dart';
import 'menu_assets.dart';
import 'menu_layout.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key, this.onPlay, this.onExit});

  final VoidCallback? onPlay;
  final VoidCallback? onExit;

  void _play(BuildContext context) {
    final callback = onPlay;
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

  void _exit(BuildContext context) {
    final callback = onExit;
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
                  Positioned.fill(
                    child: Image.asset(layer, fit: BoxFit.fill),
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

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    super.key,
    required this.bounds,
    required this.semanticLabel,
    required this.onTap,
  });

  final Rect bounds;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned.fromRect(
      rect: bounds,
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: Material(
          color: Colors.transparent,
          child: InkWell(onTap: onTap),
        ),
      ),
    );
  }
}
