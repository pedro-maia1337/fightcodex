// Tela de fase concluída, mostrada depois das animações de vitória.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../settings/settings_widgets.dart';
import '../../sobre/sobre_assets.dart';
import '../audio/ui_sounds.dart';
import '../database/progresso_repository.dart';
import '../hud/coin_icon.dart';
import '../input/touch_controls.dart';
import '../settings/game_settings.dart';
import '../settings/key_labels.dart';
import 'phase_game.dart';

const Duration kPhaseCompleteDelay = Duration(milliseconds: 3500);

class PhaseCompleteOverlay extends StatefulWidget {
  const PhaseCompleteOverlay({super.key, required this.game, this.delay = kPhaseCompleteDelay});

  final PhaseGame game;
  final Duration delay;

  @override
  State<PhaseCompleteOverlay> createState() => _PhaseCompleteOverlayState();
}

class _PhaseCompleteOverlayState extends State<PhaseCompleteOverlay> {
  Timer? _espera;
  bool _tempoPassou = false;
  bool _visivel = false;

  PhaseGame get _game => widget.game;

  @override
  void initState() {
    super.initState();
    _game.resultado.addListener(_onResultado);
    _game.unlockedAchievement.addListener(_atualizar);
    _onResultado();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _game.resultado.removeListener(_onResultado);
    _game.unlockedAchievement.removeListener(_atualizar);
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  void _onResultado() {
    if (_game.resultado.value == null || _espera != null) return;
    _espera = Timer(widget.delay, () {
      _tempoPassou = true;
      _atualizar();
    });
  }

  void _atualizar() {
    final visivel = _tempoPassou && _game.resultado.value != null && _game.unlockedAchievement.value == null;
    if (visivel == _visivel || !mounted) return;
    setState(() => _visivel = visivel);
    if (visivel) {
      UiSounds.instance.play(UiSound.open);
      _game.aguardandoSaida.value = true;
      HardwareKeyboard.instance.addHandler(_onKey);
    }
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || _game.paused) return false;
    final key = event.logicalKey;
    final confirma = GameSettings.instance.matches(GameAction.interact, key) ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space;
    if (!confirma) return false;
    _voltar();
    return true;
  }

  void _voltar() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    UiSounds.instance.play(UiSound.confirm);
    _game.handleInteract();
  }

  @override
  Widget build(BuildContext context) {
    final resultado = _game.resultado.value;
    if (!_visivel || resultado == null) return const SizedBox.shrink();
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: SettingsColors.dim)),
        Positioned.fill(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final s = math.min(box.maxWidth / 1280, box.maxHeight / 720).clamp(0.45, 1.4);
                return Center(child: FittedBox(fit: BoxFit.scaleDown, child: _painel(resultado, s)));
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _painel(ResultadoFase resultado, double s) {
    final settings = GameSettings.instance;
    final key = settings.touchControlsVisible
        ? touchLabel(GameAction.interact)
        : keysLabel(settings.keysFor(GameAction.interact));
    double f(double size, double min) => math.max(size * s, min);
    return SizedBox(
      key: const Key('phase-complete'),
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
                  child: Text('FASE CONCLUÍDA', style: pixelText(f(30, 16), SettingsColors.accent)),
                ),
                SizedBox(height: 14 * s),
                Text(
                  _game.definition.title.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: pixelText(f(16, 10), SettingsColors.text),
                ),
                SizedBox(height: 26 * s),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PixelCoinIcon(size: 30 * s),
                    SizedBox(width: 14 * s),
                    Text(
                      resultado.primeiraVez ? '+${resultado.moedas} MOEDAS' : 'SEM MOEDAS',
                      key: const Key('phase-complete-coins'),
                      style: pixelText(f(18, 11), resultado.primeiraVez ? const Color(0xFFF2C230) : SettingsColors.muted),
                    ),
                  ],
                ),
                if (!resultado.primeiraVez) ...[
                  SizedBox(height: 8 * s),
                  Text(
                    'AS MOEDAS VÊM SÓ NA PRIMEIRA VITÓRIA.',
                    textAlign: TextAlign.center,
                    style: pixelText(f(10, 8), SettingsColors.muted, height: 1.5),
                  ),
                ],
                SizedBox(height: 14 * s),
                Text(
                  'MORTES: ${resultado.mortes}',
                  key: const Key('phase-complete-deaths'),
                  style: pixelText(f(14, 9), SettingsColors.text),
                ),
                if (resultado.areaLiberada case final area?) ...[
                  SizedBox(height: 20 * s),
                  Container(
                    key: const Key('phase-complete-area'),
                    padding: EdgeInsets.symmetric(horizontal: 16 * s, vertical: 12 * s),
                    decoration: BoxDecoration(
                      color: const Color(0x99000000),
                      border: Border.all(color: const Color(0xFFF2C230), width: 2),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'A NÉVOA SE DISSIPA NO HUB!',
                          textAlign: TextAlign.center,
                          style: pixelText(f(11, 8), SettingsColors.text, height: 1.4),
                        ),
                        SizedBox(height: 8 * s),
                        Text(
                          'NOVA ÁREA: ${area.toUpperCase()}',
                          textAlign: TextAlign.center,
                          style: pixelText(f(13, 9), const Color(0xFFFFE27A), height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: 28 * s),
                PixelButton(
                  key: const Key('phase-complete-hub'),
                  label: 'Voltar ao hub',
                  tapSound: null,
                  onTap: _voltar,
                  builder: (context, highlighted) => ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 10 * s),
                      child: Text(
                        highlighted ? '> VOLTAR AO HUB' : 'VOLTAR AO HUB',
                        style: pixelText(f(18, 11), highlighted ? SettingsColors.accent : SettingsColors.text),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 10 * s),
                Text(
                  GameSettings.instance.touchControlsVisible ? 'TOQUE PARA VOLTAR AO HUB' : 'APERTE $key OU CLIQUE',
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
}
