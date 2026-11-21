// Celular interativo do hub (tecla E): desliza de baixo para o canto inferior
// direito estilo GTA V, com Loja (espadas/poções), Mapa e anúncio do Santander.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings/settings_widgets.dart';
import '../../shared/audio/ui_sounds.dart';
import '../../shared/database/quiz_repository.dart';
import '../../shared/hud/coin_icon.dart';
import '../hub_game.dart';
import 'hub_shop.dart';

enum _PhoneScreen { home, shop, santander }

class HubPhoneOverlay extends StatefulWidget {
  const HubPhoneOverlay({super.key, required this.game});

  final HubGame game;

  @override
  State<HubPhoneOverlay> createState() => _HubPhoneOverlayState();
}

class _HubPhoneOverlayState extends State<HubPhoneOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  _PhoneScreen _screen = _PhoneScreen.home;
  int _coins = 0;
  String? _toast;
  bool _toastError = false;

  @override
  void initState() {
    super.initState();
    widget.game.phoneOpen.addListener(_onOpenChanged);
    PerfilRepository.saldoAtualizado.addListener(_refreshCoins);
    if (widget.game.phoneOpen.value) {
      _slide.value = 1;
      _refreshCoins();
    }
  }

  @override
  void dispose() {
    widget.game.phoneOpen.removeListener(_onOpenChanged);
    PerfilRepository.saldoAtualizado.removeListener(_refreshCoins);
    _slide.dispose();
    super.dispose();
  }

  void _onOpenChanged() {
    if (widget.game.phoneOpen.value) {
      setState(() {
        _screen = _PhoneScreen.home;
        _toast = null;
      });
      _refreshCoins();
      _slide.forward();
    } else {
      _slide.reverse();
    }
  }

  Future<void> _refreshCoins() async {
    final saldo = await widget.game.perfilRepository.saldo();
    if (mounted) setState(() => _coins = saldo);
  }

  Future<void> _buy(ShopItem item) async {
    final owned = !item.isConsumable && widget.game.inventory.items.any((e) => e.id == item.id);
    if (owned) return;
    if (_coins < item.price) {
      UiSounds.instance.play(UiSound.error);
      setState(() {
        _toast = 'MOEDAS INSUFICIENTES!';
        _toastError = true;
      });
      return;
    }
    final added = widget.game.inventory.addItem(item.toInventoryItem());
    if (!added) {
      UiSounds.instance.play(UiSound.error);
      setState(() {
        _toast = 'MOCHILA CHEIA!';
        _toastError = true;
      });
      return;
    }
    await widget.game.perfilRepository.adicionarSaldo(-item.price);
    UiSounds.instance.play(UiSound.confirm);
    await _refreshCoins();
    if (mounted) {
      setState(() {
        _toast = item.isConsumable
            ? 'NA MOCHILA (I): USE PARA GANHAR VIDA!'
            : 'NA MOCHILA (I): EQUIPE A ESPADA!';
        _toastError = false;
      });
    }
  }

  void _openApp(_PhoneScreen next) {
    UiSounds.instance.play(UiSound.select);
    setState(() {
      _screen = next;
      _toast = null;
    });
  }

  void _openCampusMap() {
    UiSounds.instance.play(UiSound.confirm);
    widget.game.closePhone();
    widget.game.openMap();
  }

  void _pressHome() {
    if (_screen != _PhoneScreen.home) {
      UiSounds.instance.play(UiSound.close);
      setState(() {
        _screen = _PhoneScreen.home;
        _toast = null;
      });
    } else {
      widget.game.closePhone();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _slide,
      builder: (context, _) {
        if (_slide.isDismissed) return const SizedBox.shrink();
        final t = Curves.easeOutCubic.transform(_slide.value);

        return LayoutBuilder(
          builder: (context, box) {
            final phoneH = math.min(box.maxHeight * 0.72, 470.0).clamp(320.0, 470.0);
            final phoneW = phoneH * 0.54;
            final hiddenOffset = phoneH + 36;

            return Stack(
              children: [
                Positioned(
                  right: 20,
                  bottom: 16 - (1 - t) * hiddenOffset,
                  width: phoneW,
                  height: phoneH,
                  child: _PhoneBody(
                    width: phoneW,
                    height: phoneH,
                    screen: _screen,
                    coins: _coins,
                    toast: _toast,
                    toastError: _toastError,
                    game: widget.game,
                    onTapShop: () => _openApp(_PhoneScreen.shop),
                    onTapMap: _openCampusMap,
                    onTapSantander: () => _openApp(_PhoneScreen.santander),
                    onTapHome: _pressHome,
                    onBuy: _buy,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _PhoneBody extends StatelessWidget {
  const _PhoneBody({
    required this.width,
    required this.height,
    required this.screen,
    required this.coins,
    required this.toast,
    required this.toastError,
    required this.game,
    required this.onTapShop,
    required this.onTapMap,
    required this.onTapSantander,
    required this.onTapHome,
    required this.onBuy,
  });

  final double width;
  final double height;
  final _PhoneScreen screen;
  final int coins;
  final String? toast;
  final bool toastError;
  final HubGame game;
  final VoidCallback onTapShop;
  final VoidCallback onTapMap;
  final VoidCallback onTapSantander;
  final VoidCallback onTapHome;
  final Future<void> Function(ShopItem) onBuy;

  @override
  Widget build(BuildContext context) {
    // Coordenadas proporcionais da tela interna da imagem celular.png
    final screenLeft = width * 0.105;
    final screenTop = height * 0.128;
    final screenW = width * 0.79;
    final screenH = height * 0.742;

    return Stack(
      children: [
        // Moldura e tela base do celular FightCodex
        Positioned.fill(
          child: Image.asset(
            'assets/hub/items/celular.png',
            fit: BoxFit.fill,
            filterQuality: FilterQuality.none,
          ),
        ),
        // Áreas clicáveis na tela inicial sobre os ícones desenhados na imagem
        if (screen == _PhoneScreen.home) ...[
          _HomeHotspot(
            left: width * 0.15,
            top: height * 0.30,
            width: width * 0.33,
            height: height * 0.21,
            hoverColor: const Color(0xFFFFB74D),
            onTap: onTapShop,
          ),
          _HomeHotspot(
            left: width * 0.52,
            top: height * 0.30,
            width: width * 0.33,
            height: height * 0.21,
            hoverColor: const Color(0xFF4DB6AC),
            onTap: onTapMap,
          ),
          _HomeHotspot(
            left: width * 0.15,
            top: height * 0.54,
            width: width * 0.33,
            height: height * 0.21,
            hoverColor: const Color(0xFFEF5350),
            onTap: onTapSantander,
          ),
        ],
        // App LOJA dentro da tela do celular
        if (screen == _PhoneScreen.shop)
          Positioned(
            left: screenLeft,
            top: screenTop,
            width: screenW,
            height: screenH,
            child: _ShopAppView(
              game: game,
              coins: coins,
              toast: toast,
              toastError: toastError,
              onBack: onTapHome,
              onBuy: onBuy,
            ),
          ),
        // App SANTANDER (propaganda) dentro da tela do celular
        if (screen == _PhoneScreen.santander)
          Positioned(
            left: screenLeft,
            top: screenTop,
            width: screenW,
            height: screenH,
            child: _SantanderAdView(onBack: onTapHome),
          ),
        // Botão Home circular na parte inferior do celular
        Positioned(
          left: width * 0.38,
          bottom: height * 0.02,
          width: width * 0.24,
          height: height * 0.09,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTapHome,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ],
    );
  }
}

class _HomeHotspot extends StatefulWidget {
  const _HomeHotspot({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.hoverColor,
    required this.onTap,
  });

  final double left;
  final double top;
  final double width;
  final double height;
  final Color hoverColor;
  final VoidCallback onTap;

  @override
  State<_HomeHotspot> createState() => _HomeHotspotState();
}

class _HomeHotspotState extends State<_HomeHotspot> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: widget.left,
      top: widget.top,
      width: widget.width,
      height: widget.height,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _hovered ? widget.hoverColor : Colors.transparent,
                width: 2,
              ),
              color: _hovered ? widget.hoverColor.withValues(alpha: 0.14) : Colors.transparent,
            ),
          ),
        ),
      ),
    );
  }
}

class _ShopAppView extends StatelessWidget {
  const _ShopAppView({
    required this.game,
    required this.coins,
    required this.toast,
    required this.toastError,
    required this.onBack,
    required this.onBuy,
  });

  final HubGame game;
  final int coins;
  final String? toast;
  final bool toastError;
  final VoidCallback onBack;
  final Future<void> Function(ShopItem) onBuy;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: game.inventory,
      builder: (context, _) {
        final ownedIds = {for (final i in game.inventory.items) i.id};
        return Container(
          color: const Color(0xFF0A1B3B),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Barra superior laranja da Loja
              Container(
                color: const Color(0xFFE67E00),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: onBack,
                        child: Text('<', style: pixelText(10, Colors.white)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('LOJA', style: pixelText(9, Colors.white)),
                    const Spacer(),
                    const PixelCoinIcon(size: 12),
                    const SizedBox(width: 4),
                    Text('$coins', style: pixelText(8.5, const Color(0xFFFFF59D))),
                  ],
                ),
              ),
              if (toast != null)
                Container(
                  color: toastError ? const Color(0xFF7F1D1D) : const Color(0xFF14532D),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    toast!,
                    textAlign: TextAlign.center,
                    style: pixelText(6.5, Colors.white),
                  ),
                ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(6),
                  itemCount: kShopCatalog.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final item = kShopCatalog[index];
                    final owned = !item.isConsumable && ownedIds.contains(item.id);
                    final canAfford = coins >= item.price;
                    return Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF102447),
                        border: Border.all(
                          color: owned ? const Color(0xFF38B764) : const Color(0xFF2D4D82),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            padding: const EdgeInsets.all(3),
                            color: const Color(0xFF060E1F),
                            child: Image.asset(
                              item.icon,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.none,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name.toUpperCase(),
                                  style: pixelText(6.5, Colors.white),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  item.statBadge,
                                  style: pixelText(
                                    6.5,
                                    item.damageBonus > 0 ? const Color(0xFF73EFF7) : const Color(0xFFA7F070),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          MouseRegion(
                            cursor: owned ? SystemMouseCursors.basic : SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: owned ? null : () => onBuy(item),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                                decoration: BoxDecoration(
                                  color: owned
                                      ? const Color(0xFF1B4332)
                                      : (canAfford ? const Color(0xFFE67E00) : const Color(0xFF2A364B)),
                                  border: Border.all(
                                    color: owned
                                        ? const Color(0xFF63C74D)
                                        : (canAfford ? const Color(0xFFFFD54F) : const Color(0xFF475569)),
                                  ),
                                ),
                                child: owned
                                    ? Text('OK', style: pixelText(6.5, const Color(0xFFA7F070)))
                                    : Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const PixelCoinIcon(size: 10),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${item.price}',
                                            style: pixelText(
                                              6.5,
                                              canAfford ? Colors.white : const Color(0xFF94A3B8),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SantanderAdView extends StatelessWidget {
  const _SantanderAdView({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF8E0A0A),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: const Color(0xFFCC0000),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: onBack,
                    child: Text('<', style: pixelText(10, Colors.white)),
                  ),
                ),
                const SizedBox(width: 6),
                Text('ANÚNCIO', style: pixelText(8, const Color(0xFFFFCDD2))),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'SANTANDER',
                    textAlign: TextAlign.center,
                    style: pixelText(11, Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'UNIVERSIDADES PUC',
                    textAlign: TextAlign.center,
                    style: pixelText(7.5, const Color(0xFFFFD54F)),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5C0505),
                      border: Border.all(color: Colors.white54, width: 1.5),
                    ),
                    child: Text(
                      'CONTA UNIVERSITÁRIA ZERO TARIFA NO CAMPUS!\n\n'
                      '*NÃO PARCELAMOS NOTA NA PROVA DO MAX.',
                      textAlign: TextAlign.center,
                      style: pixelText(6.5, Colors.white, height: 1.6),
                    ),
                  ),
                  const SizedBox(height: 16),
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: onBack,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFF330000), width: 2),
                        ),
                        child: Text('FECHAR', style: pixelText(7.5, const Color(0xFFCC0000))),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
