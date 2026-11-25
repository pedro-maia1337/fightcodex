// Catálogo de personagens jogáveis e serviço persistido com o personagem
// selecionado antes de entrar no hub.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../save/save_slot_service.dart';

class HubDirectionalSheetLayout {
  const HubDirectionalSheetLayout({
    required this.frameSize,
    required this.walkFrames,
    required this.bodyH,
    required this.footY,
    this.stepTime = 0.1,
  });

  final double frameSize;
  final int walkFrames;
  final double bodyH;
  final double footY;
  final double stepTime;
}

class PlayableCharacter {
  const PlayableCharacter({
    required this.id,
    required this.name,
    required this.role,
    required this.tagline,
    this.combatSpritesheetDir = 'shared/player/spritesheets',
    this.hubWalkDir = 'assetsPuc/player/walk/',
    this.hubStudentSheetPath,
    this.hubStudentDirectionalLayout,
    this.portraitAsset,
    this.npcName,
    this.sheetSlug,
  });

  final String id;
  final String name;
  final String role;
  final String tagline;

  /// Pasta das 16 spritesheets de combate (forma heróica nas batalhas contra bosses).
  final String combatSpritesheetDir;

  /// Pasta das 8 spritesheets de caminhada direcional (fallback).
  final String hubWalkDir;

  /// Spritesheet 4x3 (192x288) da versão estudante usada no campus (Hub).
  final String? hubStudentSheetPath;

  final HubDirectionalSheetLayout? hubStudentDirectionalLayout;

  /// Retrato de exibição (seleção de personagem, diálogos e cutscenes).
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
    name: 'Thiago',
    role: 'ESTUDANTE • AVENTUREIRO',
    tagline:
        'Estudante dedicado de Ciência da Computação que desperta como o Aventureiro ao enfrentar os chefes da PUC.',
    portraitAsset: 'assets/hub/students/thiago_portrait.png',
    hubStudentSheetPath: 'students/thiago_sheet.png',
    hubStudentDirectionalLayout: HubDirectionalSheetLayout(
      frameSize: 96,
      walkFrames: 6,
      bodyH: 63,
      footY: 80,
    ),
    combatSpritesheetDir: 'shared/player/spritesheets',
    hubWalkDir: 'assetsPuc/player/walk/',
  ),
  PlayableCharacter(
    id: 'cavaleiro',
    name: 'Arthur',
    role: 'ESTUDANTE • CAVALEIRO',
    tagline:
        'Calouro destemido e competitivo que se transforma no Cavaleiro Carmesim nas arenas contra os chefes.',
    portraitAsset: 'assets/hub/students/arthur_portrait.png',
    hubStudentSheetPath: 'students/arthur_sheet.png',
    hubStudentDirectionalLayout: HubDirectionalSheetLayout(
      frameSize: 96,
      walkFrames: 6,
      bodyH: 62,
      footY: 79,
    ),
    combatSpritesheetDir: 'shared/player_cavaleiro/spritesheets',
    hubWalkDir: 'assetsPuc/player_cavaleiro/walk/',
  ),
  PlayableCharacter(
    id: 'guardia',
    name: 'Sofia',
    role: 'ESTUDANTE • GUARDIÃ',
    tagline:
        'Estrategista brilhante nas provas que assume a forma da Guardiã Arcana com lâmina cristalina contra os chefes.',
    portraitAsset: 'assets/hub/students/sofia_portrait.png',
    hubStudentSheetPath: 'students/sofia_sheet.png',
    hubStudentDirectionalLayout: HubDirectionalSheetLayout(
      frameSize: 96,
      walkFrames: 6,
      bodyH: 66,
      footY: 81,
    ),
    combatSpritesheetDir: 'shared/player_guardia/spritesheets',
    hubWalkDir: 'assetsPuc/player_guardia/walk/',
  ),
];

class SelectedCharacterService extends ChangeNotifier {
  SelectedCharacterService._();

  static final SelectedCharacterService instance = SelectedCharacterService._();
  static const String _storageKey = 'player.character.id';

  String get _scopedKey => SaveSlotService.instance.key(_storageKey);

  PlayableCharacter _current = kPlayableCharacters.first;
  PlayableCharacter get current => _current;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString(_scopedKey);
      if (id == null) {
        _current = kPlayableCharacters.first;
        notifyListeners();
        return;
      }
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

  Future<void> selectAndSave(PlayableCharacter character) async {
    _current = character;
    notifyListeners();
    await _save();
  }

  void reset() {
    _current = kPlayableCharacters.first;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_scopedKey, _current.id);
    } catch (_) {}
  }
}
