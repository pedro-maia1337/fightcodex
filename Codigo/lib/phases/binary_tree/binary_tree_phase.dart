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
);
