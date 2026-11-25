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
    this.taskZoneIndex = 0,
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

  /// Índice do objeto `type="task"` dentro da interna `.tmx` (para prédios com mais de um ponto de task, como Sala34).
  final int taskZoneIndex;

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
    giver: 'Ane Madjarian',
    pickupPlace: 'BIBLIOTECA',
    target: 'Camila Menezes',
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
    giver: 'Bruno Mesquita',
    pickupPlace: 'CANTINA',
    target: 'Ane Madjarian',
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
    giver: 'Kaiky França',
    pickupPlace: 'DCE',
    target: 'Kayky Marques',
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
    target: 'Rafael Jardim',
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
    giver: 'Camila Menezes',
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
    giver: 'Guilherme Zuim',
    pickupPlace: 'DCE',
    target: 'Izadora Galarza',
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
    giver: 'Izadora Galarza',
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
    giver: 'Rafael Jardim',
    pickupNpc: 'Felipe Belém',
    pickupText:
        'Ah, a chave do laboratório! Pode levar pro Bruno, mas fala '
        'pra ele testar todos os casos-base antes de entregar o código!',
    pickupLabel: 'Pegar chave do lab',
    target: 'Bruno Mesquita',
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
    giver: 'Marcos Paulo',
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
    target: 'Guilherme Zuim',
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
    giver: 'Hector Braz',
    pickupNpc: 'Felipe Belém',
    pickupText:
        'Com certeza! Aqui está a apostila de laços e condicionais para o Bruno. '
        'Diz pra ele praticar bastante while e for!',
    pickupLabel: 'Pegar apostila de lógica',
    target: 'Bruno Mesquita',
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
    id: 'quest_cafe_pedro_augusto_2',
    title: 'CAFÉ PRO PEDRO ITALO',
    itemName: 'Café Expresso',
    itemIcon: 'assets/hub/items/cafe.png',
    giver: 'Pedro Augusto',
    pickupPlace: 'CANTINA',
    target: 'Pedro Italo',
    reward: 5,
    offerText:
        'O Pedro Italo tá virando a noite revisando grafos! Passa na Cantina, pega '
        'um café expresso pra ele e entrega lá? Te pago 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Aí sim! Esse café expresso da Cantina deu uma sobrevida enorme nos estudos. '
        'Toma essas 5 moedas!',
    deliverLabel: 'Entregar café (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_cracha_dce_camila',
    title: 'CRACHÁ NO DCE',
    itemName: 'Crachá do Diretório',
    itemIcon: 'assets/hub/items/cracha.png',
    giver: 'Camila Menezes',
    pickupPlace: 'DCE',
    target: 'Ane Madjarian',
    reward: 5,
    offerText:
        'A Ane deixou o crachá do diretório acadêmico lá dentro do DCE! '
        'Consegue entrar no DCE, pegar o crachá e levar pra ela? Vale 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Ai, que alívio! Achei que tinha perdido meu crachá lá no DCE. '
        'Muito obrigada — pega essas 5 moedas!',
    deliverLabel: 'Entregar crachá (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_garrafa_espo_arthur',
    title: 'GARRAFA NO COMPLEXO',
    itemName: 'Garrafa Térmica',
    itemIcon: 'assets/hub/items/garrafa.png',
    giver: 'Arthur Victor',
    pickupPlace: 'COMPLEXO ESPORTIVO',
    target: 'Clarisse Assis',
    reward: 5,
    offerText:
        'A Clarisse esqueceu a garrafa térmica dela lá dentro do Complexo Esportivo depois do treino! '
        'Consegue entrar lá, pegar a garrafa e entregar pra ela? Te dou 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Opa, você buscou minha garrafa térmica lá dentro do Complexo Esportivo?! '
        'Muito obrigada — pega essas 5 moedas!',
    deliverLabel: 'Entregar garrafa (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_chave_galpa_clarisse',
    title: 'CHAVE NO GALPÃO A',
    itemName: 'Chave da Bancada',
    itemIcon: 'assets/hub/items/chave.png',
    giver: 'Clarisse Assis',
    pickupPlace: 'GALPÃO A',
    target: 'Daniel Gomes',
    reward: 5,
    offerText:
        'O Daniel Gomes precisa da chave da bancada que ficou lá dentro do Galpão A! '
        'Entra no Galpão A, pega a chave e leva pra ele? Vale 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Boa! Com essa chave do Galpão A já consigo ligar o protótipo da bancada. '
        'Valeu demais — toma essas 5 moedas!',
    deliverLabel: 'Entregar chave (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_carregador_galpb_daniel_g',
    title: 'CARREGADOR NO GALPÃO B',
    itemName: 'Carregador de Bancada',
    itemIcon: 'assets/hub/items/carregador.png',
    giver: 'Daniel Gomes',
    pickupPlace: 'GALPÃO B',
    target: 'Davi Martins',
    reward: 5,
    offerText:
        'Deixei o carregador do Davi Martins lá na mesa do Galpão B! '
        'Consegue entrar no Galpão B, pegar o carregador e levar pra ele? Te pago 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Salvou meu notebook! Achei que tinha perdido esse carregador lá no Galpão B. '
        'Toma essas 5 moedas!',
    deliverLabel: 'Entregar carregador (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_apostila_p10_davi',
    title: 'APOSTILA NO PRÉDIO 10',
    itemName: 'Apostila de Algoritmos',
    itemIcon: 'assets/hub/items/apostila.png',
    giver: 'Davi Martins',
    pickupPlace: 'PRÉDIO 10',
    target: 'Julia Batista',
    reward: 5,
    offerText:
        'A Julia Batista esqueceu a apostila de algoritmos lá dentro do Prédio 10! '
        'Entra lá, pega na mesa e entrega pra ela? Te dou 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Ufa! Minha apostila tava lá no Prédio 10 mesmo! Muito obrigada pela ajuda — '
        'toma essas 5 moedas!',
    deliverLabel: 'Entregar apostila (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_calculadora_p47_julia',
    title: 'CALCULADORA NO PRÉDIO 47',
    itemName: 'Calculadora Científica',
    itemIcon: 'assets/hub/items/calculadora.png',
    giver: 'Julia Batista',
    pickupPlace: 'PRÉDIO 47',
    target: 'Arthur Victor',
    reward: 5,
    offerText:
        'O Arthur Victor deixou a calculadora científica lá na sala do Prédio 47! '
        'Consegue entrar no Prédio 47, pegar lá e devolver pra ele? Vale 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Aí sim! Minha calculadora do Prédio 47 voltou bem a tempo da atividade. '
        'Pega essas 5 moedas!',
    deliverLabel: 'Entregar calculadora (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_livro_p84_ane',
    title: 'LIVRO NO PRÉDIO 84',
    itemName: 'Livro de Estruturas',
    itemIcon: 'assets/hub/items/livro.png',
    giver: 'Julia Batista',
    pickupPlace: 'PRÉDIO 84',
    target: 'Bruno Mesquita',
    reward: 5,
    offerText:
        'Ficou um livro de estruturas de dados reservado pro Bruno lá dentro do Prédio 84! '
        'Entra no Prédio 84, pega o livro e entrega pra ele? Te pago 5 moedas!',
    acceptLabel: 'Aceitar missão (+5 moedas)',
    deliveryText:
        'Show! Esse livro que tava lá no Prédio 84 vai destravar meu código. '
        'Valeu demais — toma essas 5 moedas!',
    deliverLabel: 'Entregar livro (+5 moedas)',
  ),
  HubQuest(
    id: 'quest_pendrive_p34_sala1',
    title: 'PENDRIVE NO PRÉDIO 34',
    itemName: 'Pendrive do Laboratório',
    itemIcon: 'assets/hub/items/pendrive.png',
    giver: 'Arthur Victor',
    pickupPlace: 'PRÉDIO 34',
    taskZoneIndex: 0,
    target: 'Felipe Guerzoni',
    reward: 6,
    offerText:
        'O Felipe Guerzoni esqueceu o pendrive do laboratório numa bancada lá dentro do Prédio 34! '
        'Entra no Prédio 34, pega o pendrive e leva pra ele? Te dou 6 moedas!',
    acceptLabel: 'Aceitar missão (+6 moedas)',
    deliveryText:
        'Caramba, achei que tinha perdido esse pendrive lá no Prédio 34! '
        'Salvou meu projeto — toma essas 6 moedas!',
    deliverLabel: 'Entregar pendrive (+6 moedas)',
  ),
  HubQuest(
    id: 'quest_caderno_p34_sala2',
    title: 'CADERNO NO PRÉDIO 34',
    itemName: 'Caderno de Laboratório',
    itemIcon: 'assets/hub/items/caderno.png',
    giver: 'Daniel Gomes',
    pickupPlace: 'PRÉDIO 34',
    taskZoneIndex: 1,
    target: 'Gabriel Nogueira',
    reward: 6,
    offerText:
        'O Gabriel Nogueira deixou o caderno de laboratório na sala de baixo do Prédio 34! '
        'Busca lá dentro do Prédio 34 e entrega pra ele? Vale 6 moedas!',
    acceptLabel: 'Aceitar missão (+6 moedas)',
    deliveryText:
        'Boa!! Meu caderno de laboratório do Prédio 34 tá cheio de anotações importantes. '
        'Valeu demais — pega essas 6 moedas!',
    deliverLabel: 'Entregar caderno (+6 moedas)',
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

  /// Cancela uma missão ativa de save antigo caso o destinatário ou NPC/local de
  /// coleta ainda não esteja desbloqueado/disponível no campus.
  void dropUnavailableActive({
    int? unlockedTier,
    bool Function(String npcName)? isNpcAvailable,
    bool Function(String placeName)? isPlaceAvailable,
  }) {
    final current = _active;
    if (current == null) return;
    final targetLocked =
        (unlockedTier != null && npcUnlockTier(current.target) > unlockedTier) ||
        (isNpcAvailable != null && !isNpcAvailable(current.target));
    final pickupLocked = current.pickupNpc != null &&
        ((unlockedTier != null && npcUnlockTier(current.pickupNpc!) > unlockedTier) ||
            (isNpcAvailable != null && !isNpcAvailable(current.pickupNpc!)));
    final placeLocked = !_hasItem &&
        current.pickupPlace != null &&
        isPlaceAvailable != null &&
        !isPlaceAvailable(current.pickupPlace!);
    if (targetLocked || pickupLocked || placeLocked) {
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
    bool Function(String placeName)? isPlaceAvailable,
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
      if (isPlaceAvailable != null &&
          q.pickupPlace != null &&
          !isPlaceAvailable(q.pickupPlace!)) {
        continue;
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

  /// Retorna a missão de coleta interna para [buildingLabel]
  /// (priorizando a missão ativa, ou a missão disponível do prédio quando não há outra ativa).
  HubQuest? indoorTaskForBuilding(
    String buildingLabel, {
    int? taskZoneIndex,
    int? unlockedTier,
    bool Function(String npcName)? isNpcAvailable,
  }) {
    if (_hasItem) return null;
    final norm = buildingLabel.trim().toUpperCase();
    final current = _active;
    if (current != null) {
      if (current.pickupPlace?.toUpperCase() == norm &&
          (taskZoneIndex == null || current.taskZoneIndex == taskZoneIndex)) {
        return current;
      }
      return null;
    }
    final chosenNpc = SelectedCharacterService.instance.current.npcName;
    for (final q in kHubQuests) {
      if (q.pickupPlace?.toUpperCase() != norm) continue;
      if (taskZoneIndex != null && q.taskZoneIndex != taskZoneIndex) continue;
      if (_completed.contains(q.id)) continue;
      if (chosenNpc != null && (q.giver == chosenNpc || q.target == chosenNpc)) {
        continue;
      }
      if (unlockedTier != null && npcUnlockTier(q.target) > unlockedTier) {
        continue;
      }
      if (isNpcAvailable != null && !isNpcAvailable(q.target)) continue;
      return q;
    }
    return null;
  }

  /// Coleta o item de uma `task` interna (ativando a missão automaticamente
  /// caso ela ainda não seja a missão ativa).
  void acceptAndCollect(HubQuest quest) {
    if (_completed.contains(quest.id)) return;
    _active = quest;
    _hasItem = true;
    _notice = HubQuestNotice(
      icon: quest.itemIcon,
      text:
          'ITEM COLETADO: ${quest.itemName.toUpperCase()} • ENTREGUE A ${quest.target.toUpperCase()}',
      isReward: false,
    );
    notifyListeners();
    unawaited(_save());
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
