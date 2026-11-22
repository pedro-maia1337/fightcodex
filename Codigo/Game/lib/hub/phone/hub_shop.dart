// Catálogo da loja do celular FightCodex e bônus de combate/mobilidade
// (espada equipada, poções permanentes de vida e poções temporárias com timer).

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../inventory/hub_inventory.dart';

enum ShopItemKind { sword, potion }

enum TimedBuffKind { speed, jump, fury, shield }

class ShopItem {
  const ShopItem({
    required this.id,
    required this.name,
    required this.icon,
    required this.price,
    required this.statBadge,
    required this.description,
    required this.kind,
    this.damageBonus = 0,
    this.hpBonus = 0,
    this.buffKind,
    this.buffDurationSeconds = 0,
    this.shieldCharges = 0,
  });

  final String id;
  final String name;
  final String icon;
  final int price;
  final String statBadge;
  final String description;
  final ShopItemKind kind;
  final int damageBonus;
  final int hpBonus;
  final TimedBuffKind? buffKind;
  final int buffDurationSeconds;
  final int shieldCharges;

  bool get isConsumable => kind == ShopItemKind.potion;
  bool get isTimedBuff => buffKind != null;

  InventoryItem toInventoryItem() => InventoryItem(
        id: id,
        name: name,
        icon: icon,
        description: '$statBadge • $description',
      );
}

const List<ShopItem> kShopCatalog = [
  ShopItem(
    id: 'shop_pocao_velocidade',
    name: 'Poção de Velocidade',
    icon: 'assets/hub/items/pocao_velocidade.png',
    price: 15,
    statBadge: '+35% VEL • 20s',
    description: 'Use na mochila para correr 35% mais rápido por 20s no campus e nos bosses.',
    kind: ShopItemKind.potion,
    buffKind: TimedBuffKind.speed,
    buffDurationSeconds: 20,
  ),
  ShopItem(
    id: 'shop_pocao_pulo',
    name: 'Poção de Pulo',
    icon: 'assets/hub/items/pocao_pulo.png',
    price: 15,
    statBadge: '+22% PULO • 20s',
    description: 'Use na mochila para pular 22% mais alto por 20s nas lutas contra bosses.',
    kind: ShopItemKind.potion,
    buffKind: TimedBuffKind.jump,
    buffDurationSeconds: 20,
  ),
  ShopItem(
    id: 'shop_pocao_vida',
    name: 'Poção de Vida',
    icon: 'assets/hub/items/pocao_vida.png',
    price: 20,
    statBadge: '+1 VIDA',
    description: 'Use na mochila para curar em batalha ou ganhar +1 de vida máxima.',
    kind: ShopItemKind.potion,
    hpBonus: 1,
  ),
  ShopItem(
    id: 'shop_espada_ferro',
    name: 'Espada de Ferro',
    icon: 'assets/hub/items/espada_ferro.png',
    price: 25,
    statBadge: '+1 DANO',
    description: 'Equipe na mochila para causar +1 de dano nos bosses.',
    kind: ShopItemKind.sword,
    damageBonus: 1,
  ),
  ShopItem(
    id: 'shop_pocao_furia',
    name: 'Poção de Fúria',
    icon: 'assets/hub/items/pocao_furia.png',
    price: 25,
    statBadge: '+2 DANO • 15s',
    description: 'Use na mochila para somar +2 de dano extra por 15s (acumula com a espada!).',
    kind: ShopItemKind.potion,
    buffKind: TimedBuffKind.fury,
    buffDurationSeconds: 15,
  ),
  ShopItem(
    id: 'shop_pocao_escudo',
    name: 'Poção de Escudo',
    icon: 'assets/hub/items/pocao_escudo.png',
    price: 30,
    statBadge: 'ESCUDO 2x • 25s',
    description: 'Use na mochila para bloquear os próximos 2 ataques de boss por até 25s.',
    kind: ShopItemKind.potion,
    buffKind: TimedBuffKind.shield,
    buffDurationSeconds: 25,
    shieldCharges: 2,
  ),
  ShopItem(
    id: 'shop_elixir_vida',
    name: 'Elixir de AEDS',
    icon: 'assets/hub/items/elixir_vida.png',
    price: 45,
    statBadge: '+2 VIDA',
    description: 'Use na mochila para curar 2 corações em batalha ou ganhar +2 de vida máxima.',
    kind: ShopItemKind.potion,
    hpBonus: 2,
  ),
  ShopItem(
    id: 'shop_espada_grafos',
    name: 'Lâmina de Grafos',
    icon: 'assets/hub/items/espada_grafos.png',
    price: 55,
    statBadge: '+2 DANO',
    description: 'Equipe na mochila para causar +2 de dano nos bosses.',
    kind: ShopItemKind.sword,
    damageBonus: 2,
  ),
  ShopItem(
    id: 'shop_espada_lendaria',
    name: 'Espada Codex',
    icon: 'assets/hub/items/espada_lendaria.png',
    price: 95,
    statBadge: '+3 DANO',
    description: 'Equipe na mochila para causar +3 de dano contra chefes!',
    kind: ShopItemKind.sword,
    damageBonus: 3,
  ),
  ShopItem(
    id: 'shop_espada_quantica',
    name: 'Lâmina Quântica',
    icon: 'assets/hub/items/espada_quantica.png',
    price: 135,
    statBadge: '+4 DANO',
    description: 'Espada lendária de plasma! Equipe na mochila para dano máximo (+4).',
    kind: ShopItemKind.sword,
    damageBonus: 4,
  ),
];

ShopItem? shopItemById(String id) {
  for (final item in kShopCatalog) {
    if (item.id == id) return item;
  }
  return null;
}

/// Mantém em memória os bônus ativos (espada equipada, vida máxima e poções temporárias).
class PlayerCombatBonuses extends ChangeNotifier {
  PlayerCombatBonuses._();

  static final PlayerCombatBonuses instance = PlayerCombatBonuses._();

  int _swordDamage = 0;
  int _bonusHp = 0;

  DateTime? _speedUntil;
  DateTime? _jumpUntil;
  DateTime? _furyUntil;
  DateTime? _shieldUntil;
  int _shieldCharges = 0;
  Timer? _ticker;

  int get bonusDamage => _swordDamage + (furyRemainingSeconds > 0 ? 2 : 0);
  int get bonusHp => _bonusHp;

  int _remaining(DateTime? until) {
    if (until == null) return 0;
    final secs = until.difference(DateTime.now()).inSeconds;
    return secs > 0 ? secs : 0;
  }

  int get speedRemainingSeconds => _remaining(_speedUntil);
  int get jumpRemainingSeconds => _remaining(_jumpUntil);
  int get furyRemainingSeconds => _remaining(_furyUntil);
  int get shieldRemainingSeconds => _shieldCharges > 0 ? _remaining(_shieldUntil) : 0;
  int get shieldCharges => shieldRemainingSeconds > 0 ? _shieldCharges : 0;

  double get speedMultiplier => speedRemainingSeconds > 0 ? 1.35 : 1.0;
  double get jumpMultiplier => jumpRemainingSeconds > 0 ? 1.22 : 1.0;

  bool get hasAnyTimedBuff =>
      speedRemainingSeconds > 0 ||
      jumpRemainingSeconds > 0 ||
      furyRemainingSeconds > 0 ||
      shieldCharges > 0;

  /// Ativa ou renova uma poção temporária.
  void activateTimedBuff(TimedBuffKind kind, int durationSeconds, {int shieldCharges = 2}) {
    final until = DateTime.now().add(Duration(seconds: durationSeconds));
    switch (kind) {
      case TimedBuffKind.speed:
        _speedUntil = until;
      case TimedBuffKind.jump:
        _jumpUntil = until;
      case TimedBuffKind.fury:
        _furyUntil = until;
      case TimedBuffKind.shield:
        _shieldUntil = until;
        _shieldCharges = shieldCharges;
    }
    _ensureTicker();
    notifyListeners();
  }

  /// Consome 1 carga do escudo ao levar golpe de boss. Retorna `true` se bloqueou.
  bool consumeShieldHit() {
    if (shieldCharges <= 0) return false;
    _shieldCharges--;
    if (_shieldCharges <= 0) {
      _shieldCharges = 0;
      _shieldUntil = null;
    }
    notifyListeners();
    return true;
  }

  void _ensureTicker() {
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!hasAnyTimedBuff) {
        _ticker?.cancel();
        _ticker = null;
      }
      notifyListeners();
    });
  }

  /// Atualiza os bônus somente a partir do que foi equipado/usado na mochila.
  void sync({required String? equippedSwordId, required int consumedHpBonus}) {
    final sword = equippedSwordId == null ? null : shopItemById(equippedSwordId);
    _swordDamage = sword?.damageBonus ?? 0;
    _bonusHp = consumedHpBonus;
    notifyListeners();
  }

  void reset() {
    _swordDamage = 0;
    _bonusHp = 0;
    _speedUntil = null;
    _jumpUntil = null;
    _furyUntil = null;
    _shieldUntil = null;
    _shieldCharges = 0;
    _ticker?.cancel();
    _ticker = null;
    notifyListeners();
  }
}
