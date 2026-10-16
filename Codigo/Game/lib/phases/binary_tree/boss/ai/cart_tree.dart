// Carrega e avalia a árvore de decisão CART do Golpe da Raiz.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import '../../fx/strike_json.dart';

class CartNode {
  CartNode(Map<String, dynamic> json)
    : left = json['esquerda'] as int,
      right = json['direita'] as int,
      feature = json['indice_atributo'] as int,
      threshold = json['limiar'] == null ? 0 : strikeNum(json['limiar']),
      score = strikeNum(json['pontuacao_acerto']);

  final int left;
  final int right;
  final int feature;
  final double threshold;
  final double score;

  bool get isLeaf => left < 0 && right < 0;
}

class CartTree {
  CartTree(Map<String, dynamic> json)
    : columns = [for (final c in json['colunas'] as List) c as String],
      root = json['raiz'] as int,
      nodes = [
        for (final n in json['nos'] as List)
          CartNode(n as Map<String, dynamic>),
      ];

  final List<String> columns;
  final int root;
  final List<CartNode> nodes;

  static Future<CartTree> load(String assetPath) async {
    final raw = await rootBundle.loadString(assetPath);
    return CartTree(jsonDecode(raw) as Map<String, dynamic>);
  }

  double predict(Map<String, double> features) {
    final row = Float32List.fromList([
      for (final c in columns) features[c] ?? 0,
    ]);
    var node = nodes[root];
    while (!node.isLeaf) {
      node =
          nodes[row[node.feature] <= node.threshold ? node.left : node.right];
    }
    return node.score;
  }
}
