import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'sobre_assets.dart';
import 'sobre_data.dart';

/// Colors of the "Sobre" UI.
abstract final class SobreColors {
  static const text = Color(0xFFE6EEF8);
  static const accent = Color(0xFF35E0F0);
  static const shadow = Color(0xFF071321);
}

/// Layer 4: the 9-slice panel with the project description and the team.
///
/// Measurements are in the 1672 x 941 artwork space and multiplied by
/// [scale], so the panel keeps the mockup proportions on any screen.
class SobrePanel extends StatefulWidget {
  const SobrePanel({
    super.key,
    required this.scale,
    required this.assets,
    required this.scrollController,
    required this.onBack,
  });

  final double scale;
  final SobreAssetSet assets;
  final ScrollController scrollController;
  final VoidCallback onBack;

  @override
  State<SobrePanel> createState() => _SobrePanelState();
}

class _SobrePanelState extends State<SobrePanel> {
  bool _canScrollUp = false;
  bool _canScrollDown = false;
  int? _selectedMember;

  double get _s => widget.scale;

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

  /// Sprite drawn at [_s] times its native size, without smoothing.
  Widget _sprite(String path, double width, double height) {
    return Image.asset(
      path,
      width: width * _s,
      height: height * _s,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
    );
  }

  TextStyle _textStyle(double size, Color color, {double height = 1}) {
    return TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: size,
      height: height,
      color: color,
      shadows: const [Shadow(color: SobreColors.shadow, offset: Offset(1, 2))],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    // The panel art is drawn at scale 2: 32 px corners become 64 px.
    final spriteScale = 2 * s;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Drawn at scale 1 in a box 1/spriteScale the size and enlarged by
        // FittedBox: paintImage rounds badly when centerSlice is combined
        // with a fractional image scale.
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, box) => FittedBox(
              fit: BoxFit.fill,
              child: SizedBox(
                width: box.maxWidth / spriteScale,
                height: box.maxHeight / spriteScale,
                child: Image.asset(
                  SobreAssets.panel,
                  centerSlice: const Rect.fromLTWH(32, 32, 128, 128),
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.none,
                ),
              ),
            ),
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
          padding: EdgeInsets.fromLTRB(52 * s, 64 * s, 52 * s, 36 * s),
          child: Column(
            children: [
              Semantics(
                header: true,
                label: tituloSobre,
                child: _sprite(SobreAssets.title, 320, 64),
              ),
              SizedBox(height: 12 * s),
              Semantics(
                label: subtituloSobre,
                child: _sprite(SobreAssets.subtitle, 470, 28),
              ),
              SizedBox(height: 20 * s),
              Expanded(child: _scrollArea()),
              SizedBox(height: 12 * s),
              _BackButton(scale: s, onTap: widget.onBack),
            ],
          ),
        ),
      ],
    );
  }

  Widget _scrollArea() {
    final s = _s;
    final arrowSize = math.max(24 * s, 16.0);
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
                  controller: widget.scrollController,
                  padding: EdgeInsets.symmetric(horizontal: 4 * s),
                  child: _content(),
                ),
              ),
            ),
            if (_canScrollUp)
              Positioned(
                top: 0,
                right: -arrowSize,
                child: _arrow(SobreAssets.arrowUp, arrowSize),
              ),
            if (_canScrollDown)
              Positioned(
                bottom: 0,
                right: -arrowSize,
                child: _arrow(SobreAssets.arrowDown, arrowSize),
              ),
          ],
        ),
      ),
    );
  }

  Widget _arrow(String path, double size) {
    return IgnorePointer(
      child: Image.asset(
        path,
        width: size,
        height: size,
        filterQuality: FilterQuality.none,
      ),
    );
  }

  Widget _content() {
    final s = _s;
    final logo = widget.assets.logo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          descricaoProjeto.toUpperCase(),
          style: _textStyle(
            math.max(14, 12 * s),
            SobreColors.text,
            height: 1.7,
          ),
        ),
        SizedBox(height: 20 * s),
        Center(child: _sprite(SobreAssets.divider, 512, 30)),
        SizedBox(height: 20 * s),
        _memberGrid(),
        if (logo != null) ...[
          SizedBox(height: 20 * s),
          Center(
            child: Image.asset(
              logo,
              height: 48 * s,
              filterQuality: FilterQuality.none,
            ),
          ),
        ],
      ],
    );
  }

  Widget _memberGrid() {
    final s = _s;
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = 16 * s;
        final columnWidth = (constraints.maxWidth - gap) / 2;
        final rows = <Widget>[];
        for (var i = 0; i < integrantes.length; i += 2) {
          final pair = [
            for (var j = i; j < math.min(i + 2, integrantes.length); j++)
              SizedBox(width: columnWidth, child: _memberCard(j)),
          ];
          if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
          rows.add(
            Row(
              // A lone last card is centered horizontally.
              mainAxisAlignment: pair.length == 1
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              children: pair,
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }

  /// Full names stay legible in narrow cards: every card then shrinks to
  /// its longest word instead of its whole name.
  static String _oneWordPerLine(String text) =>
      text.toUpperCase().replaceAll(' ', '\n');

  Widget _memberCard(int index) {
    final s = _s;
    final member = integrantes[index];
    final selected = _selectedMember == index;
    // Keeps the card a comfortable touch target on small screens.
    final frame = math.max(96 * s, 48.0);
    final inset = frame * 6 / 96;
    return Semantics(
      button: true,
      selected: selected,
      label: '${member.nome}, ${member.papel}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('sobre-member-${member.id}'),
          onTap: () => setState(() => _selectedMember = index),
          onFocusChange: (focused) {
            if (focused) setState(() => _selectedMember = index);
          },
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          child: ExcludeSemantics(
            child: Row(
              children: [
                SizedBox.square(
                  dimension: frame,
                  child: Stack(
                    children: [
                      Positioned(
                        left: inset,
                        top: inset,
                        width: frame - 2 * inset,
                        height: frame - 2 * inset,
                        child: Image.asset(
                          SobreAssets.avatar(member.id),
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.none,
                          errorBuilder: (_, _, _) => const SizedBox(),
                        ),
                      ),
                      Positioned.fill(
                        child: Image.asset(
                          selected
                              ? SobreAssets.avatarFrameSelected
                              : SobreAssets.avatarFrame,
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.none,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 14 * s),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _oneWordPerLine(member.nome),
                          style: _textStyle(
                            math.max(12, 13 * s),
                            selected ? SobreColors.accent : SobreColors.text,
                            height: 1.4,
                          ),
                        ),
                        SizedBox(height: math.max(8, 10 * s)),
                        Text(
                          _oneWordPerLine(member.papel),
                          style: _textStyle(
                            math.max(10, 10 * s),
                            SobreColors.accent,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// VOLTAR, with the same normal/selected states as the menu items.
class _BackButton extends StatefulWidget {
  const _BackButton({required this.scale, required this.onTap});

  final double scale;
  final VoidCallback onTap;

  @override
  State<_BackButton> createState() => _BackButtonState();
}

class _BackButtonState extends State<_BackButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.scale;
    final highlighted = _hovered || _focused;
    return Semantics(
      button: true,
      label: rotuloVoltar,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('sobre-back'),
          onTap: widget.onTap,
          onHover: (value) => setState(() => _hovered = value),
          onFocusChange: (value) => setState(() => _focused = value),
          mouseCursor: SystemMouseCursors.click,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: SizedBox(
                width: 240 * s,
                height: 45 * s,
                child: Center(
                  child: Image.asset(
                    highlighted ? SobreAssets.backSelected : SobreAssets.back,
                    width: (highlighted ? 224 : 208) * s,
                    height: 45 * s,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.none,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
