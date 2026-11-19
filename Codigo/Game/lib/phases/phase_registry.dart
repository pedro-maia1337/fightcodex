import '../shared/phases/phase_definition.dart';
import 'binary_tree/binary_tree_phase.dart';
import 'grafos/grafos_phase.dart';
import 'linked_list/linked_list_phase.dart';
import 'logica/logica_phase.dart';

/// Every playable phase, in the order the game presents them.
///
/// Adding a phase = adding its `PhaseDefinition` here (see
/// `docs/ESTRUTURA.md`). Nothing under `lib/shared/` changes.
const List<PhaseDefinition> phaseRegistry = [
  logicaPhase,
  linkedListPhase,
  binaryTreePhase,
  grafosPhase,
];

/// Looks a phase up by [PhaseDefinition.id].
PhaseDefinition phaseById(String id) =>
    phaseRegistry.firstWhere((phase) => phase.id == id);

List<({String id, String nome})> get campanhaPadrao => [
      for (final phase in phaseRegistry) (id: phase.faseId, nome: phase.title),
    ];
