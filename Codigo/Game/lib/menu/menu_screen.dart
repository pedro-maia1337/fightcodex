import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings/settings_screen.dart';
import '../shared/audio/menu_music.dart';
import '../shared/audio/ui_sounds.dart';
import '../shared/settings/game_settings.dart';
import '../shared/settings/key_labels.dart';
import '../sobre/sobre_screen.dart';
import 'character_select_screen.dart';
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
  final _settingsFocus = FocusNode(debugLabel: 'menu-settings');

  @override
  void initState() {
    super.initState();
    unawaited(MenuMusic.instance.start());
  }

  @override
  void dispose() {
    _aboutFocus.dispose();
    _settingsFocus.dispose();
    super.dispose();
  }

  void _play(BuildContext context) {
    final callback = widget.onPlay;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.of(context).pushNamed(CharacterSelectScreen.routeName);
  }

  void _showHowToPlay(BuildContext context) {
    final settings = GameSettings.instance;
    String keys(GameAction action) => keysLabel(settings.keysFor(action));
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Como jogar'),
        content: Text(
          settings.touchControlsVisible
              ? 'Use o direcional virtual na esquerda para andar pelo campus e nas batalhas.\n'
                'Use os botões na direita para pular, dar dash, atacar e interagir com professores e colegas.\n'
                'Toque em MOCHILA e CELULAR para gerenciar itens e na engrenagem para abrir as Configurações.'
              : 'Mover: ${keys(GameAction.moveUp)}, ${keys(GameAction.moveLeft)}, '
                '${keys(GameAction.moveDown)} e ${keys(GameAction.moveRight)}. '
                'Pular: ${keys(GameAction.jump)}. '
                'Dash: ${keys(GameAction.dash)}. '
                'Ataque: ${keys(GameAction.attack)}. '
                'Interagir: ${keys(GameAction.interact)}.\n'
                'Troque as teclas em Configurações (Esc durante o jogo). '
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

  Future<void> _showSettings(BuildContext context) async {
    await Navigator.of(context).push(SettingsScreen.route());
    if (mounted) _settingsFocus.requestFocus();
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
                  key: const Key('menu-settings'),
                  bounds: MenuLayout.settingsButton,
                  semanticLabel: 'Configurações',
                  focusNode: _settingsFocus,
                  // A tela de configurações toca o próprio som de abrir.
                  tapSound: null,
                  onTap: () => _showSettings(context),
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
    this.tapSound = UiSound.select,
  });
  final Rect bounds;
  final String semanticLabel;
  final VoidCallback onTap;
  final FocusNode? focusNode;
  final UiSound? tapSound;
  @override
  State<_MenuButton> createState() => _MenuButtonState();
}

class _MenuButtonState extends State<_MenuButton> {
  bool _hovered = false;
  bool _focused = false;

  void _tap() {
    final sound = widget.tapSound;
    if (sound != null) UiSounds.instance.play(sound);
    widget.onTap();
  }

  void _highlight({bool? hovered, bool? focused}) {
    final before = _hovered || _focused;
    setState(() {
      _hovered = hovered ?? _hovered;
      _focused = focused ?? _focused;
    });
    if (!before && (_hovered || _focused)) UiSounds.instance.play(UiSound.move);
  }

  @override
  Widget build(BuildContext context) {
    final highlighted = _hovered || _focused;
    final color = highlighted
        ? const Color(0xFF00E5F5)
        : const Color(0xFFF4F7FA);
    final label = widget.semanticLabel.toUpperCase();
    // PressStart2P is monospaced: 28 px per character at this size.
    final width = label.length * 28.0;
    return Positioned.fromRect(
      rect: widget.bounds,
      child: Semantics(
        button: true,
        label: widget.semanticLabel,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _tap,
            focusNode: widget.focusNode,
            onHover: (value) => _highlight(hovered: value),
            onFocusChange: (value) => _highlight(focused: value),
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
