// Mochila do jogador: guarda apenas os itens atualmente carregados
// (itens de missão em mãos + itens comprados futuramente na loja).

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/save/save_slot_service.dart';
import '../phone/hub_shop.dart';

class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.name,
    required this.icon,
    required this.description,
    this.quantity = 1,
    this.isQuestItem = false,
  });

  final String id;
  final String name;
  final String icon;
  final String description;
  final int quantity;
  final bool isQuestItem;

  InventoryItem copyWith({int? quantity}) => InventoryItem(
        id: id,
        name: name,
        icon: icon,
        description: description,
        quantity: quantity ?? this.quantity,
        isQuestItem: isQuestItem,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'description': description,
        'quantity': quantity,
      };

  static InventoryItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'] as String?;
    final name = raw['name'] as String?;
    final icon = raw['icon'] as String?;
    final description = raw['description'] as String?;
    final quantity = (raw['quantity'] as num?)?.toInt() ?? 1;
    if (id == null || name == null || icon == null || description == null || quantity <= 0) {
      return null;
    }
    return InventoryItem(
      id: id,
      name: name,
      icon: icon,
      description: description,
      quantity: quantity,
    );
  }
}

/// Gerencia os itens na mochila, a espada equipada e as poções já usadas.
class HubInventoryService extends ChangeNotifier {
  HubInventoryService({this.persist = true});

  static final HubInventoryService instance = HubInventoryService();

  static const int kBackpackCapacity = 12;
  static const int kMaxBonusHp = 5;
  static const String _storageKey = 'hub.inventory.items';
  static const String _equippedKey = 'hub.inventory.equipped_sword';
  static const String _consumedHpKey = 'hub.inventory.consumed_hp';

  String get _scopedStorageKey => SaveSlotService.instance.key(_storageKey);
  String get _scopedEquippedKey => SaveSlotService.instance.key(_equippedKey);
  String get _scopedConsumedHpKey => SaveSlotService.instance.key(_consumedHpKey);

  final bool persist;
  final List<InventoryItem> _items = [];
  String? _equippedSwordId;
  int _consumedHpBonus = 0;

  List<InventoryItem> get items => List.unmodifiable(_items);
  String? get equippedSwordId => _equippedSwordId;
  int get consumedHpBonus => _consumedHpBonus;
  bool isEquipped(String id) => _equippedSwordId == id;

  void _syncBonuses() {
    PlayerCombatBonuses.instance.sync(
      equippedSwordId: _equippedSwordId,
      consumedHpBonus: _consumedHpBonus,
    );
  }

  Future<void> load() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _items.clear();
      final raw = prefs.getString(_scopedStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _items.addAll(decoded.map(InventoryItem.fromJson).whereType<InventoryItem>());
        }
      }
      final savedSword = prefs.getString(_scopedEquippedKey);
      _equippedSwordId =
          savedSword != null && _items.any((e) => e.id == savedSword) ? savedSword : null;
      _consumedHpBonus = (prefs.getInt(_scopedConsumedHpKey) ?? 0).clamp(0, kMaxBonusHp);
      _syncBonuses();
      notifyListeners();
    } catch (_) {}
  }

  /// Adiciona um item (ex.: comprado na loja). Empilha se o mesmo [id] já existir.
  bool addItem(InventoryItem item) {
    final idx = _items.indexWhere((e) => e.id == item.id);
    if (idx >= 0) {
      _items[idx] = _items[idx].copyWith(quantity: _items[idx].quantity + item.quantity);
      notifyListeners();
      unawaited(_save());
      return true;
    }
    if (_items.length >= kBackpackCapacity) return false;
    _items.add(item);
    notifyListeners();
    unawaited(_save());
    return true;
  }

  /// Equipa/desequipa uma espada ou consome uma poção da mochila.
  /// Poções só podem ser usadas durante batalhas contra bosses
  /// ([allowPotions] verdadeiro ou [onHealInBattle] informado).
  /// Quando [onHealInBattle] é informado, a poção de vida cura a vida atual
  /// imediatamente; se já estiver cheia, aumenta a vida máxima.
  /// Retorna `(ok, mensagem)` para feedback imediato na UI.
  (bool, String) useOrEquip(
    String id, {
    int Function(int amount)? onHealInBattle,
    bool allowPotions = false,
  }) {
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx < 0) return (false, 'ITEM NÃO ENCONTRADO.');
    final shop = shopItemById(id);
    if (shop == null) return (false, 'ESTE ITEM NÃO PODE SER USADO.');

    if (shop.kind == ShopItemKind.sword) {
      if (_equippedSwordId == id) {
        _equippedSwordId = null;
        _syncBonuses();
        notifyListeners();
        unawaited(_save());
        return (true, 'ESPADA DESEQUIPADA.');
      }
      _equippedSwordId = id;
      _syncBonuses();
      notifyListeners();
      unawaited(_save());
      return (true, '${shop.name.toUpperCase()} EQUIPADA (${shop.statBadge})!');
    }

    final canUsePotions = allowPotions || onHealInBattle != null;
    if (!canUsePotions) {
      return (false, 'POÇÕES SÓ PODEM SER USADAS EM COMBATE!');
    }

    // Poção de efeito temporário (velocidade, pulo, fúria ou escudo).
    if (shop.isTimedBuff) {
      final kind = shop.buffKind!;
      PlayerCombatBonuses.instance.activateTimedBuff(
        kind,
        shop.buffDurationSeconds,
        shieldCharges: shop.shieldCharges > 0 ? shop.shieldCharges : 2,
      );
      removeItem(id, quantity: 1);
      final msg = switch (kind) {
        TimedBuffKind.speed => 'VELOCIDADE +35% ATIVA POR ${shop.buffDurationSeconds}s!',
        TimedBuffKind.jump => 'PULO +22% ATIVO POR ${shop.buffDurationSeconds}s!',
        TimedBuffKind.fury => 'FÚRIA +2 DANO ATIVA POR ${shop.buffDurationSeconds}s!',
        TimedBuffKind.shield => 'ESCUDO (${shop.shieldCharges}x) ATIVO POR ${shop.buffDurationSeconds}s!',
      };
      return (true, msg);
    }

    // Poção consumível em combate: cura a vida atual primeiro!
    if (onHealInBattle != null) {
      final healed = onHealInBattle(shop.hpBonus);
      if (healed > 0) {
        removeItem(id, quantity: 1);
        return (true, '+$healed VIDA RECUPERADA!');
      }
      if (_consumedHpBonus >= kMaxBonusHp) {
        return (false, 'VIDA JÁ ESTÁ NO MÁXIMO!');
      }
      final nextHp = (_consumedHpBonus + shop.hpBonus).clamp(0, kMaxBonusHp);
      final gained = nextHp - _consumedHpBonus;
      _consumedHpBonus = nextHp;
      removeItem(id, quantity: 1);
      onHealInBattle(gained);
      return (true, '+$gained VIDA MÁXIMA APLICADA!');
    }

    // Poção consumível no hub: aumenta vida máxima até o limite.
    if (_consumedHpBonus >= kMaxBonusHp) {
      return (false, 'VIDA MÁXIMA JÁ ESTÁ NO LIMITE (+$kMaxBonusHp)!');
    }
    final nextHp = (_consumedHpBonus + shop.hpBonus).clamp(0, kMaxBonusHp);
    final gained = nextHp - _consumedHpBonus;
    _consumedHpBonus = nextHp;
    removeItem(id, quantity: 1);
    return (true, '+$gained VIDA MÁXIMA APLICADA!');
  }

  /// Remove [quantity] unidades de um item da mochila.
  bool removeItem(String id, {int quantity = 1}) {
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx < 0 || quantity <= 0) return false;
    final next = _items[idx].quantity - quantity;
    if (next <= 0) {
      _items.removeAt(idx);
      if (_equippedSwordId == id) _equippedSwordId = null;
    } else {
      _items[idx] = _items[idx].copyWith(quantity: next);
    }
    _syncBonuses();
    notifyListeners();
    unawaited(_save());
    return true;
  }

  Future<void> clearAll() async {
    _items.clear();
    _equippedSwordId = null;
    _consumedHpBonus = 0;
    PlayerCombatBonuses.instance.reset();
    notifyListeners();
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_scopedStorageKey);
      await prefs.remove(_scopedEquippedKey);
      await prefs.remove(_scopedConsumedHpKey);
    } catch (_) {}
  }

  Future<void> _save() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_scopedStorageKey, jsonEncode(_items.map((e) => e.toJson()).toList()));
      if (_equippedSwordId == null) {
        await prefs.remove(_scopedEquippedKey);
      } else {
        await prefs.setString(_scopedEquippedKey, _equippedSwordId!);
      }
      await prefs.setInt(_scopedConsumedHpKey, _consumedHpBonus);
    } catch (_) {}
  }
}
