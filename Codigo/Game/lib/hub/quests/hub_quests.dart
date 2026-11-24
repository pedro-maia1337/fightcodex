// Mini-missões rápidas dos alunos no campus com recompensa em moedas.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/database/quiz_repository.dart';
import '../../shared/player/playable_character.dart';
import '../../shared/save/save_slot_service.dart';
import '../npc_component.dart';

class HubQuest {
  const HubQuest({
    required this.id,
    required this.title,
    required this.itemName,
    required this.itemIcon,
    required this.giver,
    this.pickupNpc,
    this.pickupPlace,
    this.pickupText,
    this.pickupLabel,
    required this.target,
    required this.reward,
    required this.offerText,
    required this.acceptLabel,
    required this.deliveryText,
    required this.deliverLabel,
  }) : assert(pickupNpc != null || pickupPlace != null);

  final String id;
  final String title;
  final String itemName;
  final String itemIcon;
  final String giver;

  /// NPC com quem o jogador busca o item (ex.: professor Silvio).
  final String? pickupNpc;

  /// Local do campus onde o item aparece no mapa (ex.: CANTINA, BIBLIOTECA).
  final String? pickupPlace;

  /// Fala do [pickupNpc] ao entregar o item ao jogador.
  final String? pickupText;

  /// Rótulo do botão de coleta ao falar com [pickupNpc].
  final String? pickupLabel;

  final String target;
  final int reward;
  final String offerText;
  final String acceptLabel;
  final String deliveryText;
  final String deliverLabel;

  /// Descrição curta de onde buscar o item (ex.: "PROF. SILVIO" ou "CANTINA").
  String get pickupSummary => pickupNpc != null ? 'PROF. ${pickupNpc!.toUpperCase()}' : pickupPlace!.toUpperCase();
}

class HubQuestNotice {
  const HubQuestNotice({
    required this.icon,
    required this.text,
    required this.isReward,
  });

  final String icon;
  final String text;
  final bool isReward;
}

const List<HubQuest> kHubQuests = [
  HubQuest(
    id: 'quest_caderno_ane',
    title: 'CADERNO DE RESUMOS',
    itemName: 'Caderno da Ane',
    itemIcon: 'assets/hub/items/caderno.png',
    giver: 'Ane',
    pickupPlace: 'BIBLIOTECA',
    target: 'Camila',
    reward: 5,
    offerText:
        'Ei, preciso de um favor! Esqueci meu caderno de resumos lá na Biblioteca '
        'e a Camila precisa dele pra revisar. Busca lá e entrega pra ela? '
        'Te dou 5 moedas pela força!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Opa, você buscou o caderno de resumos da Ane na Biblioteca?! '
        'Que alívio, tava precisando demais pra revisar! Toma essas 5 moedas!',
    deliverLabel: 'Entregar caderno (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_cafe_bruno',
    title: 'CAFÉ DE EMERGÊNCIA',
    itemName: 'Café Quente',
    itemIcon: 'assets/hub/items/cafe.png',
    giver: 'Bruno',
    pickupPlace: 'CANTINA',
    target: 'Ane',
    reward: 4,
    offerText:
        'A Ane tá quase dormindo antes da aula e pediu um café urgente! '
        'Passa na Cantina, pega o café quentinho que deixei pago e leva pra ela? '
        'Vale 4 moedas!',
    acceptLabel: 'Aceitar missão (+4 moedas)',
    deliveryText:
        'SALVOU MEU DIA! Esse café da Cantina chegou na hora exata antes do código '
        'travar. Valeu demais — pega essas 4 moedas!',
    deliverLabel: 'Entregar café (+4 moedas)',
  ),
  HubQuest(
    id: 'quest_aviso_kaiky',
    title: 'AVISO DA PROVA',
    itemName: 'Bilhete Lacrado',
    itemIcon: 'assets/hub/items/bilhete.png',
    giver: 'Kaiky',
    pickupPlace: 'DCE',
    target: 'Kayky',
    reward: 5,
    offerText:
        'Psst... ouvi dizer que a prova do Max vai ser PESADA! Deixei um bilhete '
        'lacrado com os tópicos lá no DCE — busca lá e entrega pro Kayky? '
        'Te pago 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Hahaha, o Kaiky sempre faz drama e esconde bilhete lacrado no DCE antes '
        'de toda prova! Valeu demais por trazer — toma essas 5 moedas!',
    deliverLabel: 'Entregar bilhete (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_pendrive_gabriel',
    title: 'PENDRIVE DO TI4',
    itemName: 'Pendrive do TI4',
    itemIcon: 'assets/hub/items/pendrive.png',
    giver: 'Gabriel Nogueira',
    pickupPlace: 'PRÉDIO 43',
    target: 'Rafael',
    reward: 6,
    offerText:
        'Esqueci o pendrive com o build final do TI4 lá no Prédio 43 e o Rafael '
        'precisa dele antes da apresentação! Busca lá e leva pra ele? '
        'Te dou 6 moedas!',
    acceptLabel: 'Aceitar missão (+6 moedas)',
    deliveryText:
        'Aí sim! Esse pendrive que você buscou no Prédio 43 era exatamente o que '
        'faltava pra subir a apresentação. Mandou muito bem — toma essas 6 moedas!',
    deliverLabel: 'Entregar pendrive (+6 moedas)',
  ),
  HubQuest(
    id: 'quest_salgado_felipe',
    title: 'SALGADO DA CANTINA',
    itemName: 'Salgado da Cantina',
    itemIcon: 'assets/hub/items/salgado.png',
    giver: 'Felipe Guerzoni',
    pickupPlace: 'CANTINA',
    target: 'Gabriel Nogueira',
    reward: 4,
    offerText:
        'Reservei um salgado extra na Cantina pro Gabriel Nogueira, mas fiquei preso '
        'caçando um bug! Passa lá na Cantina, pega o salgado e leva pra ele? '
        'Te dou 4 moedas!',
    acceptLabel: 'Aceitar missão (+4 moedas)',
    deliveryText:
        'Opa, salgado quentinho da Cantina na mão?! O Felipe é gente boa demais — '
        'e você também por ir buscar! Pega essas 4 moedas!',
    deliverLabel: 'Entregar salgado (+4 moedas)',
  ),
  HubQuest(
    id: 'quest_lista_pedros',
    title: 'LISTA DE GRAFOS',
    itemName: 'Lista de Grafos',
    itemIcon: 'assets/hub/items/lista_grafos.png',
    giver: 'Pedro Augusto',
    pickupNpc: 'Silvio',
    pickupText:
        'Ah, você veio buscar a lista de grafos do Pedro Italo! Estava aqui na '
        'minha pasta. Pode levar pra ele — e avisa pra revisar Dijkstra também!',
    pickupLabel: 'Pegar lista de grafos',
    target: 'Pedro Italo',
    reward: 6,
    offerText:
        'O professor Silvio ficou com a lista de grafos do Pedro Italo depois da '
        'aula! Você consegue ir lá buscar com o Silvio e entregar pro meu xará? '
        'Te pago 6 moedas!',
    acceptLabel: 'Aceitar missão (+6 moedas)',
    deliveryText:
        'Opa, você buscou minha lista de grafos direto com o Silvio?! '
        'Salvou demais — toma essas 6 moedas!',
    deliverLabel: 'Entregar lista (+6 moedas)',
  ),
  HubQuest(
    id: 'quest_carregador_camila',
    title: 'CARREGADOR PERDIDO',
    itemName: 'Carregador de Notebook',
    itemIcon: 'assets/hub/items/carregador.png',
    giver: 'Camila',
    pickupPlace: 'PRÉDIO 41',
    target: 'Felipe Guerzoni',
    reward: 5,
    offerText:
        'O notebook do Felipe Guerzoni tá com 5% de bateria e o carregador ficou no '
        'Prédio 41! Consegue buscar lá e entregar pra ele antes que desligue? '
        'Te dou 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'UFA! Chegou com 2% de bateria! Você e a Camila salvaram meu trabalho '
        'inteiro — toma essas 5 moedas!',
    deliverLabel: 'Entregar carregador (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_fone_guilherme',
    title: 'FONE NO DCE',
    itemName: 'Fone de Ouvido',
    itemIcon: 'assets/hub/items/fone.png',
    giver: 'Guilherme',
    pickupPlace: 'DCE',
    target: 'Izadora',
    reward: 4,
    offerText:
        'A Izadora esqueceu o fone de ouvido lá no DCE e não consegue codar sem '
        'música! Busca lá e entrega pra ela? Vale 4 moedas!',
    acceptLabel: 'Aceitar missão (+4 moedas)',
    deliveryText:
        'Aí sim!! Sem meu fone o código nem compila direito. Valeu demais por '
        'trazer — pega essas 4 moedas!',
    deliverLabel: 'Entregar fone (+4 moedas)',
  ),
  HubQuest(
    id: 'quest_garrafa_izadora',
    title: 'GARRAFA DE ÁGUA',
    itemName: 'Garrafa de Água',
    itemIcon: 'assets/hub/items/garrafa.png',
    giver: 'Izadora',
    pickupPlace: 'SABOR',
    target: 'Daniel Alves',
    reward: 4,
    offerText:
        'O Daniel Alves deixou a garrafa de água dele lá no Sabor depois do almoço. '
        'Pode buscar lá e levar pra ele? Te pago 4 moedas!',
    acceptLabel: 'Aceitar missão (+4 moedas)',
    deliveryText:
        'Caramba, eu nem tinha percebido que esqueci minha garrafa no Sabor! '
        'Valeu demais — toma essas 4 moedas!',
    deliverLabel: 'Entregar garrafa (+4 moedas)',
  ),
  HubQuest(
    id: 'quest_chave_rafael',
    title: 'CHAVE DO LAB',
    itemName: 'Chave do Lab',
    itemIcon: 'assets/hub/items/chave.png',
    giver: 'Rafael',
    pickupNpc: 'Felipe Belém',
    pickupText:
        'Ah, a chave do laboratório! Pode levar pro Bruno, mas fala '
        'pra ele testar todos os casos-base antes de entregar o código!',
    pickupLabel: 'Pegar chave do lab',
    target: 'Bruno',
    reward: 7,
    offerText:
        'O professor Felipe Belém ficou com a chave do laboratório que o Bruno '
        'precisa pra testar os códigos! Busca com o Felipe Belém e entrega pro Bruno? '
        'Te pago 7 moedas!',
    acceptLabel: 'Aceitar missão (+7 moedas)',
    deliveryText:
        'Boa!! Finalmente vou conseguir abrir o laboratório e rodar os testes. '
        'Valeu por ir falar com o Felipe Belém — toma essas 7 moedas!',
    deliverLabel: 'Entregar chave (+7 moedas)',
  ),
  HubQuest(
    id: 'quest_livro_marcos',
    title: 'LIVRO DE AEDS II',
    itemName: 'Livro de AEDS II',
    itemIcon: 'assets/hub/items/livro.png',
    giver: 'Marcos',
    pickupNpc: 'Max',
    pickupText:
        'Claro! Separei o livro de árvores binárias aqui para o Daniel Alves. '
        'Entrega pra ele e diz que vai cair balanceamento na prova!',
    pickupLabel: 'Pegar livro de AEDS II',
    target: 'Daniel Alves',
    reward: 6,
    offerText:
        'O professor Max separou um livro de AEDS II pro Daniel Alves estudar '
        'árvores binárias. Pode pegar com o Max e levar pro Daniel Alves? '
        'Te dou 6 moedas!',
    acceptLabel: 'Aceitar missão (+6 moedas)',
    deliveryText:
        'Show de bola! Esse livro do Max vai ajudar demais na revisão de árvores. '
        'Obrigado por trazer — pega essas 6 moedas!',
    deliverLabel: 'Entregar livro (+6 moedas)',
  ),
  HubQuest(
    id: 'quest_cracha_daniel_a',
    title: 'CRACHÁ ESQUECIDO',
    itemName: 'Crachá da PUC',
    itemIcon: 'assets/hub/items/cracha.png',
    giver: 'Daniel Alves',
    pickupPlace: 'SANTANDER',
    target: 'Daniel Lacerda',
    reward: 5,
    offerText:
        'O Daniel Lacerda derrubou o crachá dele lá perto do Santander! '
        'Consegue pegar lá e devolver pro meu xará? Te dou 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Nossa, ainda bem que vocês acharam meu crachá no Santander! Sem ele eu '
        'nem passava na catraca — toma essas 5 moedas!',
    deliverLabel: 'Entregar crachá (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_calculadora_daniel_l',
    title: 'CALCULADORA NA MOCHILA',
    itemName: 'Calculadora Científica',
    itemIcon: 'assets/hub/items/calculadora.png',
    giver: 'Daniel Lacerda',
    pickupPlace: 'PRÉDIO 25',
    target: 'Guilherme',
    reward: 5,
    offerText:
        'Deixei a calculadora científica do Guilherme lá no Prédio 25 depois '
        'da aula de cálculo! Busca lá e devolve pra ele? Vale 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Salvou demais! Tava procurando minha calculadora pra lista de cálculo. '
        'Valeu — toma essas 5 moedas!',
    deliverLabel: 'Entregar calculadora (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_apostila_hector',
    title: 'APOSTILA DE LÓGICA',
    itemName: 'Apostila de Lógica',
    itemIcon: 'assets/hub/items/apostila.png',
    giver: 'Hector',
    pickupNpc: 'Felipe Belém',
    pickupText:
        'Com certeza! Aqui está a apostila de laços e condicionais para o Bruno. '
        'Diz pra ele praticar bastante while e for!',
    pickupLabel: 'Pegar apostila de lógica',
    target: 'Bruno',
    reward: 5,
    offerText:
        'O professor Felipe Belém imprimiu uma apostila extra de fundamentos pro Bruno! '
        'Você consegue buscar com o Felipe Belém e entregar pro Bruno? Te pago 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Opa, apostila fresquinha do Felipe Belém! Agora sim vou gabaritar a prova de '
        'fundamentos — pega essas 5 moedas!',
    deliverLabel: 'Entregar apostila (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_cracha_izabel',
    title: 'CRACHÁ NO POSTO',
    itemName: 'Crachá da PUC',
    itemIcon: 'assets/hub/items/cracha.png',
    giver: 'Izabel',
    pickupPlace: 'POSTO',
    target: 'Ane',
    reward: 4,
    offerText:
        'A Ane esqueceu o crachá dela lá no Posto! Você consegue buscar lá e '
        'devolver pra ela? Te dou 4 moedas!',
    acceptLabel: 'Aceitar missão (+4 moedas)',
    deliveryText:
        'Ai, que susto! Achei que tinha perdido meu crachá pra sempre! '
        'Muito obrigada por buscar no Posto — toma essas 4 moedas!',
    deliverLabel: 'Entregar crachá (+4 moedas)',
  ),
  HubQuest(
    id: 'quest_carregador_mateus',
    title: 'CARREGADOR NO GALPÃO',
    itemName: 'Carregador de Notebook',
    itemIcon: 'assets/hub/items/carregador.png',
    giver: 'Mateus Procopio',
    pickupPlace: 'GALPÃO A',
    target: 'Gabriel Nogueira',
    reward: 6,
    offerText:
        'O Gabriel Nogueira deixou o carregador dele lá no Galpão A durante a '
        'reunião do grupo! Pode buscar lá e levar pra ele? Te pago 6 moedas!',
    acceptLabel: 'Aceitar missão (+6 moedas)',
    deliveryText:
        'Boa!! Eu tava rodando o campus inteiro procurando esse carregador. '
        'Valeu demais — pega essas 6 moedas!',
    deliverLabel: 'Entregar carregador (+6 moedas)',
  ),
  HubQuest(
    id: 'quest_fone_vitin',
    title: 'FONE NO GALPÃO B',
    itemName: 'Fone de Ouvido',
    itemIcon: 'assets/hub/items/fone.png',
    giver: 'Vitin',
    pickupPlace: 'GALPÃO B',
    target: 'Felipe Guerzoni',
    reward: 5,
    offerText:
        'O Felipe Guerzoni esqueceu o fone dele no Galpão B! Busca lá e entrega '
        'pra ele antes da próxima aula? Vale 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Aí sim! Já tava achando que ia ficar sem música o resto da tarde. '
        'Valeu — toma essas 5 moedas!',
    deliverLabel: 'Entregar fone (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_cafe_pedro_italo',
    title: 'CAFÉ PRO KAIKY',
    itemName: 'Café Quente',
    itemIcon: 'assets/hub/items/cafe.png',
    giver: 'Pedro Italo',
    pickupPlace: 'CANTINA',
    target: 'Kaiky',
    reward: 3,
    offerText:
        'O Kaiky tá tremendo de nervoso por causa da prova! Pega um café lá na '
        'Cantina pra ver se ele acalma um pouco? Te dou 3 moedas!',
    acceptLabel: 'Aceitar missão (+3 moedas)',
    deliveryText:
        'Ufa... um café quentinho! Ainda tô com medo da prova do Max, mas já '
        'deu uma acalmada. Toma essas 3 moedas!',
    deliverLabel: 'Entregar café (+3 moedas)',
  ),
  HubQuest(
    id: 'quest_apostila_kayky',
    title: 'APOSTILA NA BIBLIOTECA',
    itemName: 'Apostila de Lógica',
    itemIcon: 'assets/hub/items/apostila.png',
    giver: 'Kayky',
    pickupPlace: 'BIBLIOTECA',
    target: 'Marcos',
    reward: 4,
    offerText:
        'Deixei uma apostila reservada na Biblioteca pro Marcos! '
        'Consegue pegar lá e entregar pra ele? Te pago 4 moedas!',
    acceptLabel: 'Aceitar missão (+4 moedas)',
    deliveryText:
        'Valeu demais! Tava precisando dessa apostila pra revisar os exercícios. '
        'Pega essas 4 moedas!',
    deliverLabel: 'Entregar apostila (+4 moedas)',
  ),
  // Segundas missões para NPCs que já tiveram a primeira concluída:
  HubQuest(
    id: 'quest_livro_ane_2',
    title: 'LIVRO COM O FELIPE BELÉM',
    itemName: 'Livro de AEDS II',
    itemIcon: 'assets/hub/items/livro.png',
    giver: 'Ane',
    pickupNpc: 'Felipe Belém',
    pickupText:
        'Ah, a Ane mandou buscar o livro de exercícios extras? Pode levar pra '
        'Camila — ótimo ver o pessoal estudando antes da prova!',
    pickupLabel: 'Pegar livro com o Felipe Belém',
    target: 'Camila',
    reward: 6,
    offerText:
        'Oi de novo! O professor Felipe Belém emprestou um livro de exercícios extras pra '
        'Camila. Busca com o Felipe Belém e leva pra ela? Te dou 6 moedas!',
    acceptLabel: 'Aceitar missão (+6 moedas)',
    deliveryText:
        'Opa, a Ane lembrou mesmo de pedir o livro pro Felipe Belém! Muito obrigada por '
        'trazer — toma essas 6 moedas!',
    deliverLabel: 'Entregar livro (+6 moedas)',
  ),
  HubQuest(
    id: 'quest_garrafa_bruno_2',
    title: 'GARRAFA NO PRÉDIO 41',
    itemName: 'Garrafa de Água',
    itemIcon: 'assets/hub/items/garrafa.png',
    giver: 'Bruno',
    pickupPlace: 'PRÉDIO 41',
    target: 'Rafael',
    reward: 4,
    offerText:
        'Opa, me ajuda de novo? O Rafael esqueceu a garrafa de água dele no '
        'Prédio 41! Busca lá e leva pra ele? Te dou 4 moedas!',
    acceptLabel: 'Aceitar missão (+4 moedas)',
    deliveryText:
        'Valeu demais! Eu tava morrendo de sede depois de programar tanto. '
        'Pega essas 4 moedas!',
    deliverLabel: 'Entregar garrafa (+4 moedas)',
  ),
  HubQuest(
    id: 'quest_calculadora_pedro_augusto_2',
    title: 'CALCULADORA NO PRÉDIO 43',
    itemName: 'Calculadora Científica',
    itemIcon: 'assets/hub/items/calculadora.png',
    giver: 'Pedro Augusto',
    pickupPlace: 'PRÉDIO 43',
    target: 'Camila',
    reward: 5,
    offerText:
        'Valeu pela ajuda de antes! Agora a Camila precisa da calculadora que '
        'ficou lá no Prédio 43. Busca lá e entrega pra ela? Te pago 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Aí sim! Chegou na hora certa pra fazer as contas da atividade. '
        'Muito obrigada — toma essas 5 moedas!',
    deliverLabel: 'Entregar calculadora (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_pendrive_raphael_jamil',
    title: 'PENDRIVE DO RAPHAEL JAMIL',
    itemName: 'Pendrive de Código',
    itemIcon: 'assets/hub/items/pendrive.png',
    giver: 'Raphael Jamil',
    pickupPlace: 'BIBLIOTECA',
    target: 'Lucas Coelho',
    reward: 5,
    offerText:
        'Opa, me dá uma força? Deixei meu pendrive com os códigos da revisão lá na '
        'Biblioteca e o Lucas Coelho tá precisando dele. Busca lá e entrega pra ele? '
        'Te pago 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Aí sim!! O Raphael Jamil salvou demais com esse pendrive de revisão. '
        'Valeu por trazer — pega essas 5 moedas!',
    deliverLabel: 'Entregar pendrive (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_carregador_lucas_coelho',
    title: 'CARREGADOR DO LUCAS COELHO',
    itemName: 'Carregador de Notebook',
    itemIcon: 'assets/hub/items/carregador.png',
    giver: 'Lucas Coelho',
    pickupPlace: 'PRÉDIO 34',
    target: 'Raphael Jamil',
    reward: 6,
    offerText:
        'Salve! O notebook do Raphael Jamil tá quase descarregando e eu deixei meu '
        'carregador lá no Prédio 34. Busca lá e leva pra ele? Vale 6 moedas!',
    acceptLabel: 'Aceitar missão (+6 moedas)',
    deliveryText:
        'Salvou meu notebook nos 2% de bateria!! O Lucas Coelho é fera demais. '
        'Muito obrigado — toma essas 6 moedas!',
    deliverLabel: 'Entregar carregador (+6 moedas)',
  ),
];

/// Gerencia a missão ativa, missões já concluídas e o prêmio em moedas.
class HubQuestService extends ChangeNotifier {
  HubQuestService({
    this.perfilRepository = const PerfilRepository(),
    this.persist = true,
  });

  static const String _completedKey = 'hub.quests.completed';
  static const String _activeKey = 'hub.quests.active';
  static const String _hasItemKey = 'hub.quests.has_item';
  static const String _giverLastTierKey = 'hub.quests.giver_tiers';

  String get _scopedCompletedKey => SaveSlotService.instance.key(_completedKey);
  String get _scopedActiveKey => SaveSlotService.instance.key(_activeKey);
  String get _scopedHasItemKey => SaveSlotService.instance.key(_hasItemKey);
  String get _scopedGiverLastTierKey => SaveSlotService.instance.key(_giverLastTierKey);

  final PerfilRepository perfilRepository;
  final bool persist;

  final Set<String> _completed = {};
  final Map<String, int> _giverLastTier = {};
  HubQuest? _active;
  bool _hasItem = false;
  HubQuestNotice? _notice;

  HubQuest? get active => _active;
  bool get hasItem => _hasItem;
  Set<String> get completed => Set.unmodifiable(_completed);
  HubQuestNotice? get notice => _notice;
  String? get rewardNotice => _notice?.text;

  /// Mapa `itemIcon -> quantidade coletada` (missões concluídas + item em mãos).
  Map<String, int> get collectedCounts {
    final counts = <String, int>{};
    for (final q in kHubQuests) {
      if (_completed.contains(q.id)) {
        counts[q.itemIcon] = (counts[q.itemIcon] ?? 0) + 1;
      }
    }
    final current = _active;
    if (current != null && _hasItem) {
      counts[current.itemIcon] = (counts[current.itemIcon] ?? 0) + 1;
    }
    return counts;
  }

  Future<void> load() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _completed
        ..clear()
        ..addAll(prefs.getStringList(_scopedCompletedKey) ?? const []);
      _giverLastTier.clear();
      for (final entry in prefs.getStringList(_scopedGiverLastTierKey) ?? const <String>[]) {
        final sep = entry.lastIndexOf(':');
        if (sep <= 0) continue;
        final tier = int.tryParse(entry.substring(sep + 1));
        if (tier != null) {
          _giverLastTier[entry.substring(0, sep)] = tier;
        }
      }
      final activeId = prefs.getString(_scopedActiveKey);
      _active = activeId == null ? null : _byId(activeId);
      _hasItem = prefs.getBool(_scopedHasItemKey) ?? false;
      final chosenNpc = SelectedCharacterService.instance.current.npcName;
      if (_active == null ||
          _completed.contains(_active!.id) ||
          (chosenNpc != null && (_active!.giver == chosenNpc || _active!.target == chosenNpc))) {
        _active = null;
        _hasItem = false;
      }
      notifyListeners();
    } catch (_) {}
  }

  /// Cancela uma missão ativa de save antigo caso o destinatário ou NPC de
  /// coleta ainda não esteja desbloqueado/disponível no campus.
  void dropUnavailableActive({
    int? unlockedTier,
    bool Function(String npcName)? isNpcAvailable,
  }) {
    final current = _active;
    if (current == null) return;
    final targetLocked =
        (unlockedTier != null && npcUnlockTier(current.target) > unlockedTier) ||
        (isNpcAvailable != null && !isNpcAvailable(current.target));
    final pickupLocked = current.pickupNpc != null &&
        ((unlockedTier != null && npcUnlockTier(current.pickupNpc!) > unlockedTier) ||
            (isNpcAvailable != null && !isNpcAvailable(current.pickupNpc!)));
    if (targetLocked || pickupLocked) {
      _active = null;
      _hasItem = false;
      notifyListeners();
      unawaited(_save());
    }
  }

  /// Missão disponível que [npcName] pode oferecer agora (só 1 ativa por vez).
  /// Ignora missões cujo remetente ou destinatário seja o personagem escolhido pelo jogador,
  /// ou cujo destinatário/coleta ainda não tenha sido desbloqueado no campus.
  HubQuest? offerFor(
    String npcName, {
    int? unlockedTier,
    bool Function(String npcName)? isNpcAvailable,
  }) {
    if (_active != null) return null;
    if (unlockedTier != null && _giverLastTier[npcName] == unlockedTier) {
      return null;
    }
    final chosenNpc = SelectedCharacterService.instance.current.npcName;
    for (final q in kHubQuests) {
      if (chosenNpc != null && (q.giver == chosenNpc || q.target == chosenNpc)) continue;
      if (unlockedTier != null) {
        if (npcUnlockTier(q.target) > unlockedTier) continue;
        if (q.pickupNpc != null && npcUnlockTier(q.pickupNpc!) > unlockedTier) continue;
      }
      if (isNpcAvailable != null) {
        if (!isNpcAvailable(q.target)) continue;
        if (q.pickupNpc != null && !isNpcAvailable(q.pickupNpc!)) continue;
      }
      if (q.giver == npcName && !_completed.contains(q.id)) return q;
    }
    return null;
  }

  /// Missão ativa cujo item deve ser coletado com [npcName].
  HubQuest? pickupFor(String npcName) {
    final q = _active;
    return q != null && !_hasItem && q.pickupNpc == npcName ? q : null;
  }

  /// Missão ativa cujo item já foi coletado e deve ser entregue para [npcName].
  HubQuest? deliveryFor(String npcName) {
    final q = _active;
    return q != null && _hasItem && q.target == npcName ? q : null;
  }

  void accept(HubQuest quest) {
    if (_completed.contains(quest.id)) return;
    _active = quest;
    _hasItem = false;
    _notice = HubQuestNotice(
      icon: quest.itemIcon,
      text: 'MISSÃO ACEITA • BUSQUE EM ${quest.pickupSummary}',
      isReward: false,
    );
    notifyListeners();
    unawaited(_save());
  }

  void collectActiveItem() {
    final quest = _active;
    if (quest == null || _hasItem) return;
    _hasItem = true;
    _notice = HubQuestNotice(
      icon: quest.itemIcon,
      text: 'ITEM COLETADO: ${quest.itemName.toUpperCase()}',
      isReward: false,
    );
    notifyListeners();
    unawaited(_save());
  }

  Future<int> completeActive({int? unlockedTier}) async {
    final quest = _active;
    if (quest == null || !_hasItem) return 0;
    _active = null;
    _hasItem = false;
    _completed.add(quest.id);
    if (unlockedTier != null) {
      _giverLastTier[quest.giver] = unlockedTier;
    }
    _notice = HubQuestNotice(
      icon: quest.itemIcon,
      text: '+${quest.reward} MOEDAS • ${quest.itemName.toUpperCase()} ENTREGUE',
      isReward: true,
    );
    notifyListeners();
    await perfilRepository.adicionarSaldo(quest.reward);
    await _save();
    return quest.reward;
  }

  void clearRewardNotice() {
    if (_notice == null) return;
    _notice = null;
    notifyListeners();
  }

  HubQuest? _byId(String id) {
    for (final q in kHubQuests) {
      if (q.id == id) return q;
    }
    return null;
  }

  Future<void> clearAll() async {
    _completed.clear();
    _giverLastTier.clear();
    _active = null;
    _hasItem = false;
    _notice = null;
    notifyListeners();
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_scopedCompletedKey);
      await prefs.remove(_scopedActiveKey);
      await prefs.remove(_scopedHasItemKey);
      await prefs.remove(_scopedGiverLastTierKey);
    } catch (_) {}
  }

  Future<void> _save() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_scopedCompletedKey, _completed.toList()..sort());
      await prefs.setStringList(
        _scopedGiverLastTierKey,
        [for (final e in _giverLastTier.entries) '${e.key}:${e.value}']..sort(),
      );
      if (_active == null) {
        await prefs.remove(_scopedActiveKey);
        await prefs.remove(_scopedHasItemKey);
      } else {
        await prefs.setString(_scopedActiveKey, _active!.id);
        await prefs.setBool(_scopedHasItemKey, _hasItem);
      }
    } catch (_) {}
  }
}
