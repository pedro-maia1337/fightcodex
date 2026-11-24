// Tela de seleção de 3 slots de save exibida após clicar em JOGAR no menu principal.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hub/hub_screen.dart';
import '../settings/settings_widgets.dart';
import '../shared/audio/ui_sounds.dart';
import '../shared/save/save_slot_service.dart';
import '../shared/settings/game_settings.dart';
import '../shared/sync/sync_service.dart';
import '../sobre/sobre_assets.dart';
import 'character_select_screen.dart';
import 'menu_assets.dart';

class SaveSlotsScreen extends StatefulWidget {
  const SaveSlotsScreen({super.key});

  static const String routeName = '/save-slots';

  @override
  State<SaveSlotsScreen> createState() => _SaveSlotsScreenState();
}

class _SaveSlotsScreenState extends State<SaveSlotsScreen> {
  final FocusNode _focus = FocusNode(debugLabel: 'save-slots');
  List<SaveSlotInfo> _slots = const [
    SaveSlotInfo(slot: 1, occupied: false),
    SaveSlotInfo(slot: 2, occupied: false),
    SaveSlotInfo(slot: 3, occupied: false),
  ];
  int _selected = 0;
  bool _loading = true;
  bool _busy = false;
  int? _confirmDeleteSlot;

  @override
  void initState() {
    super.initState();
    _selected = (SaveSlotService.instance.activeSlot - 1).clamp(0, kSaveSlotCount - 1);
    _refresh();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (SyncService.instance.conectado) {
      await SyncService.instance.sincronizar();
    }
    final loaded = await SaveSlotService.instance.loadSummaries();
    if (!mounted) return;
    setState(() {
      _slots = loaded;
      _loading = false;
    });
  }

  void _selectIndex(int index) {
    final clamped = index.clamp(0, _slots.length - 1);
    if (clamped == _selected) return;
    UiSounds.instance.play(UiSound.move);
    setState(() => _selected = clamped);
  }

  Future<void> _activateSlot(SaveSlotInfo info) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      UiSounds.instance.play(UiSound.confirm);
      if (info.occupied) {
        await SaveSlotService.instance.selectAndLoadSlot(info.slot);
        if (!mounted) return;
        await Navigator.of(context).pushReplacementNamed(HubScreen.routeName);
      } else {
        SaveSlotService.instance.setActiveSlotSync(info.slot);
        if (!mounted) return;
        await Navigator.of(context).pushNamed(CharacterSelectScreen.routeName);
        if (mounted) {
          await _refresh();
          _focus.requestFocus();
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _askDelete(int slot) {
    if (_busy) return;
    UiSounds.instance.play(UiSound.select);
    setState(() => _confirmDeleteSlot = slot);
  }

  Future<void> _confirmDelete() async {
    final slot = _confirmDeleteSlot;
    if (slot == null || _busy) return;
    setState(() {
      _busy = true;
      _confirmDeleteSlot = null;
    });
    try {
      await SaveSlotService.instance.deleteSlot(slot);
      UiSounds.instance.play(UiSound.close);
      await _refresh();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _focus.requestFocus();
      }
    }
  }

  void _back() {
    if (_confirmDeleteSlot != null) {
      UiSounds.instance.play(UiSound.close);
      setState(() => _confirmDeleteSlot = null);
      return;
    }
    UiSounds.instance.play(UiSound.close);
    Navigator.of(context).pop();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) _back();
      return KeyEventResult.handled;
    }
    if (_confirmDeleteSlot != null) {
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
        if (event is KeyDownEvent) _confirmDelete();
        return KeyEventResult.handled;
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) {
      _selectIndex(_selected + 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      _selectIndex(_selected - 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent && !_loading) {
        _activateSlot(_slots[_selected]);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete || key == LogicalKeyboardKey.backspace) {
      if (event is KeyDownEvent && !_loading && _slots[_selected].occupied) {
        _askDelete(_slots[_selected].slot);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: const Color(0xFF071A2F),
        body: Stack(
          fit: StackFit.expand,
          children: [
            for (final layer in MenuAssets.layers)
              Image.asset(layer, fit: BoxFit.cover, filterQuality: FilterQuality.none),
            const ColoredBox(color: Color(0xCC050B18)),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final s = math.min(box.maxWidth / 1280, box.maxHeight / 720).clamp(0.62, 1.15);
                  return Center(
                    child: SizedBox(
                      width: math.min(box.maxWidth * 0.94, 1120 * s),
                      height: math.min(box.maxHeight * 0.92, 640 * s),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: PixelNineSlice(
                              image: SobreAssets.panel,
                              centerSlice: const Rect.fromLTWH(32, 32, 128, 128),
                              spriteScale: 1.05 * s,
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(32 * s, 26 * s, 32 * s, 22 * s),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _header(s),
                                SizedBox(height: 18 * s),
                                Expanded(
                                  child: _loading
                                      ? Center(
                                          child: Text(
                                            'CARREGANDO SAVES...',
                                            style: pixelText(math.max(12 * s, 9), SettingsColors.accent),
                                          ),
                                        )
                                      : Row(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            for (var i = 0; i < _slots.length; i++) ...[
                                              if (i > 0) SizedBox(width: 16 * s),
                                              Expanded(
                                                child: _SaveSlotCard(
                                                  info: _slots[i],
                                                  selected: i == _selected,
                                                  busy: _busy,
                                                  s: s,
                                                  onSelect: () => _selectIndex(i),
                                                  onPlay: () => _activateSlot(_slots[i]),
                                                  onDelete: () => _askDelete(_slots[i].slot),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                ),
                                SizedBox(height: 14 * s),
                                _footer(s),
                              ],
                            ),
                          ),
                          if (_confirmDeleteSlot != null)
                            _DeleteConfirmModal(
                              slot: _confirmDeleteSlot!,
                              s: s,
                              onCancel: () {
                                UiSounds.instance.play(UiSound.close);
                                setState(() => _confirmDeleteSlot = null);
                              },
                              onConfirm: _confirmDelete,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(double s) {
    return Row(
      children: [
        Text(
          'ESCOLHA UM SAVE',
          style: pixelText(math.max(17 * s, 11), SettingsColors.accent),
        ),
        const Spacer(),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: _back,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 7 * s),
              decoration: BoxDecoration(
                color: SettingsColors.capFill,
                border: Border.all(color: SettingsColors.blockEdge, width: 2),
              ),
              child: Text(
                GameSettings.instance.touchControlsVisible ? 'VOLTAR' : 'ESC VOLTAR',
                style: pixelText(math.max(9 * s, 7), SettingsColors.text),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _footer(double s) {
    final style = pixelText(math.max(8.5 * s, 6.5), SettingsColors.muted);
    return Row(
      children: [
        Expanded(
          child: Text(
            GameSettings.instance.touchControlsVisible
                ? 'TOQUE EM UM SLOT PARA CONTINUAR OU INICIAR NOVO JOGO'
                : 'A/D ESCOLHER   ENTER JOGAR   DEL APAGAR SLOT',
            style: style,
          ),
        ),
        Text('SLOT ${_selected + 1} / $kSaveSlotCount', style: style.copyWith(color: SettingsColors.accent)),
      ],
    );
  }
}

class _SaveSlotCard extends StatelessWidget {
  const _SaveSlotCard({
    required this.info,
    required this.selected,
    required this.busy,
    required this.s,
    required this.onSelect,
    required this.onPlay,
    required this.onDelete,
  });

  final SaveSlotInfo info;
  final bool selected;
  final bool busy;
  final double s;
  final VoidCallback onSelect;
  final VoidCallback onPlay;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected ? const Color(0xFFFFD54F) : SettingsColors.blockEdge;
    final bgColor = selected ? const Color(0xEE112140) : const Color(0xCC060D1E);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: Key('save-slot-${info.slot}'),
        onTap: onSelect,
        onDoubleTap: onPlay,
        child: AnimatedScale(
          scale: selected ? 1.02 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: Container(
            padding: EdgeInsets.all(16 * s),
            decoration: BoxDecoration(
              color: bgColor,
              border: Border.all(color: borderColor, width: selected ? 3 : 2),
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: Color(0x55FFD54F),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'SLOT ${info.slot}',
                      style: pixelText(
                        math.max(11 * s, 8),
                        selected ? const Color(0xFFFFD54F) : SettingsColors.accent,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 6 * s, vertical: 3 * s),
                      decoration: BoxDecoration(
                        color: info.occupied ? const Color(0xFF14532D) : const Color(0xFF1E293B),
                        border: Border.all(
                          color: info.occupied ? const Color(0xFFA7F070) : SettingsColors.blockEdge,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        info.occupied ? 'SALVO' : 'VAZIO',
                        style: pixelText(
                          math.max(6.5 * s, 5.5),
                          info.occupied ? const Color(0xFFA7F070) : SettingsColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12 * s),
                Expanded(
                  child: info.occupied ? _occupiedBody() : _emptyBody(),
                ),
                SizedBox(height: 12 * s),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    key: Key('save-slot-play-${info.slot}'),
                    onTap: busy ? null : onPlay,
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: 11 * s),
                      decoration: BoxDecoration(
                        color: info.occupied ? const Color(0xFF15803D) : const Color(0xFF1D4ED8),
                        border: Border.all(
                          color: info.occupied ? const Color(0xFFA7F070) : const Color(0xFF73EFF7),
                          width: 2,
                        ),
                      ),
                      child: Text(
                        info.occupied ? 'CONTINUAR' : 'NOVO JOGO',
                        textAlign: TextAlign.center,
                        style: pixelText(math.max(9.5 * s, 7.5), Colors.white),
                      ),
                    ),
                  ),
                ),
                if (info.occupied) ...[
                  SizedBox(height: 8 * s),
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      key: Key('save-slot-delete-${info.slot}'),
                      onTap: busy ? null : onDelete,
                      child: Container(
                        padding: EdgeInsets.symmetric(vertical: 7 * s),
                        decoration: BoxDecoration(
                          color: const Color(0xFF450A0A),
                          border: Border.all(color: const Color(0xFFF87171), width: 1.5),
                        ),
                        child: Text(
                          'APAGAR',
                          textAlign: TextAlign.center,
                          style: pixelText(math.max(7.5 * s, 6), const Color(0xFFFCA5A5)),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyBody() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xAA040914),
        border: Border.all(color: SettingsColors.blockEdge, width: 1.5),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.add_circle_outline,
              size: 46 * s,
              color: selected ? const Color(0xFF73EFF7) : SettingsColors.muted,
            ),
            SizedBox(height: 12 * s),
            Text(
              'ESPAÇO LIVRE',
              textAlign: TextAlign.center,
              style: pixelText(math.max(8.5 * s, 6.5), SettingsColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _occupiedBody() {
    final character = info.character;
    return Container(
      padding: EdgeInsets.all(10 * s),
      decoration: BoxDecoration(
        color: const Color(0xCC071124),
        border: Border.all(color: SettingsColors.blockEdge, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Center(
              child: character.portraitAsset != null
                  ? Image.asset(
                      character.portraitAsset!,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    )
                  : Icon(Icons.person, size: 48 * s, color: SettingsColors.accent),
            ),
          ),
          SizedBox(height: 8 * s),
          Text(
            character.name.toUpperCase(),
            textAlign: TextAlign.center,
            style: pixelText(math.max(10.5 * s, 8), const Color(0xFFFFD54F)),
          ),
          SizedBox(height: 6 * s),
          Text(
            info.periodLabel,
            textAlign: TextAlign.center,
            style: pixelText(math.max(7.5 * s, 6), SettingsColors.accent),
          ),
          SizedBox(height: 6 * s),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.monetization_on, size: 13 * s, color: const Color(0xFFFFD54F)),
              SizedBox(width: 4 * s),
              Text(
                '${info.coins}',
                style: pixelText(math.max(7.5 * s, 6), const Color(0xFFFFD54F)),
              ),
              SizedBox(width: 10 * s),
              Icon(Icons.schedule, size: 13 * s, color: SettingsColors.muted),
              SizedBox(width: 4 * s),
              Flexible(
                child: Text(
                  info.dayLabel,
                  overflow: TextOverflow.ellipsis,
                  style: pixelText(math.max(7 * s, 5.5), SettingsColors.text),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeleteConfirmModal extends StatelessWidget {
  const _DeleteConfirmModal({
    required this.slot,
    required this.s,
    required this.onCancel,
    required this.onConfirm,
  });

  final int slot;
  final double s;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0xCC020612),
        child: Center(
          child: Container(
            width: math.min(440 * s, 460),
            padding: EdgeInsets.all(22 * s),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1426),
              border: Border.all(color: const Color(0xFFF87171), width: 3),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'APAGAR SLOT $slot?',
                  textAlign: TextAlign.center,
                  style: pixelText(math.max(13 * s, 10), const Color(0xFFF87171)),
                ),
                SizedBox(height: 14 * s),
                Text(
                  'TODO O PROGRESSO, MOEDAS, ITENS E CONQUISTAS DESTE SLOT SERÃO APAGADOS.',
                  textAlign: TextAlign.center,
                  style: pixelText(math.max(8 * s, 6.5), SettingsColors.text, height: 1.6),
                ),
                SizedBox(height: 20 * s),
                Row(
                  children: [
                    Expanded(
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: onCancel,
                          child: Container(
                            padding: EdgeInsets.symmetric(vertical: 11 * s),
                            decoration: BoxDecoration(
                              color: SettingsColors.capFill,
                              border: Border.all(color: SettingsColors.blockEdge, width: 2),
                            ),
                            child: Text(
                              'CANCELAR',
                              textAlign: TextAlign.center,
                              style: pixelText(math.max(9 * s, 7), SettingsColors.text),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12 * s),
                    Expanded(
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          key: const Key('confirm-delete-slot'),
                          onTap: onConfirm,
                          child: Container(
                            padding: EdgeInsets.symmetric(vertical: 11 * s),
                            decoration: BoxDecoration(
                              color: const Color(0xFFB91C1C),
                              border: Border.all(color: const Color(0xFFFCA5A5), width: 2),
                            ),
                            child: Text(
                              'APAGAR',
                              textAlign: TextAlign.center,
                              style: pixelText(math.max(9 * s, 7), Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
