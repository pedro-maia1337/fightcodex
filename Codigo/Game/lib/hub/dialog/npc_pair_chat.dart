// Conversas em dupla entre NPCs que se encontram próximos pelo campus.

class NpcPairLine {
  const NpcPairLine(this.first, this.second);

  final String first;
  final String second;
}

/// Chave canônica para um par de nomes (ordem alfabética).
String _pairKey(String a, String b) => a.compareTo(b) <= 0 ? '$a|$b' : '$b|$a';

final Map<String, List<NpcPairLine>> _kPairChats = {
  _pairKey('Kaiky França', 'Kayky Marques'): const [
    NpcPairLine('A prova do Max vai reprovar geral!', 'Calma cara, nem é tudo isso!'),
    NpcPairLine('Deu Segmentation Fault aqui!', 'Faltou inicializar o ponteiro!'),
  ],
  _pairKey('Isabel Cristina', 'Izadora Galarza'): const [
    NpcPairLine('Bora almoçar juntas hoje?', 'Só se tiver café depois!'),
    NpcPairLine('Anotou tudo da aula?', 'Cada vírgula no caderno!'),
  ],
  _pairKey('Pedro Augusto', 'Pedro Italo'): const [
    NpcPairLine('Me chamaram de Pedro Italo!', 'Acontece comigo todo dia!'),
    NpcPairLine('Bora estudar no Prédio 43?', 'Partiu, xará!'),
  ],
  _pairKey('Ane Madjarian', 'Camila Menezes'): const [
    NpcPairLine('Revisou árvore binária?', 'Já enchi dois cadernos!'),
    NpcPairLine('Vamos passar no DCE depois?', 'Com certeza, merecemos!'),
  ],
  _pairKey('Bruno Mesquita', 'Felipe Guerzoni'): const [
    NpcPairLine('Compilou aí finalmente?', 'Só depois de achar o bug!'),
    NpcPairLine('Bora pegar um salgado?', 'Já tô na fila da cantina!'),
  ],
  _pairKey('Daniel Alves', 'Daniel Lacerda'): const [
    NpcPairLine('E aí, xará, pronto pra prova?', 'Sempre pronto!'),
    NpcPairLine('Vai pro lab do Prédio 34?', 'Tô indo pra lá agora!'),
  ],
  _pairKey('Gabriel Nogueira', 'Rafael Jardim'): const [
    NpcPairLine('Subiu o commit do TI4?', 'Build 100% verde!'),
    NpcPairLine('Testou o mapa novo?', 'Rodando lisinho!'),
  ],
  _pairKey('Hector Braz', 'Vitor Hugo'): const [
    NpcPairLine('Bora zerar os chefes hoje?', 'Partiu sem medo!'),
    NpcPairLine('Curtiu a aula de grafos?', 'Melhor matéria do semestre!'),
  ],
  _pairKey('Lucas Coelho', 'Raphael Jamil'): const [
    NpcPairLine('Testou a poção de velocidade?', 'Corri o campus todo em segundos!'),
    NpcPairLine('Partiu revisar no Prédio 43?', 'Bora, já tô com o código aberto!'),
  ],
};

const List<NpcPairLine> _kGenericPairChats = [
  NpcPairLine('E aí, pronto pra prova?', 'Tô revisando ainda!'),
  NpcPairLine('Que aula puxada hoje!', 'Nem me fala, bora pro DCE!'),
  NpcPairLine('A cantina tá cheia?', 'Dando volta no prédio!'),
  NpcPairLine('Já falou com o Felipe Belém?', 'Passei no quiz dele!'),
  NpcPairLine('Foco no trabalho de TI4!', 'Bora terminar hoje!'),
];

/// Retorna (falaDeA, falaDeB) para o par [a] e [b].
(String, String) resolvePairChat(String a, String b, {int turn = 0}) {
  final custom = _kPairChats[_pairKey(a, b)];
  if (custom != null && custom.isNotEmpty) {
    final line = custom[turn % custom.length];
    final aIsFirst = a.compareTo(b) <= 0;
    return aIsFirst ? (line.first, line.second) : (line.second, line.first);
  }
  final generic = _kGenericPairChats[turn % _kGenericPairChats.length];
  return (generic.first, generic.second);
}
