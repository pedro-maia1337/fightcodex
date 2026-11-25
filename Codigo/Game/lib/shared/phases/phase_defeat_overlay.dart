// Janela de derrota: aparece depois do cartão "DERROTA" e deixa o jogador
// escolher entre recomeçar a fase e voltar ao hub. Segue o visual da tela de
// fase concluída (`PhaseCompleteOverlay`).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../settings/settings_widgets.dart';
import '../../sobre/sobre_assets.dart';
import '../audio/ui_sounds.dart';
import '../input/touch_input.dart';
import '../settings/game_settings.dart';
import '../settings/key_labels.dart';
import 'phase_game.dart';

class PhaseDefeatOverlay extends StatefulWidget {
  const PhaseDefeatOverlay({super.key, required this.game});

  final PhaseGame game;

  @override
  State<PhaseDefeatOverlay> createState() => _PhaseDefeatOverlayState();
}

enum _Opcao { recomecar, hub }

class _PhaseDefeatOverlayState extends State<PhaseDefeatOverlay> {
  bool _visivel = false;
  _Opcao _selecionada = _Opcao.recomecar;

  PhaseGame get _game => widget.game;

  @override
  void initState() {
    super.initState();
    _game.derrotaPendente.addListener(_atualizar);
    _atualizar();
  }

  @override
  void dispose() {
    _game.derrotaPendente.removeListener(_atualizar);
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  void _atualizar() {
    final visivel = _game.derrotaPendente.value;
    if (visivel == _visivel || !mounted) return;
    setState(() {
      _visivel = visivel;
      _selecionada = _Opcao.recomecar;
    });
    if (visivel) {
      UiSounds.instance.play(UiSound.open);
      // O jogador fica parado enquanto escolhe; a fase destrava ao recomeçar.
      _game.activePlayer?.controlsLocked = true;
      TouchInput.instance.releaseAll();
      HardwareKeyboard.instance.addHandler(_onKey);
    } else {
      HardwareKeyboard.instance.removeHandler(_onKey);
    }
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || _game.paused) return false;
    final settings = GameSettings.instance;
    final key = event.logicalKey;
    final anterior = settings.matches(GameAction.moveUp, key) || settings.matches(GameAction.moveLeft, key);
    final proxima = settings.matches(GameAction.moveDown, key) || settings.matches(GameAction.moveRight, key);
    if (anterior || proxima) {
      _selecionar(_selecionada == _Opcao.recomecar ? _Opcao.hub : _Opcao.recomecar);
      return true;
    }
    final confirma = settings.matches(GameAction.interact, key) ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space;
    if (!confirma) return false;
    _escolher(_selecionada);
    return true;
  }

  void _selecionar(_Opcao opcao, {bool som = true}) {
    if (opcao == _selecionada) return;
    if (som) UiSounds.instance.play(UiSound.move);
    setState(() => _selecionada = opcao);
  }

  void _escolher(_Opcao opcao) {
    HardwareKeyboard.instance.removeHandler(_onKey);
    UiSounds.instance.play(UiSound.confirm);
    switch (opcao) {
      case _Opcao.recomecar:
        _game.activePlayer?.controlsLocked = false;
        _game.recomecarFase();
      case _Opcao.hub:
        _game.sairAposDerrota();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_visivel) return const SizedBox.shrink();
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: SettingsColors.dim)),
        Positioned.fill(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final s = math.min(box.maxWidth / 1280, box.maxHeight / 720).clamp(0.45, 1.4);
                return Center(child: FittedBox(fit: BoxFit.scaleDown, child: _painel(s)));
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _painel(double s) {
    final settings = GameSettings.instance;
    double f(double size, double min) => math.max(size * s, min);
    final dica = settings.touchControlsVisible
        ? 'TOQUE EM UMA OPÇÃO'
        : '${keysLabel(settings.keysFor(GameAction.moveUp))} / '
            '${keysLabel(settings.keysFor(GameAction.moveDown))} ESCOLHE · '
            '${keysLabel(settings.keysFor(GameAction.interact))} CONFIRMA';
    return SizedBox(
      key: const Key('phase-defeat'),
      width: 620 * s,
      child: Stack(
        children: [
          Positioned.fill(
            child: PixelNineSlice(
              image: SobreAssets.panel,
              centerSlice: const Rect.fromLTWH(32, 32, 128, 128),
              spriteScale: 2 * s,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(48 * s, 48 * s, 48 * s, 36 * s),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('VOCÊ FOI DERROTADO', style: pixelText(f(30, 16), const Color(0xFFE5484D))),
                ),
                SizedBox(height: 14 * s),
                Text(
                  _game.definition.title.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: pixelText(f(16, 10), SettingsColors.text),
                ),
                SizedBox(height: 14 * s),
                Text(
                  'MORTES: ${_game.mortes}',
                  key: const Key('phase-defeat-deaths'),
                  style: pixelText(f(14, 9), SettingsColors.muted),
                ),
                SizedBox(height: 28 * s),
                _botao(
                  key: const Key('phase-defeat-retry'),
                  opcao: _Opcao.recomecar,
                  label: 'Recomeçar a fase',
                  texto: 'RECOMEÇAR A FASE',
                  s: s,
                ),
                SizedBox(height: 6 * s),
                _botao(
                  key: const Key('phase-defeat-hub'),
                  opcao: _Opcao.hub,
                  label: 'Voltar ao hub',
                  texto: 'VOLTAR AO HUB',
                  s: s,
                ),
                SizedBox(height: 10 * s),
                Text(
                  dica,
                  textAlign: TextAlign.center,
                  style: pixelText(f(10, 8), SettingsColors.muted, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _botao({
    required Key key,
    required _Opcao opcao,
    required String label,
    required String texto,
    required double s,
  }) {
    final destaque = _selecionada == opcao;
    final tamanho = math.max(18 * s, 11.0);
    return MouseRegion(
      // O PixelButton já toca o som de destaque ao passar o mouse.
      onEnter: (_) => _selecionar(opcao, som: false),
      child: PixelButton(
        key: key,
        label: label,
        selected: destaque,
        tapSound: null,
        onTap: () => _escolher(opcao),
        builder: (context, _) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 10 * s),
            child: Text(
              destaque ? '> $texto' : texto,
              style: pixelText(tamanho, destaque ? SettingsColors.accent : SettingsColors.text),
            ),
          ),
        ),
      ),
    );
  }
}
