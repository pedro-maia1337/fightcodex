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

enum _PhoneScreen { home, shop, elaspp, comp, verde }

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
    final currentSaldo = await widget.game.perfilRepository.saldo();
    if (currentSaldo < item.price) {
      if (mounted) setState(() => _coins = currentSaldo);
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
    final spent = await widget.game.perfilRepository.gastarSaldo(item.price);
    if (!spent) {
      await _refreshCoins();
      UiSounds.instance.play(UiSound.error);
      if (mounted) {
        setState(() {
          _toast = 'MOEDAS INSUFICIENTES!';
          _toastError = true;
        });
      }
      return;
    }
    UiSounds.instance.play(UiSound.confirm);
    await _refreshCoins();
    if (mounted) {
      setState(() {
        _toast = item.isTimedBuff
            ? 'NA MOCHILA: USE PARA ATIVAR O EFEITO!'
            : item.isConsumable
                ? 'NA MOCHILA: USE PARA GANHAR VIDA!'
                : 'NA MOCHILA: EQUIPE A ESPADA!';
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
            final phoneH = math.min(box.maxHeight * 0.80, 460.0).clamp(230.0, 460.0);
            final phoneW = phoneH * 0.56;
            final hiddenOffset = phoneH + 36;

            return Stack(
              children: [
                Positioned(
                  right: 16,
                  bottom: 10 - (1 - t) * hiddenOffset,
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
                    onTapComp: () => _openApp(_PhoneScreen.comp),
                    onTapElaspp: () => _openApp(_PhoneScreen.elaspp),
                    onTapVerde: () => _openApp(_PhoneScreen.verde),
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
    required this.onTapComp,
    required this.onTapElaspp,
    required this.onTapVerde,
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
  final VoidCallback onTapComp;
  final VoidCallback onTapElaspp;
  final VoidCallback onTapVerde;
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
          // Cobre o espaço inferior (onde ficava o Santander na imagem base) com a grade COMP + ELAS++
          Positioned(
            left: screenLeft,
            top: height * 0.525,
            width: screenW,
            height: height * 0.34,
            child: ColoredBox(
              color: const Color(0xFF0A234E),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: width * 0.04, vertical: height * 0.025),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: height * 0.21,
                        child: _PixelLogoAppTile(
                          assetPath: 'assets/hub/items/logo_aperture.png',
                          label: 'COMP',
                          borderColor: const Color(0xFF3B82F6),
                          bgColor: const Color(0xFF06122E),
                          onTap: onTapComp,
                        ),
                      ),
                    ),
                    SizedBox(width: width * 0.03),
                    Expanded(
                      child: SizedBox(
                        height: height * 0.21,
                        child: _PixelLogoAppTile(
                          assetPath: 'assets/hub/items/logo_elaspp.png',
                          label: 'ELAS++',
                          borderColor: const Color(0xFFE91E63),
                          bgColor: const Color(0xFFFDF2F8),
                          onTap: onTapElaspp,
                        ),
                      ),
                    ),
                    SizedBox(width: width * 0.03),
                    Expanded(
                      child: SizedBox(
                        height: height * 0.21,
                        child: _PixelLogoAppTile(
                          key: const Key('hub-phone-verde'),
                          assetPath: 'assets/hub/items/logo_verde.png',
                          label: 'VERDE',
                          borderColor: const Color(0xFF22C55E),
                          bgColor: const Color(0xFF166534),
                          smooth: true,
                          onTap: onTapVerde,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
        // App ELAS++ (propaganda) dentro da tela do celular
        if (screen == _PhoneScreen.elaspp)
          Positioned(
            left: screenLeft,
            top: screenTop,
            width: screenW,
            height: screenH,
            child: _PartnerAdView(
              logoPath: 'assets/hub/items/logo_elaspp.png',
              title: 'ELAS++',
              subtitle: 'MULHERES NA COMPUTAÇÃO',
              body: 'PROJETO DE INCENTIVO E COMUNIDADE TECH NA PUC MINAS!\n\n'
                  'OFICINAS, EVENTOS E MUITO CÓDIGO NO CAMPUS!',
              bgColor: const Color(0xFF4A0A2E),
              headerColor: const Color(0xFFC2185B),
              cardColor: const Color(0xFF33061F),
              accentColor: const Color(0xFFF48FB1),
              onBack: onTapHome,
            ),
          ),
        // App COMP (propaganda) dentro da tela do celular
        if (screen == _PhoneScreen.comp)
          Positioned(
            left: screenLeft,
            top: screenTop,
            width: screenW,
            height: screenH,
            child: _PartnerAdView(
              logoPath: 'assets/hub/items/logo_aperture.png',
              title: 'COMP',
              subtitle: 'CIÊNCIA DA COMPUTAÇÃO • PUC',
              body: 'INOVAÇÃO, PROJETOS E DESAFIOS DE ALGORITMOS NO CAMPUS!\n\n'
                  'PARTICIPE DOS EVENTOS DE COMPUTAÇÃO DA PUC!',
              bgColor: const Color(0xFF06122E),
              headerColor: const Color(0xFF1D4ED8),
              cardColor: const Color(0xFF0B1F4D),
              accentColor: const Color(0xFF60A5FA),
              onBack: onTapHome,
            ),
          ),
        if (screen == _PhoneScreen.verde)
          Positioned(
            left: screenLeft,
            top: screenTop,
            width: screenW,
            height: screenH,
            child: _PartnerAdView(
              logoPath: 'assets/hub/items/logo_verde_wordmark.png',
              logoSize: const Size(120, 34),
              smoothLogo: true,
              headerLabel: 'APP',
              title: 'VERDE',
              subtitle: 'DESAFIOS DE PROGRAMAÇÃO • PUC MINAS',
              body: 'O LEETCODE INSTITUCIONAL DO ICEI!\n\n'
                  'RESOLVA PROBLEMAS DE ALGORITMOS, ENVIE SEU CÓDIGO E TREINE PARA AS PROVAS.\n\n'
                  'VERDE.ICEI.PUCMINAS.BR',
              bgColor: const Color(0xFF052E16),
              headerColor: const Color(0xFF15803D),
              cardColor: const Color(0xFF0B3D20),
              accentColor: const Color(0xFF86EFAC),
              onBack: onTapHome,
            ),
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

class _PixelLogoAppTile extends StatelessWidget {
  const _PixelLogoAppTile({
    super.key,
    required this.assetPath,
    required this.label,
    required this.borderColor,
    required this.bgColor,
    required this.onTap,
    this.smooth = false,
  });

  final String assetPath;
  final String label;
  final Color borderColor;
  final Color bgColor;
  final VoidCallback onTap;
  final bool smooth;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: bgColor,
                    border: Border.all(color: const Color(0xFF0A0F1D), width: 2.5),
                    boxShadow: [
                      BoxShadow(color: borderColor.withValues(alpha: 0.45), blurRadius: 4),
                    ],
                  ),
                  child: Image.asset(
                    assetPath,
                    fit: BoxFit.contain,
                    filterQuality: smooth ? FilterQuality.medium : FilterQuality.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: pixelText(6.5, Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartnerAdView extends StatelessWidget {
  const _PartnerAdView({
    required this.logoPath,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.bgColor,
    required this.headerColor,
    required this.cardColor,
    required this.accentColor,
    required this.onBack,
    this.logoSize = const Size(54, 54),
    this.smoothLogo = false,
    this.headerLabel = 'PROPAGANDA',
  });

  final String logoPath;
  final String title;
  final String subtitle;
  final String body;
  final Color bgColor;
  final Color headerColor;
  final Color cardColor;
  final Color accentColor;
  final VoidCallback onBack;
  final Size logoSize;
  final bool smoothLogo;
  final String headerLabel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final s = (box.maxHeight / 320.0).clamp(0.58, 1.0);
        return ClipRect(
          child: Container(
            color: bgColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onBack,
                    child: Container(
                      color: headerColor,
                      padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 6 * s),
                      child: Row(
                        children: [
                          Text('<', style: pixelText(math.max(9 * s, 7), Colors.white)),
                          SizedBox(width: 6 * s),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(headerLabel, style: pixelText(math.max(7.5 * s, 6), Colors.white)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(8 * s, 8 * s, 8 * s, 6 * s),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          logoPath,
                          width: logoSize.width * s,
                          height: logoSize.height * s,
                          fit: BoxFit.contain,
                          filterQuality: smoothLogo ? FilterQuality.medium : FilterQuality.none,
                        ),
                        SizedBox(height: 6 * s),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: pixelText(math.max(9.5 * s, 7), Colors.white),
                          ),
                        ),
                        SizedBox(height: 3 * s),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: pixelText(math.max(6.0 * s, 5.0), accentColor),
                        ),
                        SizedBox(height: 8 * s),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(6 * s),
                          decoration: BoxDecoration(
                            color: cardColor,
                            border: Border.all(color: accentColor, width: 1.5),
                          ),
                          child: Text(
                            body,
                            textAlign: TextAlign.center,
                            style: pixelText(math.max(5.8 * s, 4.8), Colors.white, height: 1.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(10 * s, 2 * s, 10 * s, 8 * s),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onBack,
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(vertical: 7 * s),
                        decoration: BoxDecoration(
                          color: headerColor,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: Text(
                          'FECHAR',
                          textAlign: TextAlign.center,
                          style: pixelText(math.max(7.2 * s, 6.0), Colors.white).copyWith(shadows: const []),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
