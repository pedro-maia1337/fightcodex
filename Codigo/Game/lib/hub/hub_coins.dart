import 'dart:async';

import 'package:flutter/material.dart';

import '../settings/settings_widgets.dart';
import '../shared/database/quiz_repository.dart';
import '../shared/hud/coin_icon.dart';
import '../shared/sync/sync_service.dart';
import '../sobre/sobre_assets.dart';

class HubCoins extends StatefulWidget {
  const HubCoins({super.key, this.repository = const PerfilRepository(), this.sync});

  final PerfilRepository repository;
  final SyncService? sync;

  @override
  State<HubCoins> createState() => _HubCoinsState();
}

class _HubCoinsState extends State<HubCoins> {
  late final SyncService _sync = widget.sync ?? SyncService.instance;
  int? _saldo;

  @override
  void initState() {
    super.initState();
    _sync.addListener(_carregar);
    PerfilRepository.saldoAtualizado.addListener(_carregar);
    _carregar();
  }

  @override
  void dispose() {
    _sync.removeListener(_carregar);
    PerfilRepository.saldoAtualizado.removeListener(_carregar);
    super.dispose();
  }

  void _carregar() {
    unawaited(
      widget.repository.saldo().then((saldo) {
        if (mounted && saldo != _saldo) setState(() => _saldo = saldo);
      }, onError: (Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saldo = _saldo ?? 0;
    return Semantics(
      label: '$saldo moedas',
      child: SizedBox(
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Positioned.fill(
              child: PixelNineSlice(
                image: SobreAssets.avatarFrame,
                centerSlice: Rect.fromLTWH(16, 16, 64, 64),
                spriteScale: 0.5,
                fill: SettingsColors.capFill,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PixelCoinIcon(size: 22),
                  const SizedBox(width: 10),
                  Text(
                    '$saldo',
                    key: const Key('hub-coins'),
                    style: pixelText(14, SettingsColors.text),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
