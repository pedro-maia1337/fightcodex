import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_context_dialog.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_dialog.dart';
import 'package:linked_list_first_phase/hub/time/hub_time.dart';
import 'package:linked_list_first_phase/hub/time/npc_schedule.dart';
import 'package:linked_list_first_phase/phases/linked_list/linked_list_phase.dart';
import 'package:linked_list_first_phase/phases/logica/logica_phase.dart';
import 'package:linked_list_first_phase/shared/progression/progression_service.dart';

void main() {
  group('resolveNpcDialog', () {
    test('Ane fala sobre o local atual quando está num prédio da rotina', () {
      final progression = ProgressionService(lembrarNoAparelho: false);
      final stop = kNpcSchedules['Ane Madjarian']!.at(12 * 60); // Cantina
      final script = resolveNpcDialog(
        npcName: 'Ane Madjarian',
        base: kNpcDialogs['Ane Madjarian']!,
        time: const HubTime(day: 0, hour: 12, minute: 10),
        stop: stop,
        progression: progression,
      );

      expect(script.text.toLowerCase(), contains('cantina'));
      expect(script.options.single.action, DialogAction.close);
    });

    test('Ane usa fala do período quando está no ponto inicial sem prédio', () {
      final progression = ProgressionService(lembrarNoAparelho: false);
      final stop = kNpcSchedules['Ane Madjarian']!.at(7 * 60); // sem place
      final script = resolveNpcDialog(
        npcName: 'Ane Madjarian',
        base: kNpcDialogs['Ane Madjarian']!,
        time: const HubTime(day: 0, hour: 7, minute: 30),
        stop: stop,
        progression: progression,
      );

      expect(script.text.toLowerCase(), contains('bom dia'));
    });

    test('Ane só parabeniza que passou após vencer o boss E passar na prova do professor', () {
      final progression = ProgressionService(lembrarNoAparelho: false);
      progression.registrarConclusao(logicaPhase.faseId);

      // Apenas venceu o boss, mas ainda não passou na prova do Felipe Belém: não parabeniza.
      final beforeQuiz = resolveNpcDialog(
        npcName: 'Ane Madjarian',
        base: kNpcDialogs['Ane Madjarian']!,
        time: const HubTime(day: 0, hour: 14, minute: 0),
        stop: kNpcSchedules['Ane Madjarian']!.at(14 * 60),
        progression: progression,
      );
      expect(beforeQuiz.text, isNot(contains('Sentinela')));

      // Depois de passar na prova do Felipe Belém: parabeniza!
      final afterLogic = resolveNpcDialog(
        npcName: 'Ane Madjarian',
        base: kNpcDialogs['Ane Madjarian']!,
        time: const HubTime(day: 0, hour: 14, minute: 0),
        stop: kNpcSchedules['Ane Madjarian']!.at(14 * 60),
        progression: progression,
        passedQuizProfessors: const {'Felipe Belém'},
      );
      expect(afterLogic.text, contains('Sentinela'));
      expect(afterLogic.text.toLowerCase(), contains('prova'));

      progression.registrarConclusao(linkedListPhase.faseId);
      final afterList = resolveNpcDialog(
        npcName: 'Ane Madjarian',
        base: kNpcDialogs['Ane Madjarian']!,
        time: const HubTime(day: 0, hour: 14, minute: 0),
        stop: kNpcSchedules['Ane Madjarian']!.at(14 * 60),
        progression: progression,
        passedQuizProfessors: const {'Felipe Belém', 'Ilo'},
      );
      expect(afterList.text, contains('Vagoneiro'));
    });

    test('professores mantêm todas as opções originais intactas', () {
      final progression = ProgressionService(lembrarNoAparelho: false);
      final base = kNpcDialogs['Max']!;
      final script = resolveNpcDialog(
        npcName: 'Max',
        base: base,
        time: const HubTime(day: 0, hour: 12, minute: 15),
        stop: kNpcSchedules['Max']!.at(12 * 60),
        progression: progression,
      );

      expect(script.text, contains('DCE'));
      expect(script.options, base.options);
    });
  });

  group('resolveNpcBark', () {
    test('professor bloqueado avisa para vencer a fase anterior', () {
      final bark = resolveNpcBark(
        npcName: 'Max',
        time: const HubTime(day: 0, hour: 9, minute: 0),
        stop: null,
        locked: true,
      );
      expect(bark, 'Vença a fase anterior!');
    });

    test('Ane mostra bark do local quando está na biblioteca', () {
      final bark = resolveNpcBark(
        npcName: 'Ane Madjarian',
        time: const HubTime(day: 0, hour: 15, minute: 0),
        stop: kNpcSchedules['Ane Madjarian']!.at(15 * 60),
        locked: false,
      );
      expect(bark, 'Psiu, revisando!');
    });

    test('professor almoçando mostra bark de almoço', () {
      final bark = resolveNpcBark(
        npcName: 'Ilo',
        time: const HubTime(day: 0, hour: 12, minute: 30),
        stop: kNpcSchedules['Ilo']!.at(12 * 60 + 30),
        locked: false,
      );
      expect(bark, 'Hora do almoço!');
    });

    test('Kaiky bota medo sobre as matérias e os professores', () {
      final progression = ProgressionService(lembrarNoAparelho: false);
      final stop = kNpcSchedules['Kaiky França']!.at(10 * 60); // Prédio 34
      final script = resolveNpcDialog(
        npcName: 'Kaiky França',
        base: kNpcDialogs['Kaiky França']!,
        time: const HubTime(day: 0, hour: 10, minute: 30),
        stop: stop,
        progression: progression,
      );
      expect(script.text, contains('Max'));

      final bark = resolveNpcBark(
        npcName: 'Kaiky França',
        time: const HubTime(day: 0, hour: 15, minute: 0),
        stop: const NpcStop(15 * 60, place: 'DCE'),
        locked: false,
      );
      expect(bark, 'Medo do Silvio...');
    });

    test('alunos exibem barks de comemoração ao vencer fases ou concluir entregas', () {
      final progression = ProgressionService(lembrarNoAparelho: false);

      final questBark = resolveNpcBark(
        npcName: 'Ane Madjarian',
        time: const HubTime(day: 0, hour: 14, minute: 0),
        stop: null,
        locked: false,
        progression: progression,
        completedQuests: 5,
        turn: 0,
      );
      expect(questBark, 'Salva-vidas do campus!');

      progression.registrarConclusao(logicaPhase.faseId);
      final beforeQuizBark = resolveNpcBark(
        npcName: 'Kaiky França',
        time: const HubTime(day: 0, hour: 14, minute: 0),
        stop: null,
        locked: false,
        progression: progression,
        turn: 0,
      );
      expect(beforeQuizBark, isNot('Passou do Felipe Belém?!'));

      final kaikyShock = resolveNpcBark(
        npcName: 'Kaiky França',
        time: const HubTime(day: 0, hour: 14, minute: 0),
        stop: null,
        locked: false,
        progression: progression,
        passedQuizProfessors: const {'Felipe Belém'},
        turn: 0,
      );
      expect(kaikyShock, 'Passou do Felipe Belém?!');

      // NPCs diferentes exibem frases de comemoração variadas (não repetem todos a mesma)
      final barks = {
        for (final name in const ['Ane Madjarian', 'Bruno Mesquita', 'Camila Menezes', 'Felipe Guerzoni', 'Gabriel Nogueira'])
          resolveNpcBark(
            npcName: name,
            time: const HubTime(day: 0, hour: 14, minute: 0),
            stop: null,
            locked: false,
            progression: progression,
            passedQuizProfessors: const {'Felipe Belém'},
            turn: 0,
          ),
      };
      expect(barks.length, greaterThanOrEqualTo(4));
    });

    test('rotina indoor envia alunos para dentro de prédios com interna e mantém professores fora', () {
      // Ane estuda na Biblioteca às 14h -> entra na interna da BIBLIOTECA
      expect(scheduledIndoorBuildingFor('Ane Madjarian', 14 * 60), 'BIBLIOTECA');
      // Ane almoça na Cantina às 12h -> fora de prédio com interna
      expect(scheduledIndoorBuildingFor('Ane Madjarian', 12 * 60), isNull);
      // Professores nunca entram em internas pela rotina (ficam acessíveis no campus)
      expect(scheduledIndoorBuildingFor('Felipe Belém', 12 * 60), isNull);
      expect(scheduledIndoorBuildingFor('Silvio', 19 * 60), isNull);

      // Dentro de uma sala/prédio, o aluno fala que está lá dentro estudando
      final progression = ProgressionService(lembrarNoAparelho: false);
      final indoorDialog = resolveNpcDialog(
        npcName: 'Ane Madjarian',
        base: kNpcDialogs['Ane Madjarian']!,
        time: const HubTime(day: 0, hour: 14, minute: 0),
        stop: kNpcSchedules['Ane Madjarian']!.at(14 * 60),
        progression: progression,
        indoorBuildingLabel: 'PRÉDIO 43',
      );
      expect(indoorDialog.text.toLowerCase(), contains('estud'));
      expect(indoorDialog.text, contains('PRÉDIO 43'));
    });
  });
}
