// Catálogo de personagens jogáveis e serviço persistido com o personagem
// selecionado antes de entrar no hub.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlayableCharacter {
  const PlayableCharacter({
    required this.id,
    required this.name,
    required this.role,
    required this.tagline,
    this.combatSpritesheetDir = 'shared/player/spritesheets',
    this.hubWalkDir = 'assetsPuc/player/walk/',
    this.portraitAsset,
    this.npcName,
    this.sheetSlug,
  });

  final String id;
  final String name;
  final String role;
  final String tagline;

  /// Pasta das 16 spritesheets de combate (idle, walk, dash, pulos e ataques).
  final String combatSpritesheetDir;

  /// Pasta das 8 spritesheets de caminhada direcional no Hub da PUC.
  final String hubWalkDir;

  /// Retrato opcional; quando null usa o sprite de combate `idle_east.png`.
  final String? portraitAsset;

  /// Nome exato do NPC no hub, para não duplicar o personagem escolhido no mapa.
  final String? npcName;

  /// Slug em `assets/hub/npcs/<slug>/<slug>_sheet.png` (null para heróis principais).
  final String? sheetSlug;

  bool get isDefaultHero => npcName == null;
}

const List<PlayableCharacter> kPlayableCharacters = [
  PlayableCharacter(
    id: 'hero',
    name: 'Aventureiro',
    role: 'ESCOLHIDO DO FIGHTCODEX',
    tagline: 'O herói clássico de capuz azul-marinho pronto para enfrentar todos os professores da PUC.',
    portraitAsset: 'assets/shared/player/portraits/hero_portrait.png',
    combatSpritesheetDir: 'shared/player/spritesheets',
    hubWalkDir: 'assetsPuc/player/walk/',
  ),
  PlayableCharacter(
    id: 'cavaleiro',
    name: 'Cavaleiro',
    role: 'CAVALEIRO CARMESIM',
    tagline: 'Destemido e veloz com manto carmesim e lâmina rubi, encara qualquer algoritmo na raça.',
    portraitAsset: 'assets/shared/player/portraits/cavaleiro_portrait.png',
    combatSpritesheetDir: 'shared/player_cavaleiro/spritesheets',
    hubWalkDir: 'assetsPuc/player_cavaleiro/walk/',
  ),
  PlayableCharacter(
    id: 'guardia',
    name: 'Guardiã',
    role: 'GUARDIÃ ARCANA',
    tagline: 'Ágil, estratégica e imbatível nas provas, domina código e lâmina cristalina com precisão.',
    portraitAsset: 'assets/shared/player/portraits/guardia_portrait.png',
    combatSpritesheetDir: 'shared/player_guardia/spritesheets',
    hubWalkDir: 'assetsPuc/player_guardia/walk/',
  ),
];

class SelectedCharacterService extends ChangeNotifier {
  SelectedCharacterService._();

  static final SelectedCharacterService instance = SelectedCharacterService._();
  static const String _storageKey = 'player.character.id';

  PlayableCharacter _current = kPlayableCharacters.first;
  PlayableCharacter get current => _current;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString(_storageKey);
      if (id == null) return;
      for (final c in kPlayableCharacters) {
        if (c.id == id) {
          _current = c;
          notifyListeners();
          return;
        }
      }
      _current = kPlayableCharacters.first;
      notifyListeners();
    } catch (_) {}
  }

  void select(PlayableCharacter character) {
    if (_current.id == character.id) return;
    _current = character;
    notifyListeners();
    unawaited(_save());
  }

  void reset() {
    _current = kPlayableCharacters.first;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, _current.id);
    } catch (_) {}
  }
}
