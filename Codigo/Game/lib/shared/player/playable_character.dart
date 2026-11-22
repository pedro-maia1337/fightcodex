// Catálogo de personagens jogáveis (Aventureiro padrão + alunos do campus)
// e serviço persistido com o personagem selecionado antes de entrar no hub.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlayableCharacter {
  const PlayableCharacter({
    required this.id,
    required this.name,
    required this.role,
    required this.tagline,
    this.portraitAsset,
    this.npcName,
    this.sheetSlug,
  });

  final String id;
  final String name;
  final String role;
  final String tagline;

  /// Null para o Aventureiro padrão (usa o retrato animado `idle_east.png`).
  final String? portraitAsset;

  /// Nome exato do NPC no hub, para não duplicar o personagem escolhido no mapa.
  final String? npcName;

  /// Slug em `assets/hub/npcs/<slug>/<slug>_sheet.png` (null para Aventureiro e Ane).
  final String? sheetSlug;

  bool get isDefaultHero => npcName == null;
}

const List<PlayableCharacter> kPlayableCharacters = [
  PlayableCharacter(
    id: 'hero',
    name: 'Aventureiro',
    role: 'ESCOLHIDO DO FIGHTCODEX',
    tagline: 'O herói clássico de capuz pronto para enfrentar todos os professores da PUC.',
  ),
  PlayableCharacter(
    id: 'ane',
    name: 'Ane',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Sempre organizada com seus resumos, circula entre o Prédio 43, a Biblioteca e o DCE.',
    portraitAsset: 'assets/hub/npcs/ane/ane_portrait.png',
    npcName: 'Ane',
  ),
  PlayableCharacter(
    id: 'bruno',
    name: 'Bruno',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Movido a café forte e compilações de primeira no laboratório.',
    portraitAsset: 'assets/hub/npcs/bruno/bruno_portrait.png',
    npcName: 'Bruno',
    sheetSlug: 'bruno',
  ),
  PlayableCharacter(
    id: 'camila',
    name: 'Camila',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Dois cadernos cheios de anotações de AEDS e foco total na biblioteca.',
    portraitAsset: 'assets/hub/npcs/camila/camila_portrait.png',
    npcName: 'Camila',
    sheetSlug: 'camila',
  ),
  PlayableCharacter(
    id: 'daniel_alves',
    name: 'Daniel Alves',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Treinando fundamentos e encarando cada desafio dos professores.',
    portraitAsset: 'assets/hub/npcs/daniel_alves/daniel_alves_portrait.png',
    npcName: 'Daniel Alves',
    sheetSlug: 'daniel_alves',
  ),
  PlayableCharacter(
    id: 'daniel_lacerda',
    name: 'Daniel Lacerda',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Pesquisador de TI4 sempre de olho no mapa do campus.',
    portraitAsset: 'assets/hub/npcs/daniel_lacerda/daniel_lacerda_portrait.png',
    npcName: 'Daniel Lacerda',
    sheetSlug: 'daniel_lacerda',
  ),
  PlayableCharacter(
    id: 'felipe_guerzoni',
    name: 'Felipe Guerzoni',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Caçador profissional de bugs e fã número um do salgado da cantina.',
    portraitAsset: 'assets/hub/npcs/felipe_guerzoni/felipe_guerzoni_portrait.png',
    npcName: 'Felipe Guerzoni',
    sheetSlug: 'felipe_guerzoni',
  ),
  PlayableCharacter(
    id: 'gabriel_nogueira',
    name: 'Gabriel Nogueira',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Focado no build verde do TI4 e explorando cada canto da PUC.',
    portraitAsset: 'assets/hub/npcs/gabriel_nogueira/gabriel_nogueira_portrait.png',
    npcName: 'Gabriel Nogueira',
    sheetSlug: 'gabriel_nogueira',
  ),
  PlayableCharacter(
    id: 'guilherme',
    name: 'Guilherme',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Sempre revisando árvores e grafos entre uma aula e outra.',
    portraitAsset: 'assets/hub/npcs/guilherme/guilherme_portrait.png',
    npcName: 'Guilherme',
    sheetSlug: 'guilherme',
  ),
  PlayableCharacter(
    id: 'hector',
    name: 'Hector',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Chega cedo no laboratório para adiantar os algoritmos do dia.',
    portraitAsset: 'assets/hub/npcs/hector/hector_portrait.png',
    npcName: 'Hector',
    sheetSlug: 'hector',
  ),
  PlayableCharacter(
    id: 'izabel',
    name: 'Izabel',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Adora estudar em grupo e ver o pôr do sol dourado no campus.',
    portraitAsset: 'assets/hub/npcs/izabel/izabel_portrait.png',
    npcName: 'Izabel',
    sheetSlug: 'izabel',
  ),
  PlayableCharacter(
    id: 'izadora',
    name: 'Izadora',
    role: 'ALUNA DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Café reforçado de manhã, slides revisados e resenha no DCE.',
    portraitAsset: 'assets/hub/npcs/izadora/izadora_portrait.png',
    npcName: 'Izadora',
    sheetSlug: 'izadora',
  ),
  PlayableCharacter(
    id: 'kaiky',
    name: 'Kaiky',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Aterrorizado pelas provas dos professores, mas corajoso o bastante pra tentar.',
    portraitAsset: 'assets/hub/npcs/kaiky/kaiky_portrait.png',
    npcName: 'Kaiky',
    sheetSlug: 'kaiky',
  ),
  PlayableCharacter(
    id: 'kayky',
    name: 'Kayky',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'O tranquilo da dupla: encara ponteiros e recursão sem perder a calma.',
    portraitAsset: 'assets/hub/npcs/kayky/kayky_portrait.png',
    npcName: 'Kayky',
    sheetSlug: 'kayky',
  ),
  PlayableCharacter(
    id: 'marcos',
    name: 'Marcos',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Sempre pronto para testar uma ideia nova no laboratório.',
    portraitAsset: 'assets/hub/npcs/marcos/marcos_portrait.png',
    npcName: 'Marcos',
    sheetSlug: 'marcos',
  ),
  PlayableCharacter(
    id: 'mateus_procopio',
    name: 'Mateus Procopio',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Fã da disciplina de grafos e frequentador assíduo do café no Posto.',
    portraitAsset: 'assets/hub/npcs/mateus_procopio/mateus_procopio_portrait.png',
    npcName: 'Mateus Procopio',
    sheetSlug: 'mateus_procopio',
  ),
  PlayableCharacter(
    id: 'pedro_augusto',
    name: 'Pedro Augusto',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Alterna entre o Prédio 41, o laboratório e a cantina todos os dias.',
    portraitAsset: 'assets/hub/npcs/pedro_augusto/pedro_augusto_portrait.png',
    npcName: 'Pedro Augusto',
    sheetSlug: 'pedro_augusto',
  ),
  PlayableCharacter(
    id: 'pedro_italo',
    name: 'Pedro Italo',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Roda o campus inteiro entre o Santander, o Prédio 43 e o DCE.',
    portraitAsset: 'assets/hub/npcs/pedro_italo/pedro_italo_portrait.png',
    npcName: 'Pedro Italo',
    sheetSlug: 'pedro_italo',
  ),
  PlayableCharacter(
    id: 'rafael',
    name: 'Rafael',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Nada traz mais paz do que corrigir aquele último bug e ver tudo verde.',
    portraitAsset: 'assets/hub/npcs/rafael/rafael_portrait.png',
    npcName: 'Rafael',
    sheetSlug: 'rafael',
  ),
  PlayableCharacter(
    id: 'raphael_jamil',
    name: 'Raphael Jamil',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Sempre pronto pra encarar código pesado, provas e os desafios do campus.',
    portraitAsset: 'assets/hub/npcs/raphael_jamil/raphael_jamil_portrait.png',
    npcName: 'Raphael Jamil',
    sheetSlug: 'raphael_jamil',
  ),
  PlayableCharacter(
    id: 'lucas_coelho',
    name: 'Lucas Coelho',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Sempre ligado nos desafios da PUC e pronto pra encarar qualquer boss.',
    portraitAsset: 'assets/hub/npcs/lucas_coelho/lucas_coelho_portrait.png',
    npcName: 'Lucas Coelho',
    sheetSlug: 'lucas_coelho',
  ),
  PlayableCharacter(
    id: 'vitin',
    name: 'Vitin',
    role: 'ALUNO DE CIÊNCIA DA COMPUTAÇÃO',
    tagline: 'Determinado a zerar todas as fases dos professores e dominar o FightCodex!',
    portraitAsset: 'assets/hub/npcs/vitin/vitin_portrait.png',
    npcName: 'Vitin',
    sheetSlug: 'vitin',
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
