// Tela de escolha de personagem exibida após clicar em JOGAR e antes de
// carregar o Hub da PUC.

import 'dart:math' as math;

import 'package:flame/cache.dart' show Images;
import 'package:flame/components.dart' show Vector2;
import 'package:flame/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hub/hub_screen.dart';
import '../settings/settings_widgets.dart';
import '../shared/audio/ui_sounds.dart';
import '../shared/player/playable_character.dart';
import '../shared/save/save_slot_service.dart';
import '../shared/settings/game_settings.dart';
import '../sobre/sobre_assets.dart';
import 'menu_assets.dart';

class CharacterSelectScreen extends StatefulWidget {
  const CharacterSelectScreen({super.key});

  static const String routeName = '/character-select';

  @override
  State<CharacterSelectScreen> createState() => _CharacterSelectScreenState();
}

class _CharacterSelectScreenState extends State<CharacterSelectScreen> {
  static const int _columns = 5;
  final FocusNode _focus = FocusNode(debugLabel: 'character-select');
  late int _selected = _initialIndex();

  int _initialIndex() {
    final currentId = SelectedCharacterService.instance.current.id;
    final idx = kPlayableCharacters.indexWhere((c) => c.id == currentId);
    return idx >= 0 ? idx : 0;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _select(int index) {
    final clamped = index.clamp(0, kPlayableCharacters.length - 1);
    if (clamped == _selected) return;
    UiSounds.instance.play(UiSound.move);
    setState(() => _selected = clamped);
  }

  bool _starting = false;

  Future<void> _confirm() async {
    if (_starting) return;
    _starting = true;
    final chosen = kPlayableCharacters[_selected];
    UiSounds.instance.play(UiSound.confirm);
    await SaveSlotService.instance.startNewGameInSlot(
      SaveSlotService.instance.activeSlot,
      chosen,
    );
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      HubScreen.routeName,
      (route) => route.isFirst,
    );
  }

  void _back() {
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
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent) _confirm();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) {
      _select(_selected + 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      _select(_selected - 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      _select(_selected + _columns);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      _select(_selected - _columns);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final chosen = kPlayableCharacters[_selected];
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
                  final s = math.min(box.maxWidth / 1280, box.maxHeight / 720).clamp(0.65, 1.15);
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
                                SizedBox(height: 16 * s),
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        flex: 7,
                                        child: _CharacterGrid(
                                          selected: _selected,
                                          s: s,
                                          onSelect: _select,
                                          onDoubleTap: (i) {
                                            setState(() => _selected = i);
                                            _confirm();
                                          },
                                        ),
                                      ),
                                      SizedBox(width: 20 * s),
                                      Expanded(
                                        flex: 4,
                                        child: _PreviewPanel(
                                          character: chosen,
                                          s: s,
                                          onConfirm: _confirm,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(height: 12 * s),
                                _footer(s),
                              ],
                            ),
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
          'ESCOLHA SEU PERSONAGEM',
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
    final style = pixelText(math.max(8.5 * s, 7), SettingsColors.muted);
    return Row(
      children: [
        Text(
          GameSettings.instance.touchControlsVisible
              ? 'TOQUE PARA ESCOLHER   TOQUE EM JOGAR'
              : 'WASD / SETAS ESCOLHER   ENTER / CLIQUE JOGAR',
          style: style,
        ),
        const Spacer(),
        Text('${_selected + 1} / ${kPlayableCharacters.length}', style: style.copyWith(color: SettingsColors.accent)),
      ],
    );
  }
}

class _CharacterGrid extends StatefulWidget {
  const _CharacterGrid({
    required this.selected,
    required this.s,
    required this.onSelect,
    required this.onDoubleTap,
  });

  final int selected;
  final double s;
  final void Function(int) onSelect;
  final void Function(int) onDoubleTap;

  @override
  State<_CharacterGrid> createState() => _CharacterGridState();
}

class _CharacterGridState extends State<_CharacterGrid> {
  final ScrollController _scroll = ScrollController();
  bool _canScrollUp = false;
  bool _canScrollDown = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelected(animate: false);
      _updateArrows();
    });
  }

  @override
  void didUpdateWidget(covariant _CharacterGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected(animate: true));
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_updateArrows);
    _scroll.dispose();
    super.dispose();
  }

  void _updateArrows() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final up = pos.pixels > 4;
    final down = pos.pixels < pos.maxScrollExtent - 4;
    if (up != _canScrollUp || down != _canScrollDown) {
      setState(() {
        _canScrollUp = up;
        _canScrollDown = down;
      });
    }
  }

  void _scrollToSelected({required bool animate}) {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final totalRows = (kPlayableCharacters.length / 5).ceil();
    if (totalRows <= 1 || pos.maxScrollExtent <= 0) return;
    final row = widget.selected ~/ 5;
    final rowFraction = row / (totalRows - 1);
    final target = (rowFraction * pos.maxScrollExtent).clamp(0.0, pos.maxScrollExtent);
    if (animate) {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scroll.jumpTo(target);
    }
  }

  void _scrollBy(double delta) {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final target = (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Container(
      padding: EdgeInsets.all(12 * s),
      decoration: BoxDecoration(
        color: const Color(0xCC060D1E),
        border: Border.all(color: SettingsColors.blockEdge, width: 2),
      ),
      child: Stack(
        children: [
          Scrollbar(
            controller: _scroll,
            thumbVisibility: true,
            thickness: 5 * s,
            radius: const Radius.circular(2),
            child: GridView.builder(
              controller: _scroll,
              padding: EdgeInsets.only(right: 10 * s, bottom: 8 * s),
              physics: const BouncingScrollPhysics(),
              itemCount: kPlayableCharacters.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: kPlayableCharacters.length <= 3
                    ? kPlayableCharacters.length
                    : (MediaQuery.sizeOf(context).width < 760 ? 4 : 5),
                crossAxisSpacing: 14 * s,
                mainAxisSpacing: 14 * s,
                childAspectRatio: kPlayableCharacters.length <= 3 ? 0.68 : 0.86,
              ),
              itemBuilder: (context, index) {
                final character = kPlayableCharacters[index];
                final isSelected = index == widget.selected;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => widget.onSelect(index),
                    onDoubleTap: () => widget.onDoubleTap(index),
                    child: AnimatedScale(
                      scale: isSelected ? 1.03 : 1.0,
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          PixelNineSlice(
                            image: isSelected ? SobreAssets.avatarFrameSelected : SobreAssets.avatarFrame,
                            centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
                            spriteScale: 0.45 * s,
                            fill: isSelected ? const Color(0xFF152749) : const Color(0xFF0A1426),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(10 * s, 12 * s, 10 * s, 10 * s),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Center(
                                    child: _CharacterPortrait(character: character),
                                  ),
                                ),
                                SizedBox(height: 8 * s),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    character.name.toUpperCase(),
                                    style: pixelText(
                                      math.max(9 * s, 7),
                                      isSelected ? const Color(0xFFFFD54F) : SettingsColors.text,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // Botão suave de deslize para cima
          if (_canScrollUp)
            Positioned(
              top: 0,
              left: 0,
              right: 12 * s,
              child: Center(
                child: _ScrollPill(
                  label: '▲ SUBIR',
                  s: s,
                  onTap: () => _scrollBy(-180 * s),
                ),
              ),
            ),
          // Botão suave de deslize para baixo
          if (_canScrollDown)
            Positioned(
              bottom: 0,
              left: 0,
              right: 12 * s,
              child: Center(
                child: _ScrollPill(
                  label: '▼ MAIS PERSONAGENS',
                  s: s,
                  onTap: () => _scrollBy(180 * s),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScrollPill extends StatelessWidget {
  const _ScrollPill({required this.label, required this.s, required this.onTap});

  final String label;
  final double s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 5 * s),
          decoration: BoxDecoration(
            color: const Color(0xE60A1426),
            border: Border.all(color: const Color(0xFFFFD54F), width: 1.5),
          ),
          child: Text(
            label,
            style: pixelText(math.max(7.5 * s, 6), const Color(0xFFFFD54F)),
          ),
        ),
      ),
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({
    required this.character,
    required this.s,
    required this.onConfirm,
  });

  final PlayableCharacter character;
  final double s;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(18 * s),
      decoration: BoxDecoration(
        color: SettingsColors.capFill,
        border: Border.all(color: const Color(0xFFFFD54F), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              padding: EdgeInsets.all(12 * s),
              decoration: BoxDecoration(
                color: const Color(0xFF071124),
                border: Border.all(color: SettingsColors.blockEdge, width: 1.5),
              ),
              child: Center(
                child: _CharacterPortrait(character: character),
              ),
            ),
          ),
          SizedBox(height: 14 * s),
          Text(
            character.name.toUpperCase(),
            textAlign: TextAlign.center,
            style: pixelText(math.max(14 * s, 10), const Color(0xFFFFD54F)),
          ),
          SizedBox(height: 6 * s),
          Text(
            character.role,
            textAlign: TextAlign.center,
            style: pixelText(math.max(7.5 * s, 6), SettingsColors.accent),
          ),
          SizedBox(height: 12 * s),
          Text(
            character.tagline,
            textAlign: TextAlign.center,
            style: pixelText(math.max(8 * s, 6.5), SettingsColors.text, height: 1.55),
          ),
          SizedBox(height: 16 * s),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const Key('character-select-play'),
              onTap: onConfirm,
              child: Container(
                padding: EdgeInsets.symmetric(vertical: 12 * s),
                decoration: BoxDecoration(
                  color: const Color(0xFF15803D),
                  border: Border.all(color: const Color(0xFFA7F070), width: 2.5),
                ),
                child: Text(
                  'JOGAR COM ${character.name.split(' ').first.toUpperCase()}',
                  textAlign: TextAlign.center,
                  style: pixelText(math.max(10 * s, 8), Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CharacterPortrait extends StatelessWidget {
  const _CharacterPortrait({required this.character});

  final PlayableCharacter character;

  @override
  Widget build(BuildContext context) {
    final asset = character.portraitAsset;
    if (asset != null) {
      return Image.asset(
        asset,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      );
    }
    return _HeroSpritePreview(
      spritesheetDir: character.combatSpritesheetDir,
      height: 160,
    );
  }
}

class _HeroSpritePreview extends StatefulWidget {
  const _HeroSpritePreview({
    required this.spritesheetDir,
    required this.height,
  });

  final String spritesheetDir;
  final double height;

  @override
  State<_HeroSpritePreview> createState() => _HeroSpritePreviewState();
}

class _HeroSpritePreviewState extends State<_HeroSpritePreview> {
  static final Images _images = Images(prefix: 'assets/');
  Sprite? _sprite;

  @override
  void initState() {
    super.initState();
    _loadSprite();
  }

  @override
  void didUpdateWidget(covariant _HeroSpritePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spritesheetDir != widget.spritesheetDir) {
      _loadSprite();
    }
  }

  void _loadSprite() {
    final path = '${widget.spritesheetDir}/idle_east.png';
    _images.load(path).then((img) {
      if (!mounted) return;
      if ('${widget.spritesheetDir}/idle_east.png' != path) return;
      setState(() {
        _sprite = Sprite(img, srcPosition: Vector2(92, 107), srcSize: Vector2(68, 93));
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final sprite = _sprite;
    if (sprite == null) return SizedBox(height: widget.height);
    return SizedBox(
      height: widget.height,
      width: widget.height * (68 / 93),
      child: SpriteWidget(
        sprite: sprite,
        paint: Paint()..filterQuality = FilterQuality.none,
      ),
    );
  }
}
