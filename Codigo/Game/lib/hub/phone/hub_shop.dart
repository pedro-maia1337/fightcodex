// Catálogo da loja do celular FightCodex e bônus de combate aplicados nas fases de boss.

import '../inventory/hub_inventory.dart';

enum ShopItemKind { sword, potion }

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

  bool get isConsumable => kind == ShopItemKind.potion;

  InventoryItem toInventoryItem() => InventoryItem(
        id: id,
        name: name,
        icon: icon,
        description: '$statBadge • $description',
      );
}

const List<ShopItem> kShopCatalog = [
  ShopItem(
    id: 'shop_pocao_vida',
    name: 'Poção de Vida',
    icon: 'assets/hub/items/pocao_vida.png',
    price: 20,
    statBadge: '+1 VIDA',
    description: 'Use na mochila para ganhar +1 de vida máxima nos bosses.',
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
    id: 'shop_elixir_vida',
    name: 'Elixir de AEDS',
    icon: 'assets/hub/items/elixir_vida.png',
    price: 45,
    statBadge: '+2 VIDA',
    description: 'Use na mochila para ganhar +2 de vida máxima nos bosses.',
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
    description: 'Equipe na mochila para dano máximo contra chefes!',
    kind: ShopItemKind.sword,
    damageBonus: 3,
  ),
];

ShopItem? shopItemById(String id) {
  for (final item in kShopCatalog) {
    if (item.id == id) return item;
  }
  return null;
}

/// Mantém em memória os bônus ativos (espada equipada + poções usadas na mochila).
class PlayerCombatBonuses {
  PlayerCombatBonuses._();

  static final PlayerCombatBonuses instance = PlayerCombatBonuses._();

  int _bonusDamage = 0;
  int _bonusHp = 0;

  int get bonusDamage => _bonusDamage;
  int get bonusHp => _bonusHp;

  /// Atualiza os bônus somente a partir do que foi equipado/usado na mochila.
  void sync({required String? equippedSwordId, required int consumedHpBonus}) {
    final sword = equippedSwordId == null ? null : shopItemById(equippedSwordId);
    _bonusDamage = sword?.damageBonus ?? 0;
    _bonusHp = consumedHpBonus;
  }

  void reset() {
    _bonusDamage = 0;
    _bonusHp = 0;
  }
}
