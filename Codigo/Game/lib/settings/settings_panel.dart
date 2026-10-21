import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../shared/audio/ui_sounds.dart';
import '../shared/settings/game_settings.dart';
import '../shared/settings/key_labels.dart';
import '../sobre/sobre_assets.dart';
import 'settings_widgets.dart';

enum _Tab { audio, controls, touch }

/// Painel de configurações
class SettingsPanel extends StatefulWidget {
  const SettingsPanel({
    super.key,
    required this.scale,
    required this.onBack,
    this.settings,
  });

  final double scale;
  final VoidCallback onBack;
  final GameSettings? settings;

  @override
  State<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<SettingsPanel> {
  late final GameSettings _settings = widget.settings ?? GameSettings.instance;
  final _scrollController = ScrollController();
  final _captureFocus = FocusNode(debugLabel: 'settings-capture');
  final _firstTabFocus = FocusNode(debugLabel: 'settings-tab-audio');
  final Map<(GameAction, int), FocusNode> _keyFocus = {};

  _Tab _tab = _Tab.audio;
  (GameAction, int)? _capture;
  String? _status;
  bool _statusWarning = false;
  bool _canScrollUp = false;
  bool _canScrollDown = false;

  double get _s => widget.scale;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChanged);
    // Foco explícito, e não autofocus: dentro do jogo o escopo de foco
    // ainda lembra o GameWidget, e o autofocus seria ignorado.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _firstTabFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    _scrollController.dispose();
    _captureFocus.dispose();
    _firstTabFocus.dispose();
    for (final node in _keyFocus.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  FocusNode _focusFor(GameAction action, int slot) => _keyFocus.putIfAbsent((
    action,
    slot,
  ), () => FocusNode(debugLabel: 'settings-key-${action.name}-$slot'));

  void _selectTab(_Tab tab) {
    if (_tab == tab && _capture == null) return;
    setState(() {
      _tab = tab;
      _capture = null;
      _status = null;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _changeVolume(VolumeChannel channel, double value) {
    final before = _settings.volume(channel);
    _settings.setVolume(channel, value);
    // O tique já sai no volume novo de efeitos: serve de prévia.
    if (_settings.volume(channel) != before) {
      UiSounds.instance.play(UiSound.tick);
    }
  }

  void _startCapture(GameAction action, int slot) {
    setState(() {
      _capture = (action, slot);
      _status = null;
    });
    _captureFocus.requestFocus();
  }

  void _endCapture({String? message, bool warning = false}) {
    final capture = _capture;
    setState(() {
      _capture = null;
      _status = message;
      _statusWarning = warning;
    });
    if (capture != null) _focusFor(capture.$1, capture.$2).requestFocus();
  }

  KeyEventResult _onCaptureKey(FocusNode node, KeyEvent event) {
    final capture = _capture;
    if (capture == null) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    final (action, slot) = capture;
    final key = event.logicalKey;
    final sounds = UiSounds.instance;
    if (key == LogicalKeyboardKey.escape) {
      sounds.play(UiSound.tick);
      _endCapture();
    } else if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      final cleared = _settings.clear(action, slot);
      sounds.play(cleared ? UiSound.select : UiSound.error);
      _endCapture(
        message: cleared ? null : '${action.label} PRECISA DE UMA TECLA',
        warning: !cleared,
      );
    } else {
      final result = _settings.bind(action, slot, key);
      sounds.play(result is BindRejected ? UiSound.error : UiSound.confirm);
      _endCapture(
        message: switch (result) {
          BindDone() => null,
          BindSwapped(:final other) =>
            '${keyLabel(key)} SAIU DE ${other.label}',
          BindRejected(:final other) =>
            '${keyLabel(key)} É A ÚNICA TECLA DE ${other.label}',
        },
        warning: result is BindRejected,
      );
    }
    return KeyEventResult.handled;
  }

  void _restoreDefaults() {
    switch (_tab) {
      case _Tab.audio:
        _settings.resetAudio();
      case _Tab.controls:
        _settings.resetControls();
      case _Tab.touch:
        _settings.resetTouch();
    }
    UiSounds.instance.play(UiSound.confirm);
    _endCapture(message: 'PADRÃO RESTAURADO');
  }

  bool _updateArrows(ScrollMetrics metrics) {
    final up = metrics.extentBefore > 0.5;
    final down = metrics.extentAfter > 0.5;
    if (up != _canScrollUp || down != _canScrollDown) {
      setState(() {
        _canScrollUp = up;
        _canScrollDown = down;
      });
    }
    return false;
  }

  double _font(double size, double min) => math.max(min, size * _s);

  Widget _sprite(String path, double width, double height) {
    return Image.asset(
      path,
      width: width * _s,
      height: height * _s,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Focus(
      focusNode: _captureFocus,
      skipTraversal: true,
      onKeyEvent: _onCaptureKey,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: PixelNineSlice(
              image: SobreAssets.panel,
              centerSlice: const Rect.fromLTWH(32, 32, 128, 128),
              spriteScale: 2 * s,
            ),
          ),
          for (final bottom in [false, true])
            Positioned(
              left: 0,
              right: 0,
              top: bottom ? null : -12 * s,
              bottom: bottom ? -12 * s : null,
              child: Center(
                child: Transform.flip(
                  flipY: bottom,
                  child: _sprite(SobreAssets.panelOrnament, 64, 64),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(52 * s, 60 * s, 52 * s, 34 * s),
            child: Column(
              children: [
                Semantics(
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'CONFIGURAÇÕES',
                      style: pixelText(_font(36, 16), SettingsColors.text),
                    ),
                  ),
                ),
                SizedBox(height: 18 * s),
                _tabs(),
                SizedBox(height: 10 * s),
                _sprite(SobreAssets.divider, 512, 30),
                SizedBox(height: 10 * s),
                Expanded(child: _scrollArea()),
                SizedBox(height: 10 * s),
                _statusLine(),
                SizedBox(height: 10 * s),
                _bottomRow(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    final s = _s;
    Widget tab(_Tab tab, String label, Key key, {FocusNode? focusNode}) {
      final selected = _tab == tab;
      return PixelButton(
        key: key,
        label: label,
        selected: selected,
        focusNode: focusNode,
        tapSound: UiSound.tab,
        onTap: () => _selectTab(tab),
        builder: (context, highlighted) {
          final color = selected || highlighted
              ? SettingsColors.accent
              : SettingsColors.muted;
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14 * s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    highlighted ? '> $label' : label,
                    style: pixelText(_font(18, 11), color),
                  ),
                  SizedBox(height: 8 * s),
                  // Barra de pixel sob a aba ativa.
                  Container(
                    width: (label.length + 2) * _font(18, 11),
                    height: math.max(3, 4 * s),
                    color: selected
                        ? SettingsColors.accent
                        : Colors.transparent,
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          tab(
            _Tab.audio,
            'ÁUDIO',
            const Key('settings-tab-audio'),
            focusNode: _firstTabFocus,
          ),
          SizedBox(width: 24 * _s),
          tab(_Tab.controls, 'CONTROLES', const Key('settings-tab-controls')),
          SizedBox(width: 24 * _s),
          tab(_Tab.touch, 'TOQUE', const Key('settings-tab-touch')),
        ],
      ),
    );
  }

  Widget _scrollArea() {
    final s = _s;
    final arrowSize = math.max(24 * s, 16.0);
    Widget arrow(String path) => IgnorePointer(
      child: Image.asset(
        path,
        width: arrowSize,
        height: arrowSize,
        filterQuality: FilterQuality.none,
      ),
    );
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _updateArrows(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _updateArrows(n.metrics),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false),
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: EdgeInsets.symmetric(horizontal: 4 * s),
                  child: switch (_tab) {
                    _Tab.audio => _audioTab(),
                    _Tab.controls => _controlsTab(),
                    _Tab.touch => _touchTab(),
                  },
                ),
              ),
            ),
            if (_canScrollUp)
              Positioned(
                top: 0,
                right: -arrowSize,
                child: arrow(SobreAssets.arrowUp),
              ),
            if (_canScrollDown)
              Positioned(
                bottom: 0,
                right: -arrowSize,
                child: arrow(SobreAssets.arrowDown),
              ),
          ],
        ),
      ),
    );
  }

  Widget _audioTab() {
    final s = _s;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 10 * s),
        for (final channel in VolumeChannel.values) ...[
          _VolumeRow(
            key: Key('settings-volume-${channel.name}'),
            scale: s,
            channel: channel,
            value: _settings.volume(channel),
            onChanged: (value) => _changeVolume(channel, value),
            onStep: (steps) => _changeVolume(
              channel,
              _settings.volume(channel) + steps * GameSettings.volumeStep,
            ),
          ),
          SizedBox(height: 22 * s),
        ],
        Text(
          'MÚSICA E EFEITOS SEGUEM O VOLUME GERAL.',
          style: pixelText(_font(10, 8), SettingsColors.muted, height: 1.7),
        ),
      ],
    );
  }

  Widget _controlsTab() {
    final s = _s;
    final small = pixelText(_font(10, 8), SettingsColors.muted, height: 1.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox(
              width: 190 * s,
              child: Text('AÇÃO', style: small),
            ),
            Expanded(
              child: Center(child: Text('TECLA 1', style: small)),
            ),
            SizedBox(width: 14 * s),
            Expanded(
              child: Center(child: Text('TECLA 2', style: small)),
            ),
          ],
        ),
        SizedBox(height: 10 * s),
        for (final action in GameAction.values) ...[
          _actionRow(action),
          SizedBox(height: 10 * s),
        ],
        SizedBox(height: 4 * s),
        Text('CIMA TAMBÉM PULA NAS FASES.', style: small),
      ],
    );
  }

  Widget _touchTab() {
    final s = _s;
    final small = pixelText(_font(10, 8), SettingsColors.muted, height: 1.6);
    final required = _settings.touchRequired;
    final enabled = _settings.touchControlsVisible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 10 * s),
        _optionRow('MOSTRAR', [
          if (required)
            _OptionCap(
              key: const Key('settings-touch-always'),
              scale: s,
              semantics: 'Controle na tela: sempre',
              text: 'SEMPRE',
              selected: true,
            )
          else ...[
            _OptionCap(
              key: const Key('settings-touch-on'),
              scale: s,
              semantics: 'Mostrar controle na tela',
              text: 'SIM',
              selected: enabled,
              onTap: () => _settings.setTouchEnabled(true),
            ),
            _OptionCap(
              key: const Key('settings-touch-off'),
              scale: s,
              semantics: 'Esconder controle na tela',
              text: 'NÃO',
              selected: !enabled,
              onTap: () => _settings.setTouchEnabled(false),
            ),
          ],
        ]),
        SizedBox(height: 10 * s),
        _optionRow('MOVIMENTO', [
          for (final style in TouchMoveStyle.values)
            _OptionCap(
              key: Key('settings-touch-style-${style.name}'),
              scale: s,
              semantics: 'Movimento: ${style.label}',
              text: style.label,
              selected: _settings.touchStyle == style,
              onTap: () => _settings.setTouchStyle(style),
            ),
        ]),
        SizedBox(height: 14 * s),
        Text(
          required
              ? 'NO CELULAR O CONTROLE NA TELA É OBRIGATÓRIO.'
              : 'NO COMPUTADOR O CONTROLE NA TELA É OPCIONAL.',
          style: small,
        ),
        SizedBox(height: 8 * s),
        Text(
          '← → ANDA SEMPRE NA MESMA VELOCIDADE. NO CÍRCULO, '
          'QUANTO MAIS INCLINADO, MAIS RÁPIDO.',
          style: small,
        ),
        SizedBox(height: 8 * s),
        Text('NO HUB O MOVIMENTO É SEMPRE PELO CÍRCULO.', style: small),
      ],
    );
  }

  Widget _optionRow(String label, List<Widget> options) {
    final s = _s;
    return SizedBox(
      height: math.max(48 * s, 32.0),
      child: Row(
        children: [
          SizedBox(
            width: 190 * s,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                style: pixelText(_font(13, 9), SettingsColors.text),
              ),
            ),
          ),
          for (var i = 0; i < GameSettings.slotsPerAction; i++) ...[
            if (i > 0) SizedBox(width: 14 * s),
            Expanded(child: i < options.length ? options[i] : const SizedBox()),
          ],
        ],
      ),
    );
  }

  Widget _actionRow(GameAction action) {
    final s = _s;
    final keys = _settings.keysFor(action);
    final rowHeight = math.max(48 * s, 32.0);
    final active = _capture?.$1 == action;
    return SizedBox(
      height: rowHeight,
      child: Row(
        children: [
          SizedBox(
            width: 190 * s,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                action.label,
                style: pixelText(
                  _font(13, 9),
                  active ? SettingsColors.accent : SettingsColors.text,
                ),
              ),
            ),
          ),
          for (var slot = 0; slot < GameSettings.slotsPerAction; slot++) ...[
            if (slot > 0) SizedBox(width: 14 * s),
            Expanded(
              child: _KeyCap(
                key: Key('settings-key-${action.name}-$slot'),
                scale: s,
                actionLabel: action.label,
                keyName: keyLabel(keys[slot]),
                empty: keys[slot] == null,
                capturing: _capture == (action, slot),
                focusNode: _focusFor(action, slot),
                onTap: () => _startCapture(action, slot),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusLine() {
    final capture = _capture;
    final String text;
    var color = SettingsColors.muted;
    if (capture != null) {
      text =
          'APERTE A TECLA PARA ${capture.$1.label}. '
          'ESC CANCELA, BACKSPACE LIMPA.';
      color = SettingsColors.accent;
    } else if (_status != null) {
      text = _status!;
      color = _statusWarning ? SettingsColors.warning : SettingsColors.accent;
    } else {
      text = switch (_tab) {
        _Tab.audio => '← → AJUSTAM O VOLUME SELECIONADO.',
        _Tab.controls => 'ESCOLHA UMA TECLA E APERTE A NOVA.',
        _Tab.touch => 'CONTROLE NA TELA PARA JOGAR POR TOQUE.',
      };
    }
    return SizedBox(
      height: math.max(30 * _s, 22),
      width: double.infinity,
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          key: const Key('settings-status'),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: pixelText(_font(10, 8), color, height: 1.5),
        ),
      ),
    );
  }

  Widget _bottomRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _textButton(
          key: const Key('settings-reset'),
          label: 'PADRÃO',
          semantics: 'Restaurar padrão',
          onTap: _restoreDefaults,
        ),
        // O som de fechar sai de quem fecha o painel (também pelo Esc).
        _textButton(
          key: const Key('settings-back'),
          label: 'VOLTAR',
          semantics: 'Voltar',
          onTap: widget.onBack,
          primary: true,
        ),
      ],
    );
  }

  /// Botão de texto pixel com o ">" dos itens do menu ao ficar em destaque.
  Widget _textButton({
    required Key key,
    required String label,
    required String semantics,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    final s = _s;
    final font = _font(16, 11);
    return PixelButton(
      key: key,
      label: semantics,
      tapSound: null,
      onTap: onTap,
      builder: (context, highlighted) {
        final color = highlighted
            ? SettingsColors.accent
            : (primary ? SettingsColors.text : SettingsColors.muted);
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8 * s),
            child: Center(
              widthFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Espaço do ">" sempre reservado: o texto não pula.
                  SizedBox(
                    width: font * 2,
                    child: Text(
                      highlighted ? '>' : '',
                      style: pixelText(font, color),
                    ),
                  ),
                  Text(label, style: pixelText(font, color)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Uma linha de volume: nome, ◀, blocos, ▶ e a porcentagem. Com foco, as
/// setas ← e → mudam o valor.
class _VolumeRow extends StatefulWidget {
  const _VolumeRow({
    super.key,
    required this.scale,
    required this.channel,
    required this.value,
    required this.onChanged,
    required this.onStep,
  });

  final double scale;
  final VolumeChannel channel;
  final double value;
  final ValueChanged<double> onChanged;

  /// Sobe ou desce [GameSettings.volumeStep] a partir do valor salvo, e
  /// não de [value], que pode estar um quadro atrasado.
  final ValueChanged<int> onStep;

  @override
  State<_VolumeRow> createState() => _VolumeRowState();
}

class _VolumeRowState extends State<_VolumeRow> {
  bool _hovered = false;
  bool _focused = false;

  void _step(int steps) => widget.onStep(steps);

  void _highlight({bool? hovered, bool? focused}) {
    final before = _hovered || _focused;
    setState(() {
      _hovered = hovered ?? _hovered;
      _focused = focused ?? _focused;
    });
    if (!before && (_hovered || _focused)) UiSounds.instance.play(UiSound.move);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      _step(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _step(1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scale;
    final highlighted = _hovered || _focused;
    final percent = (widget.value * 100).round();
    final font = math.max(13 * s, 9.0);
    final color = highlighted ? SettingsColors.accent : SettingsColors.text;
    final height = math.max(44 * s, 32.0);

    Widget arrow(String glyph, int steps, String name) => GestureDetector(
      key: Key('settings-volume-${widget.channel.name}-$name'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _step(steps),
      child: SizedBox(
        width: math.max(36 * s, 28),
        height: height,
        child: Center(child: Text(glyph, style: pixelText(font, color))),
      ),
    );

    return Semantics(
      slider: true,
      label: widget.channel.label,
      value: '$percent%',
      increasedValue: '${math.min(percent + 10, 100)}%',
      decreasedValue: '${math.max(percent - 10, 0)}%',
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: MouseRegion(
        onEnter: (_) => _highlight(hovered: true),
        onExit: (_) => _highlight(hovered: false),
        child: Focus(
          onKeyEvent: _onKey,
          onFocusChange: (value) => _highlight(focused: value),
          child: ExcludeSemantics(
            child: SizedBox(
              height: height,
              child: Row(
                children: [
                  SizedBox(
                    width: 150 * s,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        highlighted
                            ? '> ${widget.channel.label}'
                            : widget.channel.label,
                        style: pixelText(font, color),
                      ),
                    ),
                  ),
                  arrow('◀', -1, 'down'),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: height * 0.22),
                      child: PixelVolumeBar(
                        value: widget.value,
                        highlighted: highlighted,
                        onChanged: widget.onChanged,
                      ),
                    ),
                  ),
                  arrow('▶', 1, 'up'),
                  SizedBox(
                    width: 74 * s,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$percent%',
                        key: Key(
                          'settings-volume-${widget.channel.name}-value',
                        ),
                        style: pixelText(font, color),
                      ),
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

/// Tecla em moldura de pixel art. Ao capturar, pisca "APERTE".
class _KeyCap extends StatefulWidget {
  const _KeyCap({
    super.key,
    required this.scale,
    required this.actionLabel,
    required this.keyName,
    required this.empty,
    required this.capturing,
    required this.focusNode,
    required this.onTap,
  });

  final double scale;
  final String actionLabel;
  final String keyName;
  final bool empty;
  final bool capturing;
  final FocusNode focusNode;
  final VoidCallback onTap;

  @override
  State<_KeyCap> createState() => _KeyCapState();
}

class _KeyCapState extends State<_KeyCap> {
  Timer? _blink;
  bool _blinkOn = true;

  @override
  void initState() {
    super.initState();
    _syncBlink();
  }

  @override
  void didUpdateWidget(_KeyCap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.capturing != widget.capturing) _syncBlink();
  }

  void _syncBlink() {
    _blink?.cancel();
    _blink = null;
    _blinkOn = true;
    if (widget.capturing) {
      _blink = Timer.periodic(const Duration(milliseconds: 420), (_) {
        if (mounted) setState(() => _blinkOn = !_blinkOn);
      });
    }
  }

  @override
  void dispose() {
    _blink?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scale;
    return PixelButton(
      label:
          '${widget.actionLabel}: ${widget.empty ? 'vazio' : widget.keyName}',
      focusNode: widget.focusNode,
      tapSound: UiSound.capture,
      onTap: widget.onTap,
      builder: (context, highlighted) {
        final lit = highlighted || widget.capturing;
        final String text;
        final Color color;
        if (widget.capturing) {
          text = _blinkOn ? 'APERTE' : '';
          color = SettingsColors.accent;
        } else {
          text = widget.keyName;
          color = widget.empty
              ? SettingsColors.muted
              : (highlighted ? SettingsColors.accent : SettingsColors.text);
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            PixelNineSlice(
              image: lit
                  ? SobreAssets.avatarFrameSelected
                  : SobreAssets.avatarFrame,
              centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
              spriteScale: 0.75 * s,
              minSourceSize: 34,
              fill: SettingsColors.capFill,
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14 * s),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: pixelText(math.max(13 * s, 9), color),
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

class _OptionCap extends StatelessWidget {
  const _OptionCap({
    super.key,
    required this.scale,
    required this.semantics,
    required this.text,
    required this.selected,
    this.onTap,
  });

  final double scale;
  final String semantics;
  final String text;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return PixelButton(
      label: semantics,
      selected: selected,
      onTap: onTap,
      builder: (context, highlighted) {
        final Color color;
        if (selected) {
          color = SettingsColors.accent;
        } else {
          color = highlighted ? SettingsColors.text : SettingsColors.muted;
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            PixelNineSlice(
              image: selected || highlighted
                  ? SobreAssets.avatarFrameSelected
                  : SobreAssets.avatarFrame,
              centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
              spriteScale: 0.75 * s,
              minSourceSize: 34,
              fill: SettingsColors.capFill,
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14 * s),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: pixelText(math.max(13 * s, 9), color),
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
