import '../../shared/phases/phase_definition.dart';
import 'binary_tree_assets.dart';
import 'binary_tree_game.dart';

const PhaseDefinition binaryTreePhase = PhaseDefinition(
  id: 'binary_tree',
  title: 'Árvore Binária',
  bossName: '(boss ainda não definido)',
  assetRoot: binaryTreeAssetRoot,
  levelConfigPath: binaryTreeLevelConfigPath,
  createGame: BinaryTreeGame.new,
  faseId: 'a7c2e9d4-1f6b-4c3a-8e57-9d0b2f4a6c18',
  // "Fúria Contida", cadastrada em V16__insert_conquista_arvore_binaria.sql.
  achievementId: '79e72daa-af8b-4a95-b558-2e3d29a1f3fe',
);
