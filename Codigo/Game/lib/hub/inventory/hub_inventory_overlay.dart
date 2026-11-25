// Mochila aberta do hub (tecla I): mostra apenas os itens que o jogador está
// carregando na mão agora (item de missão ativo + itens comprados no futuro).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/audio/ui_sounds.dart';
import '../../shared/phases/phase_game.dart';
import '../../shared/player/player_combat_config.dart';
import '../../shared/settings/game_settings.dart';
import '../hub_game.dart';
import '../phone/hub_shop.dart';
import '../quests/hub_quests.dart';
import 'hub_inventory.dart';

// Paleta da mochila em pixel art (lona azul-marinho + couro marrom + fivelas douradas).
const Color _kBagOutline = Color(0xFF0A0F1D);
const Color _kBagBody = Color(0xFF243B64);
const Color _kBagBodyShade = Color(0xFF192A4A);
const Color _kBagFlap = Color(0xFF2E4C7D);
const Color _kBagFlapHighlight = Color(0xFF456BA6);
const Color _kBagInterior = Color(0xFF111C33);
const Color _kBagPocket = Color(0xFF0B1324);
const Color _kBagStitch = Color(0xFF5375A8);
const Color _kLeather = Color(0xFF8B542E);
const Color _kLeatherDark = Color(0xFF5C351B);
const Color _kBuckle = Color(0xFFFFD54F);
const Color _kBuckleShade = Color(0xFFC48B22);

class HubInventoryOverlay extends StatelessWidget {
  const HubInventoryOverlay({super.key, required this.game});

  final HubGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: game.inventoryOpen,
      builder: (context, open, _) => open
          ? _BackpackScreen(
              inventory: game.inventory,
              quests: game.quests,
              onClose: game.closeInventory,
            )
          : const SizedBox.shrink(),
    );
  }
}

/// Mesma mochila aberta durante uma luta contra boss (tecla I ou botão MOCHILA).
class PhaseInventoryOverlay extends StatelessWidget {
  const PhaseInventoryOverlay({
    super.key,
    required this.phase,
    required this.open,
    required this.onClose,
  });

  final PhaseGame phase;
  final ValueNotifier<bool> open;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: open,
      builder: (context, isOpen, _) {
        if (!isOpen) return const SizedBox.shrink();
        final player = phase.activePlayer;
        return _BackpackScreen(
          inventory: HubInventoryService.instance,
          onClose: onClose,
          allowPotions: true,
          onHealInBattle: player?.heal,
          battleHp: player == null ? null : () => (player.hp, player.maxHp),
        );
      },
    );
  }
}

class _BackpackScreen extends StatefulWidget {
  const _BackpackScreen({
    required this.inventory,
    required this.onClose,
    this.quests,
    this.allowPotions = false,
    this.onHealInBattle,
    this.battleHp,
  });

  final HubInventoryService inventory;
  final HubQuestService? quests;
  final VoidCallback onClose;
  final bool allowPotions;
  final int Function(int amount)? onHealInBattle;
  final (int, int) Function()? battleHp;

  @override
  State<_BackpackScreen> createState() => _BackpackScreenState();
}

class _BackpackScreenState extends State<_BackpackScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  )..forward();

  int _selectedSlot = 0;
  String? _feedback;
  bool _feedbackError = false;

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  void _useSelected(InventoryItem item) {
    final (ok, msg) = widget.inventory.useOrEquip(
      item.id,
      onHealInBattle: widget.onHealInBattle,
      allowPotions: widget.allowPotions,
    );
    UiSounds.instance.play(ok ? UiSound.confirm : UiSound.error);
    setState(() {
      _feedback = msg;
      _feedbackError = !ok;
    });
  }

  List<InventoryItem> _currentItems() {
    final result = <InventoryItem>[];
    final quests = widget.quests;
    final active = quests?.active;
    if (quests != null && active != null && quests.hasItem) {
      result.add(
        InventoryItem(
          id: 'quest:${active.id}',
          name: active.itemName,
          icon: active.itemIcon,
          description: 'ITEM DE MISSÃO • ENTREGAR PARA ${active.target.toUpperCase()} (+${active.reward} MOEDAS)',
          isQuestItem: true,
        ),
      );
    }
    result.addAll(widget.inventory.items);
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final listenables = <Listenable>[widget.inventory, ?widget.quests];
    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (context, _) {
        final heldItems = _currentItems();
        const totalSlots = HubInventoryService.kBackpackCapacity;
        final selected = _selectedSlot < heldItems.length ? heldItems[_selectedSlot] : null;
        final hpPair = widget.battleHp?.call();

        return LayoutBuilder(
          builder: (context, box) {
            final s = math.min(box.maxWidth / 1280, box.maxHeight / 720).clamp(0.68, 1.18);
            final bagW = math.min(box.maxWidth * 0.86, 560 * s);
            final bagH = math.min(box.maxHeight * 0.88, 560 * s);

            return AnimatedBuilder(
              animation: _entry,
              builder: (context, child) {
                final t = Curves.easeOutBack.transform(_entry.value).clamp(0.0, 1.05);
                final fade = Curves.easeOut.transform(_entry.value);
                return Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: widget.onClose,
                        child: Opacity(
                          opacity: fade,
                          child: const ColoredBox(color: SettingsColors.dim),
                        ),
                      ),
                    ),
                    Center(
                      child: Opacity(
                        opacity: fade,
                        child: Transform.translate(
                          offset: Offset(0, (1 - fade) * 34),
                          child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
                        ),
                      ),
                    ),
                  ],
                );
              },
              child: SizedBox(
                width: bagW,
                height: bagH,
                child: Column(
                  children: [
                    // Alça superior da mochila
                    _BackpackHandle(s: s),
                    // Corpo principal da mochila aberta
                    Expanded(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Fundo da mochila com borda pixelada e bolsos laterais
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _BackpackBodyPainter(s: s),
                            ),
                          ),
                          // Conteúdo interno da mochila aberta
                          Padding(
                            padding: EdgeInsets.fromLTRB(30 * s, 16 * s, 30 * s, 20 * s),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Aba aberta no topo (título + espaço ocupado)
                                _BackpackHeader(
                                  used: heldItems.length,
                                  capacity: totalSlots,
                                  s: s,
                                ),
                                SizedBox(height: 18 * s),
                                // Compartimento interno com grade 4x3 de bolsos
                                Expanded(
                                  child: Container(
                                    padding: EdgeInsets.all(14 * s),
                                    decoration: BoxDecoration(
                                      color: _kBagInterior,
                                      border: Border.all(color: _kBagOutline, width: 3),
                                      boxShadow: const [
                                        BoxShadow(color: Color(0x66000000), blurRadius: 0, offset: Offset(0, 3)),
                                      ],
                                    ),
                                    child: Column(
                                      children: [
                                        Expanded(
                                          child: GridView.builder(
                                            physics: const NeverScrollableScrollPhysics(),
                                            itemCount: totalSlots,
                                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                              crossAxisCount: 4,
                                              crossAxisSpacing: 10 * s,
                                              mainAxisSpacing: 10 * s,
                                              childAspectRatio: 1.08,
                                            ),
                                            itemBuilder: (context, index) {
                                              final item = index < heldItems.length ? heldItems[index] : null;
                                              return _BackpackSlot(
                                                item: item,
                                                equipped: item != null && widget.inventory.isEquipped(item.id),
                                                selected: index == _selectedSlot,
                                                s: s,
                                                onTap: () => setState(() {
                                                  _selectedSlot = index;
                                                  _feedback = null;
                                                }),
                                              );
                                            },
                                          ),
                                        ),
                                        if (_feedback != null) ...[
                                          SizedBox(height: 6 * s),
                                          Container(
                                            width: double.infinity,
                                            padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 5 * s),
                                            color: _feedbackError ? const Color(0xFF7F1D1D) : const Color(0xFF14532D),
                                            child: Text(
                                              _feedback!,
                                              textAlign: TextAlign.center,
                                              style: pixelText(math.max(7.5 * s, 6.5), Colors.white),
                                            ),
                                          ),
                                        ],
                                        SizedBox(height: 8 * s),
                                        _ItemDetailPocket(
                                          item: selected,
                                          equipped: selected != null && widget.inventory.isEquipped(selected.id),
                                          isEmptyBag: heldItems.isEmpty,
                                          allowPotions: widget.allowPotions,
                                          s: s,
                                          onAction: selected == null ? null : () => _useSelected(selected),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                SizedBox(height: 10 * s),
                                _BackpackFooter(
                                  bonusDamage: PlayerCombatBonuses.instance.bonusDamage,
                                  hpLabel: hpPair != null
                                      ? '${hpPair.$1}/${hpPair.$2}'
                                      : '${playerMaxHp + PlayerCombatBonuses.instance.bonusHp}',
                                  onClose: widget.onClose,
                                  s: s,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _BackpackHandle extends StatelessWidget {
  const _BackpackHandle({required this.s});

  final double s;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112 * s,
      height: 24 * s,
      child: CustomPaint(painter: _HandlePainter()),
    );
  }
}

class _HandlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outer = Rect.fromLTWH(0, 0, w, h + 4);
    final inner = Rect.fromLTWH(w * 0.22, h * 0.42, w * 0.56, h * 0.65);

    canvas.drawRect(outer, Paint()..color = _kBagOutline);
    canvas.drawRect(Rect.fromLTWH(4, 4, w - 8, h), Paint()..color = _kLeather);
    canvas.drawRect(Rect.fromLTWH(4, 4, w - 8, 5), Paint()..color = const Color(0xFFB57343));
    canvas.drawRect(inner, Paint()..color = _kBagOutline);
    canvas.drawRect(
      Rect.fromLTWH(inner.left + 4, inner.top + 4, inner.width - 8, inner.height),
      Paint()..color = const Color(0x00000000),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BackpackBodyPainter extends CustomPainter {
  const _BackpackBodyPainter({required this.s});

  final double s;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final flapH = 66 * s;

    // Bolsos laterais externos (orelhas da mochila)
    final pocketW = 14 * s;
    final pocketTop = flapH + 30 * s;
    final pocketH = h * 0.44;
    for (final left in [true, false]) {
      final px = left ? -pocketW + 4 : w - 4;
      canvas.drawRect(Rect.fromLTWH(px, pocketTop, pocketW, pocketH), Paint()..color = _kBagOutline);
      canvas.drawRect(
        Rect.fromLTWH(px + 3, pocketTop + 3, pocketW - 6, pocketH - 6),
        Paint()..color = _kBagBodyShade,
      );
      canvas.drawRect(
        Rect.fromLTWH(px + 3, pocketTop + 14 * s, pocketW - 6, 4),
        Paint()..color = _kLeather,
      );
    }

    // Corpo principal da mochila
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _kBagOutline);
    canvas.drawRect(Rect.fromLTWH(4, 4, w - 8, h - 8), Paint()..color = _kBagBody);
    // Sombra inferior do corpo
    canvas.drawRect(Rect.fromLTWH(4, h - 18, w - 8, 14), Paint()..color = _kBagBodyShade);

    // Aba aberta no topo da mochila
    canvas.drawRect(Rect.fromLTWH(4, 4, w - 8, flapH), Paint()..color = _kBagFlap);
    canvas.drawRect(Rect.fromLTWH(4, 4, w - 8, 6), Paint()..color = _kBagFlapHighlight);
    // Linha de dobra / zíper separando a aba do compartimento aberto
    canvas.drawRect(Rect.fromLTWH(4, flapH, w - 8, 5), Paint()..color = _kBagOutline);

    // Costura pontilhada decorativa na borda da aba
    final stitchPaint = Paint()..color = _kBagStitch;
    for (var x = 16.0; x < w - 20; x += 14) {
      canvas.drawRect(Rect.fromLTWH(x, flapH - 8, 7, 2), stitchPaint);
    }

    // Duas tiras de couro com fivelas douradas na aba superior
    for (final ratio in [0.16, 0.84]) {
      final cx = w * ratio;
      final strapW = 18 * s;
      // Tira de couro
      canvas.drawRect(Rect.fromLTWH(cx - strapW / 2 - 2, 4, strapW + 4, flapH + 14 * s), Paint()..color = _kBagOutline);
      canvas.drawRect(Rect.fromLTWH(cx - strapW / 2, 4, strapW, flapH + 10 * s), Paint()..color = _kLeather);
      canvas.drawRect(Rect.fromLTWH(cx - strapW / 2, flapH - 6, strapW, 6), Paint()..color = _kLeatherDark);
      // Fivela dourada em pixel art
      final bw = 24 * s;
      final bh = 18 * s;
      final by = flapH - bh / 2 + 2;
      canvas.drawRect(Rect.fromLTWH(cx - bw / 2 - 2, by - 2, bw + 4, bh + 4), Paint()..color = _kBagOutline);
      canvas.drawRect(Rect.fromLTWH(cx - bw / 2, by, bw, bh), Paint()..color = _kBuckle);
      canvas.drawRect(Rect.fromLTWH(cx - bw / 2, by + bh - 4, bw, 4), Paint()..color = _kBuckleShade);
      canvas.drawRect(Rect.fromLTWH(cx - bw / 4, by + 4, bw / 2, bh - 8), Paint()..color = _kLeatherDark);
    }
  }

  @override
  bool shouldRepaint(covariant _BackpackBodyPainter old) => old.s != s;
}

class _BackpackHeader extends StatelessWidget {
  const _BackpackHeader({required this.used, required this.capacity, required this.s});

  final int used;
  final int capacity;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 54 * s),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('MOCHILA', style: pixelText(math.max(15 * s, 11), _kBuckle)),
          SizedBox(width: 14 * s),
          DecoratedBox(
            decoration: BoxDecoration(
              color: _kBagPocket,
              border: Border.all(color: _kBagStitch, width: 1.5),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 4 * s),
              child: Text(
                '$used / $capacity',
                style: pixelText(math.max(9 * s, 7), SettingsColors.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackpackSlot extends StatelessWidget {
  const _BackpackSlot({
    required this.item,
    required this.equipped,
    required this.selected,
    required this.s,
    required this.onTap,
  });

  final InventoryItem? item;
  final bool equipped;
  final bool selected;
  final double s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? _kBuckle
        : (equipped
            ? const Color(0xFF63C74D)
            : (item?.isQuestItem == true ? SettingsColors.accent : const Color(0xFF2B4268)));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: _kBagPocket,
            border: Border.all(color: borderColor, width: selected ? 2.5 : 1.5),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Cantinhos sutis simulando o bolso costurado vazio
              if (item == null)
                Center(
                  child: Container(
                    width: 6 * s,
                    height: 6 * s,
                    color: const Color(0xFF182744),
                  ),
                ),
              if (item != null) ...[
                Padding(
                  padding: EdgeInsets.all(10 * s),
                  child: Image.asset(
                    item!.icon,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.none,
                  ),
                ),
                if (item!.isQuestItem)
                  Positioned(
                    top: 3,
                    left: 4,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(color: Color(0xDD0A1426)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                        child: Text('MISSÃO', style: pixelText(math.max(6 * s, 5.5), _kBuckle)),
                      ),
                    ),
                  ),
                if (equipped)
                  Positioned(
                    top: 3,
                    left: 4,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(color: Color(0xDD14532D)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                        child: Text('EQUIP', style: pixelText(math.max(6 * s, 5.5), const Color(0xFFA7F070))),
                      ),
                    ),
                  ),
                if (item!.quantity > 1)
                  Positioned(
                    right: 4,
                    bottom: 3,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(color: Color(0xDD0A1426)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        child: Text('x${item!.quantity}', style: pixelText(math.max(8 * s, 6.5), SettingsColors.text)),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemDetailPocket extends StatelessWidget {
  const _ItemDetailPocket({
    required this.item,
    required this.equipped,
    required this.isEmptyBag,
    required this.allowPotions,
    required this.s,
    required this.onAction,
  });

  final InventoryItem? item;
  final bool equipped;
  final bool isEmptyBag;
  final bool allowPotions;
  final double s;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final shop = item == null ? null : shopItemById(item!.id);
    final blockedPotion = shop != null && shop.kind != ShopItemKind.sword && !allowPotions;
    final actionLabel = shop == null
        ? null
        : (shop.kind == ShopItemKind.sword
            ? (equipped ? 'TIRAR' : 'EQUIPAR')
            : (blockedPotion ? 'SÓ COMBATE' : 'USAR'));

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 10 * s),
      decoration: BoxDecoration(
        color: _kBagPocket,
        border: Border.all(color: const Color(0xFF2B4268), width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: math.max(38 * s, 28),
            height: math.max(38 * s, 28),
            padding: EdgeInsets.all(4 * s),
            decoration: BoxDecoration(
              color: const Color(0xFF060B16),
              border: Border.all(
                color: item != null ? _kBuckle : const Color(0xFF223454),
                width: 1.5,
              ),
            ),
            child: item != null
                ? Image.asset(item!.icon, fit: BoxFit.contain, filterQuality: FilterQuality.none)
                : Center(
                    child: Text('-', style: pixelText(math.max(10 * s, 8), SettingsColors.muted)),
                  ),
          ),
          SizedBox(width: 12 * s),
          Expanded(
            child: item != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item!.name.toUpperCase(),
                        style: pixelText(math.max(9.5 * s, 8), _kBuckle),
                      ),
                      SizedBox(height: 5 * s),
                      Text(
                        item!.description,
                        style: pixelText(math.max(7.5 * s, 6.5), SettingsColors.text, height: 1.4),
                      ),
                    ],
                  )
                : Text(
                    isEmptyBag
                        ? 'MOCHILA VAZIA • PEGUE ITENS DE MISSÃO OU COMPRE NA LOJA (E).'
                        : 'BOLSO VAZIO • SELECIONE UM ITEM PARA EQUIPAR OU USAR.',
                    style: pixelText(math.max(8 * s, 6.5), SettingsColors.muted, height: 1.4),
                  ),
          ),
          if (actionLabel != null && onAction != null) ...[
            SizedBox(width: 10 * s),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: onAction,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10 * s, vertical: 8 * s),
                  decoration: BoxDecoration(
                    color: blockedPotion
                        ? const Color(0xFF1E293B)
                        : (equipped ? const Color(0xFF334155) : const Color(0xFF15803D)),
                    border: Border.all(
                      color: blockedPotion
                          ? const Color(0xFF475569)
                          : (equipped ? const Color(0xFF94A3B8) : const Color(0xFFA7F070)),
                      width: 2,
                    ),
                  ),
                  child: Text(
                    actionLabel,
                    style: pixelText(
                      math.max(8 * s, 7),
                      blockedPotion ? const Color(0xFF94A3B8) : Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BackpackFooter extends StatelessWidget {
  const _BackpackFooter({
    required this.bonusDamage,
    required this.hpLabel,
    required this.onClose,
    required this.s,
  });

  final int bonusDamage;
  final String hpLabel;
  final VoidCallback onClose;
  final double s;

  @override
  Widget build(BuildContext context) {
    final style = pixelText(math.max(8.5 * s, 7), const Color(0xFFB5C7E3));
    return Row(
      children: [
        Text(
          'DANO +$bonusDamage  •  VIDA $hpLabel',
          style: style.copyWith(color: const Color(0xFFA7F070)),
        ),
        const Spacer(),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onClose,
            child: Text(
              GameSettings.instance.touchControlsVisible ? 'FECHAR' : 'I / ESC FECHAR',
              style: style.copyWith(color: _kBuckle),
            ),
          ),
        ),
      ],
    );
  }
}
