import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_context_dialog.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_dialog.dart';
import 'package:linked_list_first_phase/hub/indoor/hub_buildings.dart';
import 'package:linked_list_first_phase/hub/quests/hub_quests.dart';
import 'package:linked_list_first_phase/hub/quests/university_task_overlay.dart';
import 'package:linked_list_first_phase/hub/time/hub_time.dart';
import 'package:linked_list_first_phase/hub/time/npc_schedule.dart';
import 'package:linked_list_first_phase/phases/logica/logica_phase.dart';
import 'package:linked_list_first_phase/shared/progression/progression_service.dart';

void main() {
  final sampleQuest = kHubQuests.first;

  group('kTutoringMissions e bloqueio de prova', () {
    test('cada um dos 4 professores tem monitoria em prédio interno válido e aluno existente', () {
      expect(kTutoringMissions.length, 4);
      final buildingLabels = {for (final b in kHubBuildings) b.label.toUpperCase()};
      for (final m in kTutoringMissions) {
        expect(kNpcDialogs[m.professorName], isNotNull);
        expect(kNpcDialogs[m.studentName], isNotNull);
        expect(buildingLabels, contains(m.buildingLabel.toUpperCase()));
        expect(placeNamed(m.buildingLabel), isNotNull);
      }
    });

    test('professor bloqueia a prova enquanto a monitoria obrigatória não for concluída', () {
      final prog = ProgressionService(lembrarNoAparelho: false);
      final base = kNpcDialogs['Felipe Belém']!;
      final mission = tutoringMissionForProfessor('Felipe Belém')!;
      prog.registrarConclusao(logicaPhase.faseId);

      final blocked = resolveNpcDialog(
        npcName: 'Felipe Belém',
        base: base,
        time: const HubTime(day: 0, hour: 9, minute: 0),
        stop: null,
        progression: prog,
        quizPassed: false,
        tutoringDone: false,
        pendingTutoring: mission,
      );
      expect(blocked.options.any((o) => o.action == DialogAction.quiz), isFalse);
      expect(blocked.text, contains(mission.buildingLabel));
      expect(blocked.text, contains(mission.studentName));

      final unlocked = resolveNpcDialog(
        npcName: 'Felipe Belém',
        base: base,
        time: const HubTime(day: 0, hour: 9, minute: 0),
        stop: null,
        progression: prog,
        quizPassed: false,
        tutoringDone: true,
        pendingTutoring: mission,
      );
      expect(unlocked.options.any((o) => o.action == DialogAction.quiz), isTrue);
    });
  });

  group('taskKindForQuest', () {
    test('mapeia missões para os dois estilos de cenas em pixel art (quadro e mesa)', () {
      final kinds = {for (final q in kHubQuests) taskKindForQuest(q)};
      expect(kinds, containsAll(UniversityTaskKind.values));
    });
  });

  group('UniversityTaskDialog (pixel art estilo Aula e Prova)', () {
    testWidgets('Monitoria no Quadro-Negro: protagonista explica, completa giz e colega agradece', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var completed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: UniversityTaskDialog(
            quest: sampleQuest,
            kindOverride: UniversityTaskKind.chalkboardTutor,
            beatenPhaseCount: 1,
            onCancel: () {},
            onCompleted: () => completed = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const Key('task-chalkboard-canvas')), findsOneWidget);
      await tester.tap(find.byKey(const Key('chalk-start-btn')));
      await tester.pump();

      // Lista Encadeada: Passo 1 (opt 0 -> PARA O NÓ 20) e Passo 2 (opt 1 -> PARA O NOVO NÓ 15)
      await tester.tap(find.byKey(const Key('chalk-opt-1-0')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('chalk-opt-2-1')));
      await tester.pump();

      expect(find.text('ENSINADO!'), findsOneWidget);
      await tester.tap(find.byKey(const Key('chalk-finish-btn')));
      await tester.pump();
      expect(completed, isTrue);
    });

    testWidgets('Mesa de Estudos & Caderno: corrige código na folha pautada e entrega caderno', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var completed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: UniversityTaskDialog(
            quest: sampleQuest,
            kindOverride: UniversityTaskKind.deskNotebook,
            beatenPhaseCount: 0,
            onCancel: () {},
            onCompleted: () => completed = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(const Key('task-desk-canvas')), findsOneWidget);
      await tester.tap(find.byKey(const Key('desk-opt-0')));
      await tester.pump();

      expect(find.text('FEITO!'), findsOneWidget);
      await tester.tap(find.byKey(const Key('desk-finish-btn')));
      await tester.pump();
      expect(completed, isTrue);
    });

    testWidgets('botão SAIR na folha do caderno chama onCancel', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var cancelled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: UniversityTaskDialog(
            quest: sampleQuest,
            kindOverride: UniversityTaskKind.deskNotebook,
            onCancel: () => cancelled = true,
            onCompleted: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byKey(const Key('university-task-close')));
      await tester.pump();
      expect(cancelled, isTrue);
    });
  });
}
