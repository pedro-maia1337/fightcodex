/// Content of the "Sobre" screen. Edit texts and team members here; the
/// layout reads everything from this file.
class Integrante {
  final String id; // usado para achar avatar-<id>.png
  final String nome;
  final String papel; // ex.: "Programação", "Arte", "Game Design"
  const Integrante({required this.id, required this.nome, required this.papel});
}

const String tituloSobre = 'Sobre';
const String subtituloSobre = 'Codex das Estruturas';
const String rotuloVoltar = 'Voltar';

const String descricaoProjeto =
    'FightCodex: Codex das Estruturas é um jogo de ação e plataforma criado para '
    'ensinar estruturas de dados e algoritmos. Cada estrutura é um bioma, e cada '
    'boss encarna suas propriedades, vantagens e armadilhas: vencer exige entender '
    'inserção, remoção, balanceamento e complexidade, e não só reflexo.';

const List<Integrante> integrantes = [
  Integrante(id: 'beloni', nome: 'Gabriel Beloni', papel: 'GameDev'),
  Integrante(id: 'ferreira', nome: 'Gabriel Ferreira', papel: 'Scrum Master'),
  Integrante(id: 'massara', nome: 'Gabriel Massara', papel: 'GameDev'),
  Integrante(id: 'pedro', nome: 'Pedro Henrique', papel: 'Level Designer'),
  Integrante(id: 'thiago', nome: 'Thiago Aurelio', papel: 'Game Designer'),
];
