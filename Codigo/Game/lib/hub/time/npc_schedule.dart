// Agenda diária dos NPCs: onde cada um fica em cada horário do campus.

import '../map/hub_places.dart';

/// Como o NPC se comporta enquanto está parado num ponto da agenda.
enum NpcActivity {
  /// Anda livremente pelo entorno do ponto.
  wander(wanderScale: 1.2, restScale: 0.7, poseChance: 0.2),

  /// Circula pelo prédio/biblioteca fazendo pausas curtas.
  study(wanderScale: 0.75, restScale: 1.1, poseChance: 0.35),

  /// Circula pela área de lanche/almoço.
  eat(wanderScale: 0.7, restScale: 1.2, poseChance: 0.3),

  /// Circula conversando perto dos colegas.
  chat(wanderScale: 0.85, restScale: 0.9, poseChance: 0.35),

  /// Fica parado no ponto sem passear.
  idle(wanderScale: 0, restScale: 2, poseChance: 0.5);

  const NpcActivity({
    required this.wanderScale,
    required this.restScale,
    required this.poseChance,
  });

  final double wanderScale;
  final double restScale;
  final double poseChance;
}

/// Um ponto da agenda. Vale a partir de [from] (minutos desde 00:00) até o próximo.
/// Sem [place], o NPC fica na posição de casa dele (a do banco).
class NpcStop {
  const NpcStop(
    this.from, {
    this.place,
    this.dx = 0,
    this.dy = 0,
    this.activity = '',
    this.state = NpcActivity.wander,
    this.indoor = false,
  });

  final int from;
  final String? place;

  /// Deslocamento em tiles para dois NPCs no mesmo lugar não se empilharem.
  final double dx;
  final double dy;

  /// Texto curto do que o NPC está fazendo; as falas da etapa 3 usam.
  final String activity;

  /// Comportamento de movimento/pose enquanto está neste ponto.
  final NpcActivity state;

  /// Quando verdadeiro, o NPC entra na interna do prédio neste horário.
  final bool indoor;
}

/// Rótulos dos prédios do Hub que possuem mapa interno (`.tmx`) acessível.
const Set<String> kEnterableBuildingLabels = {
  'BIBLIOTECA',
  'DCE',
  'COMPLEXO ESPORTIVO',
  'GALPÃO A',
  'GALPÃO B',
  'PRÉDIO 10',
  'PRÉDIO 24',
  'PRÉDIO 47',
  'PRÉDIO 84',
  'PRÉDIO 34',
  'PRÉDIO 43',
  'SANTANDER',
};

const Set<String> kScheduleProfessorNames = {
  'Max',
  'Felipe Belém',
  'Silvio',
  'Ilo',
};

/// Verdadeiro quando [stop] leva o NPC aluno para **dentro** de um prédio com interna.
/// Professores permanecem sempre do lado de fora para fácil acesso às aulas, bosses e provas.
bool isIndoorScheduleStop(String npcName, NpcStop? stop) {
  if (stop == null || stop.place == null) return false;
  if (kScheduleProfessorNames.contains(npcName)) return false;
  final label = stop.place!.toUpperCase();
  if (!kEnterableBuildingLabels.contains(label)) return false;
  return stop.indoor || stop.state == NpcActivity.study;
}

/// Retorna o rótulo em maiúsculas do prédio em que [npcName] deve estar **dentro**
/// no horário [minutes] segundo sua rotina, ou `null` se estiver ao ar livre.
String? scheduledIndoorBuildingFor(String npcName, int minutes) {
  final stop = kNpcSchedules[npcName]?.at(minutes);
  if (!isIndoorScheduleStop(npcName, stop)) return null;
  return stop!.place!.toUpperCase();
}

/// Horário em que todos os NPCs descem para a saída sul do campus.
const int kCampusLeaveMinute = 17 * 60;
const String kCampusExitPlace = 'SAÍDA SUL';

const NpcStop kLeaveCampusStop = NpcStop(
  kCampusLeaveMinute,
  place: kCampusExitPlace,
  activity: 'indo embora do campus',
  state: NpcActivity.idle,
);

class NpcSchedule {
  const NpcSchedule(this.stops);

  /// Em ordem crescente de [NpcStop.from].
  final List<NpcStop> stops;

  NpcStop at(int minutes) {
    if (minutes >= kCampusLeaveMinute) return kLeaveCampusStop;
    var current = stops.first;
    for (final stop in stops) {
      if (stop.from > minutes) break;
      current = stop;
    }
    return current;
  }
}

/// Pontos extras do campus usados nas rotinas (além de [kHubPlaces]).
const List<HubPlace> kScheduleExtraPlaces = [
  HubPlace('CANTINA', 78, -4),
  HubPlace('BIBLIOTECA', 147, -63),
  HubPlace('SABOR', 110, 73),
  HubPlace('PRÉDIO 25', -42, 98),
  HubPlace('GALPÃO A', -80, 54),
  HubPlace('GALPÃO B', -45, 54),
  HubPlace('COMPLEXO ESPORTIVO', 163.5, 77),
  HubPlace('PRÉDIO 10', -80, 88),
  HubPlace('PRÉDIO 24', -95, 76),
  HubPlace('PRÉDIO 47', -80, 100),
  HubPlace('PRÉDIO 84', 28, 114),
  HubPlace(kCampusExitPlace, -36, 140),
];

final Map<String, HubPlace> _places = {
  for (final p in kHubPlaces) p.name: p,
  for (final p in kScheduleExtraPlaces) p.name: p,
};

HubPlace? placeNamed(String? name) => name == null ? null : _places[name];

const int _h = 60;

const Map<String, NpcSchedule> kNpcSchedules = {
  'Max': NpcSchedule([
    NpcStop(7 * _h, activity: 'preparando a aula'),
    NpcStop(12 * _h, place: 'DCE', dx: -2, dy: 2, activity: 'almoçando'),
    NpcStop(13 * _h + 30, activity: 'dando aula'),
    NpcStop(19 * _h, place: 'PRÉDIO 41', dx: 2, dy: 2, activity: 'corrigindo provas'),
  ]),
  'Felipe Belém': NpcSchedule([
    NpcStop(7 * _h, activity: 'tomando café'),
    NpcStop(12 * _h, place: 'POSTO', dx: 2, dy: 2, activity: 'almoçando'),
    NpcStop(13 * _h + 30, activity: 'dando aula'),
    NpcStop(18 * _h, place: 'DCE', dx: 2, dy: -2, activity: 'descansando'),
  ]),
  'Silvio': NpcSchedule([
    NpcStop(7 * _h, activity: 'revisando o material'),
    NpcStop(12 * _h, place: 'DCE', dx: 2, dy: 2, activity: 'almoçando'),
    NpcStop(13 * _h + 30, activity: 'dando aula'),
    NpcStop(19 * _h, place: 'PRÉDIO 43', dx: 2, dy: -2, activity: 'orientando alunos'),
  ]),
  'Ilo': NpcSchedule([
    NpcStop(7 * _h, activity: 'caminhando no bosque'),
    NpcStop(12 * _h, place: 'DCE', dx: -2, dy: -2, activity: 'almoçando'),
    NpcStop(13 * _h + 30, activity: 'dando aula'),
    NpcStop(19 * _h, place: 'PRÉDIO 34', dx: 2, dy: 2, activity: 'estudando'),
  ]),
  'Ane Madjarian': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando pro primeiro horário', state: NpcActivity.wander),
    NpcStop(9 * _h + 30, place: 'PRÉDIO 43', dx: 2, dy: 2, activity: 'estudando pra prova', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 0, dy: 2, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: -2, dy: 2, activity: 'revisando algoritmos', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 0, dy: 2, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Bruno Mesquita': NpcSchedule([
    NpcStop(7 * _h, activity: 'tomando café antes da aula', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: -2, dy: 2, activity: 'codando no laboratório', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: -2, dy: 2, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 41', dx: 0, dy: 2, activity: 'fazendo trabalho em grupo', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: -2, dy: 3, activity: 'jogando conversa fora no DCE', state: NpcActivity.chat),
  ]),
  'Camila Menezes': NpcSchedule([
    NpcStop(7 * _h, activity: 'revisando anotações', state: NpcActivity.study),
    NpcStop(10 * _h, place: 'BIBLIOTECA', dx: 0, dy: 2, activity: 'lendo na biblioteca', state: NpcActivity.study),
    NpcStop(12 * _h + 15, place: 'CANTINA', dx: 2, dy: 2, activity: 'lanchando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h + 30, place: 'PRÉDIO 43', dx: -2, dy: 2, activity: 'assistindo aula', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: 2, dy: 3, activity: 'descansando no DCE', state: NpcActivity.chat),
  ]),
  'Daniel Alves': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no DCE', state: NpcActivity.chat),
    NpcStop(9 * _h, place: 'PRÉDIO 43', dx: 3, dy: 0, activity: 'resolvendo exercícios', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: -2, dy: 2, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: 0, dy: 2, activity: 'praticando código', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'ESTACIONAMENTO', dx: -2, dy: 2, activity: 'pegando carona', state: NpcActivity.wander),
  ]),
  'Daniel Lacerda': NpcSchedule([
    NpcStop(7 * _h, activity: 'conversando no DCE', state: NpcActivity.chat),
    NpcStop(9 * _h + 30, place: 'PRÉDIO 41', dx: -2, dy: 2, activity: 'estudando lógica', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'DCE', dx: 3, dy: 0, activity: 'almoçando no DCE', state: NpcActivity.eat, indoor: true),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: 2, dy: 2, activity: 'pesquisando pro TI', state: NpcActivity.study),
    NpcStop(18 * _h + 30, place: 'DCE', dx: 3, dy: 2, activity: 'relaxando depois da aula', state: NpcActivity.chat),
  ]),
  'Felipe Guerzoni': NpcSchedule([
    NpcStop(7 * _h, activity: 'esperando a turma', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: 3, dy: 2, activity: 'debugando projeto', state: NpcActivity.study),
    NpcStop(12 * _h + 30, place: 'CANTINA', dx: -3, dy: 0, activity: 'comendo salgado', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: 0, dy: 3, activity: 'revisando grafos', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: -3, dy: 0, activity: 'resenha no DCE', state: NpcActivity.chat),
  ]),
  'Gabriel Nogueira': NpcSchedule([
    NpcStop(7 * _h, activity: 'no Prédio 34 cedo', state: NpcActivity.study),
    NpcStop(10 * _h, place: 'PRÉDIO 43', dx: -3, dy: 0, activity: 'apresentando trabalho', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 3, dy: 0, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h + 30, place: 'PRÉDIO 34', dx: -3, dy: 0, activity: 'programando o jogo', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: 0, dy: -2, activity: 'comemorando o commit', state: NpcActivity.chat),
  ]),
  'Guilherme Zuim': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 34', state: NpcActivity.wander),
    NpcStop(9 * _h + 30, place: 'BIBLIOTECA', dx: -3, dy: 0, activity: 'estudando árvores binárias', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: 0, dy: 3, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 41', dx: 2, dy: 0, activity: 'em aula de AEDS', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'ESTACIONAMENTO', dx: 2, dy: 2, activity: 'indo embora', state: NpcActivity.wander),
  ]),
  'Hector Braz': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando cedo no campus', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: 0, dy: -2, activity: 'praticando algoritmos no lab', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 3, dy: 2, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: -2, dy: -2, activity: 'revisando grafos', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: -3, dy: 2, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Isabel Cristina': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando pelo estacionamento', state: NpcActivity.wander),
    NpcStop(8 * _h + 30, place: 'PRÉDIO 43', dx: 1, dy: 3, activity: 'anotando a aula', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 0, dy: 3, activity: 'almoçando com as amigas', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: 3, dy: 0, activity: 'fazendo lista de exercícios', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 1, dy: 3, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Izadora Galarza': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando com café na mão', state: NpcActivity.wander),
    NpcStop(8 * _h + 30, place: 'PRÉDIO 43', dx: -1, dy: 3, activity: 'revisando slides', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 1, dy: 3, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: 1, dy: 3, activity: 'no laboratório', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -1, dy: 3, activity: 'batendo papo no DCE', state: NpcActivity.chat),
  ]),
  'Kaiky França': NpcSchedule([
    NpcStop(7 * _h, activity: 'no Prédio 41 cedo', state: NpcActivity.study),
    NpcStop(10 * _h, place: 'PRÉDIO 34', dx: -1, dy: 3, activity: 'testando código', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: -3, dy: 0, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 41', dx: -3, dy: 0, activity: 'revisando ponteiros', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: 4, dy: 0, activity: 'jogando papo fora', state: NpcActivity.chat),
  ]),
  'Kayky Marques': NpcSchedule([
    NpcStop(7 * _h, activity: 'esperando o laboratório abrir', state: NpcActivity.wander),
    NpcStop(9 * _h + 30, place: 'PRÉDIO 43', dx: 4, dy: 0, activity: 'estudando recursão', state: NpcActivity.study),
    NpcStop(12 * _h + 15, place: 'CANTINA', dx: -1, dy: 3, activity: 'comendo um lanche', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: 0, dy: 3, activity: 'concentrado nos estudos', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: -4, dy: 0, activity: 'descansando no DCE', state: NpcActivity.chat),
  ]),
  'Marcos Paulo': NpcSchedule([
    NpcStop(7 * _h, activity: 'passando no posto', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 41', dx: 3, dy: 0, activity: 'em aula prática', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: 3, dy: 0, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: 4, dy: 0, activity: 'montando apresentação', state: NpcActivity.study),
    NpcStop(18 * _h + 30, place: 'SANTANDER', dx: 2, dy: 0, activity: 'resolvendo pendências', state: NpcActivity.wander, indoor: true),
  ]),
  'Mateus Procopio': NpcSchedule([
    NpcStop(7 * _h, activity: 'tomando café no posto', state: NpcActivity.eat),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: -4, dy: 0, activity: 'estudando grafos', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: -2, dy: 3, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: -4, dy: 0, activity: 'revisando pra prova', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: 0, dy: 4, activity: 'resenha de fim de tarde', state: NpcActivity.chat),
  ]),
  'Pedro Augusto': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando perto do Santander', state: NpcActivity.wander),
    NpcStop(9 * _h + 30, place: 'PRÉDIO 41', dx: 0, dy: -2, activity: 'em aula de estruturas de dados', state: NpcActivity.study),
    NpcStop(12 * _h + 15, place: 'CANTINA', dx: -3, dy: 2, activity: 'lanchando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h + 30, place: 'PRÉDIO 34', dx: 2, dy: -2, activity: 'programando no laboratório', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: 4, dy: 2, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Pedro Italo': NpcSchedule([
    NpcStop(7 * _h, activity: 'passando no Santander', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 43', dx: 2, dy: 3, activity: 'estudando algoritmos', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: 1, dy: 3, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: -1, dy: 3, activity: 'lendo apostila', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: 2, dy: 4, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Rafael Jardim': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 43', state: NpcActivity.wander),
    NpcStop(9 * _h + 30, place: 'PRÉDIO 34', dx: 2, dy: 3, activity: 'programando no lab', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 2, dy: 3, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h + 30, place: 'PRÉDIO 41', dx: 1, dy: 3, activity: 'resolvendo bugs', state: NpcActivity.study),
    NpcStop(18 * _h, place: 'DCE', dx: -2, dy: 4, activity: 'descansando no DCE', state: NpcActivity.chat),
  ]),
  'Raphael Jamil': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 43', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'BIBLIOTECA', dx: 2, dy: 3, activity: 'revisando estruturas de dados', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: -1, dy: 3, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: -2, dy: 3, activity: 'codando no laboratório', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 1, dy: 4, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Lucas Coelho': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 43', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 41', dx: 2, dy: 3, activity: 'assistindo aula de algoritmos', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: 2, dy: 3, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: 1, dy: 3, activity: 'praticando no laboratório', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -1, dy: 4, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Vitor Hugo': NpcSchedule([
    NpcStop(7 * _h, activity: 'aquecendo pro dia no Prédio 43', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 41', dx: -1, dy: 3, activity: 'em aula de programação', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: -1, dy: 3, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: -2, dy: 3, activity: 'codando sem parar', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 3, dy: 3, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Arthur Victor': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 43', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 43', dx: -3, dy: 2, activity: 'revisando lógica', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: -3, dy: 3, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: 3, dy: 2, activity: 'codando no laboratório', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -3, dy: 2, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Clarisse Assis': NpcSchedule([
    NpcStop(7 * _h, activity: 'passeando perto da Biblioteca', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'BIBLIOTECA', dx: -3, dy: 2, activity: 'estudando na biblioteca', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 3, dy: 2, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 41', dx: -3, dy: 2, activity: 'em aula no Prédio 41', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 2, dy: -2, activity: 'relaxando no DCE', state: NpcActivity.chat),
  ]),
  'Daniel Gomes': NpcSchedule([
    NpcStop(7 * _h, activity: 'tomando café no Posto', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 10', dx: 1, dy: 2, activity: 'estudando na sala do Prédio 10', state: NpcActivity.study, indoor: true),
    NpcStop(12 * _h, place: 'POSTO', dx: -3, dy: 2, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: 3, dy: -2, activity: 'praticando no lab', state: NpcActivity.study, indoor: true),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -2, dy: -2, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Davi Martins': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no campus', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'GALPÃO A', dx: 0, dy: 2, activity: 'estudando no Galpão A', state: NpcActivity.study, indoor: true),
    NpcStop(12 * _h, place: 'CANTINA', dx: 0, dy: 4, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: 3, dy: 2, activity: 'lendo na biblioteca', state: NpcActivity.study, indoor: true),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 0, dy: 4, activity: 'encontrando a turma no DCE', state: NpcActivity.chat),
  ]),
  'Julia Batista': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 41', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 24', dx: 0, dy: 2, activity: 'estudando na sala do Prédio 24', state: NpcActivity.study, indoor: true),
    NpcStop(12 * _h, place: 'CANTINA', dx: -2, dy: -2, activity: 'lanchando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: -2, dy: -2, activity: 'revisando pra prova', state: NpcActivity.study, indoor: true),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 3, dy: -1, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Daniel Rocha': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 43', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 43', dx: 4, dy: 2, activity: 'estudando listas encadeadas', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: 3, dy: 2, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: 0, dy: 4, activity: 'codando no laboratório', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -4, dy: 2, activity: 'descansando no DCE', state: NpcActivity.chat),
  ]),
  'Daniel Santos': NpcSchedule([
    NpcStop(7 * _h, activity: 'passando perto do Galpão A', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: 3, dy: -2, activity: 'revisando ponteiros', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 4, dy: 2, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 41', dx: 2, dy: -2, activity: 'resolvendo listas', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 4, dy: 1, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Diogo Cesario': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando na Biblioteca', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'BIBLIOTECA', dx: 0, dy: 4, activity: 'estudando algoritmos', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: 0, dy: 4, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: 1, dy: 4, activity: 'programando no lab', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -1, dy: -3, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Eduardo Borges': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 41', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 41', dx: -2, dy: -2, activity: 'revisando estruturas', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 2, dy: -2, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: -3, dy: -2, activity: 'testando código', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 1, dy: -3, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Marcella Belchior': NpcSchedule([
    NpcStop(7 * _h, activity: 'passeando pelo campus', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 41', dx: 4, dy: 1, activity: 'assistindo aula', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: -4, dy: 2, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: -2, dy: -2, activity: 'revisando anotações', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -3, dy: 3, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Matheus Assis': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 34', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: 4, dy: 1, activity: 'maratonando exercícios', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: -2, dy: -2, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: -4, dy: 2, activity: 'praticando algoritmos', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 3, dy: 4, activity: 'descansando no DCE', state: NpcActivity.chat),
  ]),
  'Eduardo Murta': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 41', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 41', dx: -4, dy: 2, activity: 'estudando árvores binárias', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 1, dy: -3, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: 2, dy: 4, activity: 'implementando árvores', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -2, dy: 3, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Eduardo Viana': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no campus', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: -4, dy: 1, activity: 'programando no lab', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: -1, dy: -3, activity: 'almoçando com os Eduardos', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 41', dx: 3, dy: 3, activity: 'revisando AEDS II', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 2, dy: 2, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Flavio Magnani': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 34', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: 1, dy: -3, activity: 'otimizando algoritmos', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: 2, dy: -2, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: 2, dy: -2, activity: 'pesquisando complexidade', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 0, dy: -3, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Maria Fernanda': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando na Biblioteca', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'BIBLIOTECA', dx: 4, dy: 1, activity: 'estudando percursos em árvore', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 3, dy: -1, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 41', dx: -1, dy: -3, activity: 'revisando pro quiz do Max', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -4, dy: 0, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Pedro Felix': NpcSchedule([
    NpcStop(7 * _h, activity: 'passando perto do Galpão B', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 43', dx: -1, dy: -3, activity: 'em aula de algoritmos', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: 4, dy: 1, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: -1, dy: -3, activity: 'codando no laboratório', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 4, dy: 0, activity: 'descansando no DCE', state: NpcActivity.chat),
  ]),
  'Heitor Lima': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 43', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 43', dx: 2, dy: -3, activity: 'estudando grafos', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: -3, dy: -1, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: -4, dy: 1, activity: 'revisando Dijkstra', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -3, dy: -1, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Mariana Temporini': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando na Biblioteca', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'BIBLIOTECA', dx: 1, dy: -3, activity: 'estudando BFS e DFS', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 0, dy: -3, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 41', dx: 1, dy: -3, activity: 'revisando pro último boss', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 2, dy: -3, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Michele Almeida': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no campus', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 41', dx: 0, dy: -3, activity: 'revisando estruturas de dados', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: -4, dy: 1, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'BIBLIOTECA', dx: -1, dy: -3, activity: 'estudando na biblioteca', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -2, dy: -3, activity: 'comemorando no DCE', state: NpcActivity.chat),
  ]),
  'Pedro Mattar': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 34', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: 3, dy: 4, activity: 'programando grafos', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: 1, dy: -3, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: 4, dy: 0, activity: 'revisando algoritmos', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 3, dy: -2, activity: 'trocando ideia no DCE', state: NpcActivity.chat),
  ]),
  'Pedro Niess': NpcSchedule([
    NpcStop(7 * _h, activity: 'passando pelo campus', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 41', dx: 0, dy: 3, activity: 'revisando pro último período', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 4, dy: 0, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: -4, dy: 0, activity: 'estudando grafos', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -4, dy: -1, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Raphael Dantas': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no Prédio 43', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 43', dx: 0, dy: 4, activity: 'fechando o último período', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'POSTO', dx: -1, dy: -3, activity: 'almoçando no posto', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 34', dx: -2, dy: 4, activity: 'revisando código final', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 1, dy: 3, activity: 'comemorando no DCE', state: NpcActivity.chat),
  ]),
  'Larissa Varella': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando na Biblioteca', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'BIBLIOTECA', dx: -3, dy: -1, activity: 'revisando árvores binárias', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 2, dy: 1, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 41', dx: 4, dy: -1, activity: 'em aula de AEDS II', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -1, dy: 3, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
  'Matheus Magalhães': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando no campus', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'PRÉDIO 34', dx: -2, dy: 1, activity: 'programando no laboratório', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: 1, dy: 2, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: 2, dy: -1, activity: 'revisando lógica', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: 2, dy: 1, activity: 'trocando ideia no DCE', state: NpcActivity.chat, indoor: true),
  ]),
  'Yasmin Torres': NpcSchedule([
    NpcStop(7 * _h, activity: 'chegando perto do DCE', state: NpcActivity.wander),
    NpcStop(9 * _h, place: 'BIBLIOTECA', dx: 1, dy: 2, activity: 'estudando na biblioteca', state: NpcActivity.study),
    NpcStop(12 * _h, place: 'CANTINA', dx: -2, dy: 1, activity: 'almoçando na cantina', state: NpcActivity.eat),
    NpcStop(14 * _h, place: 'PRÉDIO 43', dx: -1, dy: 2, activity: 'assistindo aula', state: NpcActivity.study),
    NpcStop(17 * _h + 30, place: 'DCE', dx: -2, dy: 2, activity: 'conversando no DCE', state: NpcActivity.chat),
  ]),
};
