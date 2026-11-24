import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../shared/audio/ui_sounds.dart';
import '../shared/input/touch_controls.dart';
import '../shared/input/touch_input.dart';
import '../shared/loading/game_loading_cover.dart';
import '../shared/settings/game_settings.dart';
import '../shared/settings/held_keys.dart';
import '../sobre/sobre_assets.dart';
import 'settings_panel.dart';
import 'settings_widgets.dart';

/// Roda um jogo Flame com acesso às configurações
class GameSettingsHost extends StatefulWidget {
  const GameSettingsHost({
    super.key,
    required this.game,
    this.children = const [],
    this.loadingLabel,
    this.touchLayout = TouchLayout.platformer,
    this.touchHidden,
    this.onExitToHub,
  });

  final FlameGame game;

  final String? loadingLabel;

  final List<Widget> children;

  final TouchLayout touchLayout;
  final ValueListenable<bool>? touchHidden;

  final VoidCallback? onExitToHub;

  static const panelSize = Size(660, 770);
  static const maxPanelWidth = 860.0;

  @override
  State<GameSettingsHost> createState() => _GameSettingsHostState();
}

class _GameSettingsHostState extends State<GameSettingsHost> {
  final _gameFocus = FocusNode(debugLabel: 'game');
  bool _open = false;
  bool _wasPaused = false;
  late bool _loading = widget.loadingLabel != null;

  @override
  void dispose() {
    _gameFocus.dispose();
    super.dispose();
  }

  void _finishLoading() {
    setState(() => _loading = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _gameFocus.requestFocus();
    });
  }

  void _openSettings() {
    if (_open || _loading) return;
    final game = widget.game;
    if (game is HeldKeysOwner) (game as HeldKeysOwner).releaseHeldKeys();
    TouchInput.instance.releaseAll();
    _wasPaused = game.paused;
    if (!_wasPaused) game.pauseEngine();
    UiSounds.instance.play(UiSound.open);
    setState(() => _open = true);
  }

  void _closeSettings() {
    if (!_open) return;
    if (!_wasPaused) widget.game.resumeEngine();
    UiSounds.instance.play(UiSound.close);
    setState(() => _open = false);
    // Só depois do rebuild: até lá o ExcludeFocus ainda bloqueia o jogo e
    // o pedido de foco seria ignorado, deixando WASD sem destino.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _gameFocus.requestFocus();
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_loading) return KeyEventResult.handled;
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _open ? _closeSettings() : _openSettings();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.loadingLabel;
    final host = _host();
    if (label == null) return host;
    return GameLoadingCover(
      game: widget.game,
      label: label,
      onFinished: _finishLoading,
      child: host,
    );
  }

  Widget _host() {
    return Focus(
      onKeyEvent: _onKey,
      skipTraversal: true,
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeFocus(
              excluding: _open || _loading,
              child: GameWidget(game: widget.game, focusNode: _gameFocus),
            ),
          ),
          if (!_open && !_loading)
            Positioned.fill(
              child: TouchControls(
                game: widget.game,
                layout: widget.touchLayout,
                hidden: widget.touchHidden,
              ),
            ),
          ...widget.children,
          if (!_open && !_loading)
            Positioned(
              top: 12,
              right: 12,
              child: SafeArea(child: _GearButton(onTap: _openSettings)),
            ),
          if (_open) ...[
            Positioned.fill(
              child: GestureDetector(
                onTap: _closeSettings,
                child: const ColoredBox(color: SettingsColors.dim),
              ),
            ),
            Positioned.fill(child: SafeArea(child: _panel())),
          ],
        ],
      ),
    );
  }

  /// Painel centralizado, na mesma proporção que tem no menu.
  Widget _panel() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const size = GameSettingsHost.panelSize;
        // 92% da altura da tela, sem passar de 96% da largura.
        final scale = math.min(
          constraints.maxHeight * 0.92 / size.height,
          constraints.maxWidth * 0.96 / size.width,
        );
        final width = (constraints.maxWidth * 0.96 / scale).clamp(
          size.width,
          GameSettingsHost.maxPanelWidth,
        );
        return Center(
          child: SizedBox(
            width: width * scale,
            height: size.height * scale,
            child: SettingsPanel(
              scale: scale,
              onBack: _closeSettings,
              onExitToHub: widget.onExitToHub,
            ),
          ),
        );
      },
    );
  }
}

class _GearButton extends StatelessWidget {
  const _GearButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: GameSettings.instance.touchControlsVisible ? 'Configurações' : 'Configurações (Esc)',
      child: PixelButton(
        key: const Key('settings-open'),
        label: 'Configurações',
        tapSound: null,
        onTap: onTap,
        builder: (context, highlighted) => SizedBox.square(
          dimension: 48,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PixelNineSlice(
                image: highlighted
                    ? SobreAssets.avatarFrameSelected
                    : SobreAssets.avatarFrame,
                centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
                spriteScale: 0.5,
                fill: SettingsColors.capFill,
              ),
              Center(
                child: PixelGearIcon(
                  size: 24,
                  color: highlighted
                      ? SettingsColors.accent
                      : SettingsColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
