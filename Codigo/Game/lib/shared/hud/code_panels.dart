// Os painéis Terminal e Memória das lutas: o Terminal mostra o código que o
// boss está rodando (a linha da vez acesa) e a Memória, as variáveis que
// esse código lê (o valor pisca quando muda: "um = guarda").
//
// Nasceram na fase de Lógica e servem a todas as fases: cada uma escolhe as
// cores num [CodePanelStyle]. Os dois usam a moldura
// `phases/logica/ui/terminal_panel.png` (9 partes). O Terminal fica no canto
// de cima à direita e a Memória embaixo da vida do jogador, à esquerda; o
// centro de cima é da barra do boss (o layout do `BossHud`).

import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/text.dart';

/// Cores e palavras do código de uma fase.
class CodePanelStyle {
  const CodePanelStyle({
    this.framePath = 'phases/logica/ui/terminal_panel.png',
    this.frameBorder = 15,
    this.accent = const Color(0xFF4DF0F7),
    this.danger = const Color(0xFFFF3B4E),
    this.flash = const Color(0xFFFFB347),
    this.flashHot = const Color(0xFFFFE6A3),
    this.keyword = const Color(0xFFFFB347),
    this.number = const Color(0xFF8CF5FF),
    this.text = const Color(0xFFE9DEFF),
    this.dim = const Color(0xFF8B7CA8),
    this.keywords = const {'if', 'else', 'for', 'while'},
    this.literals = const {'DIREITA', 'ESQUERDA'},
  });

  /// Moldura em 9 partes e a largura da borda dela, em pixels da arte.
  final String framePath;
  final double frameBorder;

  /// Linha acesa e o `>` ao lado dela.
  final Color accent;

  /// Linha com erro e o tremor do laço infinito.
  final Color danger;

  /// O piscar de uma variável da Memória quando o valor muda.
  final Color flash;
  final Color flashHot;

  final Color keyword;
  final Color number;
  final Color text;

  /// Título dos painéis e comentários.
  final Color dim;

  /// Palavras pintadas como palavra-chave.
  final Set<String> keywords;

  /// Palavras pintadas como valor (como os números).
  final Set<String> literals;

  /// As cores da fase de Lógica (o padrão).
  static const CodePanelStyle logica = CodePanelStyle();
}

/// O que os painéis mostram. O diretor e os ataques escrevem aqui.
class CodeBoard {
  List<String> _lines = const [];
  List<String> get lines => _lines;

  /// Linha acesa (a que está rodando); null: nenhuma.
  int? activeLine;

  /// Linha com erro (o `=` do bug), desenhada em vermelho.
  int? errorLine;

  /// O código "trava" (laço infinito): o Terminal treme e pisca.
  bool glitch = false;

  /// Título do Terminal (o nome do ataque).
  String title = 'TERMINAL';

  final LinkedHashMap<String, String> _memory = LinkedHashMap();
  final Map<String, double> _flash = {};

  Map<String, String> get memory => Map.unmodifiable(_memory);

  /// Quanto falta do piscar de [name] (0..1).
  double flashOf(String name) => _flash[name] ?? 0;

  void show(List<String> lines, {String? title, int? active}) {
    _lines = List.unmodifiable(lines);
    activeLine = active;
    errorLine = null;
    glitch = false;
    if (title != null) this.title = title;
  }

  /// Guarda [value] em [name] (pisca, como uma atribuição).
  void write(String name, Object value) {
    final text = '$value';
    if (_memory[name] == text && _flash.containsKey(name)) return;
    _memory[name] = text;
    _flash[name] = 1;
  }

  void forget(String name) {
    _memory.remove(name);
    _flash.remove(name);
  }

  void clearCode() {
    _lines = const [];
    activeLine = null;
    errorLine = null;
    glitch = false;
    title = 'TERMINAL';
  }

  void clear() {
    clearCode();
    _memory.clear();
    _flash.clear();
  }

  bool get isEmpty => _lines.isEmpty && _memory.isEmpty;

  void tick(double dt) {
    for (final key in _flash.keys.toList()) {
      final left = _flash[key]! - dt / 0.9;
      if (left <= 0) {
        _flash.remove(key);
      } else {
        _flash[key] = left;
      }
    }
  }
}

class CodePanels extends PositionComponent {
  CodePanels({
    required this.board,
    required this.hidden,
    this.style = CodePanelStyle.logica,
    super.priority,
  });

  final CodeBoard board;
  final bool Function() hidden;
  final CodePanelStyle style;

  late final Image _frame;
  Vector2 _screen = Vector2(1280, 720);
  double _alpha = 0;
  double _clock = 0;
  final Paint _paint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  static const String _font = 'PressStart2P';

  @override
  Future<void> onLoad() async {
    _frame = await Flame.images.load(style.framePath);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _screen = size.clone();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    board.tick(dt);
    final target = hidden() || board.isEmpty ? 0.0 : 1.0;
    _alpha += (target - _alpha) * (1 - math.exp(-8 * dt));
  }

  @override
  void render(Canvas canvas) {
    if (_alpha < 0.02) return;
    final unit = (_screen.y / 720).clamp(0.8, 2.0);
    if (board.lines.isNotEmpty) _renderTerminal(canvas, unit);
    if (board.memory.isNotEmpty) _renderMemory(canvas, unit);
  }

  // ---------------------------------------------------------------------------

  void _renderTerminal(Canvas canvas, double unit) {
    final font = 8.5 * unit;
    final lineHeight = font * 1.75;
    final pad = (style.frameBorder + 9) * unit;
    final longest = board.lines.fold<int>(
      board.title.length,
      (m, l) => math.max(m, l.length),
    );
    final width = math.max(250 * unit, longest * font + pad * 2.2);
    final height = pad * 2 + font * 1.6 + board.lines.length * lineHeight;
    final shake = board.glitch ? math.sin(_clock * 53) * 2 * unit : 0.0;
    final rect = Rect.fromLTWH(
      _screen.x - width - 18 * unit + shake,
      18 * unit,
      width,
      height,
    );
    _drawFrame(canvas, rect, unit);
    var y = rect.top + pad;
    _text(canvas, board.title, Offset(rect.left + pad, y), style.dim, font * 0.85);
    y += font * 1.6;
    for (var i = 0; i < board.lines.length; i++) {
      final line = board.lines[i];
      final active = board.activeLine == i;
      final error = board.errorLine == i;
      if (active || error) {
        final pulse = 0.5 + 0.5 * math.sin(_clock * 8);
        _paint
          ..shader = null
          ..color = (error ? style.danger : style.accent).withValues(
            alpha: _alpha * (0.14 + 0.1 * pulse),
          );
        canvas.drawRect(
          Rect.fromLTWH(
            rect.left + pad * 0.6,
            y - lineHeight * 0.22,
            rect.width - pad * 1.2,
            lineHeight,
          ),
          _paint,
        );
        _text(canvas, '>', Offset(rect.left + pad * 0.25, y), error ? style.danger : style.accent, font);
      }
      _codeLine(canvas, line, Offset(rect.left + pad, y), font, error: error);
      y += lineHeight;
    }
    if (board.glitch && (_clock * 6).floor().isEven) {
      _paint.color = style.danger.withValues(alpha: 0.12 * _alpha);
      canvas.drawRect(rect.deflate(6 * unit), _paint);
    }
  }

  void _renderMemory(Canvas canvas, double unit) {
    final font = 8.5 * unit;
    final lineHeight = font * 1.9;
    final pad = (style.frameBorder + 9) * unit;
    final entries = board.memory.entries.toList();
    final longest = entries.fold<int>(
      7,
      (m, e) => math.max(m, e.key.length + e.value.length + 3),
    );
    final width = math.max(150 * unit, longest * font + pad * 2.1);
    final height = pad * 2 + font * 1.6 + entries.length * lineHeight;
    final rect = Rect.fromLTWH(18 * unit, 74 * unit, width, height);
    _drawFrame(canvas, rect, unit);
    var y = rect.top + pad;
    _text(canvas, 'MEMORIA', Offset(rect.left + pad, y), style.dim, font * 0.85);
    y += font * 1.6;
    for (final MapEntry(key: name, value: value) in entries) {
      final flash = board.flashOf(name);
      if (flash > 0) {
        _paint
          ..shader = null
          ..color = style.flash.withValues(alpha: _alpha * 0.25 * flash);
        canvas.drawRect(
          Rect.fromLTWH(
            rect.left + pad * 0.6,
            y - lineHeight * 0.2,
            rect.width - pad * 1.2,
            lineHeight,
          ),
          _paint,
        );
      }
      _text(canvas, name, Offset(rect.left + pad, y), style.text, font);
      final valueColor = Color.lerp(style.number, style.flashHot, flash)!;
      _text(
        canvas,
        '= $value',
        Offset(rect.left + pad + (name.length + 1) * font, y),
        valueColor,
        font,
      );
      y += lineHeight;
    }
  }

  /// Uma linha de código com as palavras-chave em âmbar e os números em
  /// ciano (fonte monoespaçada: cada caractere tem a largura da fonte).
  void _codeLine(
    Canvas canvas,
    String line,
    Offset at,
    double font, {
    bool error = false,
  }) {
    if (line.trimLeft().startsWith('//')) {
      _text(canvas, line, at, style.dim, font);
      return;
    }
    final tokens = RegExp(r'[A-Za-z_]+|\d+|.').allMatches(line);
    for (final match in tokens) {
      final token = match.group(0)!;
      if (token.trim().isEmpty) continue;
      final color = error && (token == '=')
          ? style.danger
          : style.keywords.contains(token)
          ? style.keyword
          : RegExp(r'^\d+$').hasMatch(token) || style.literals.contains(token)
          ? style.number
          : style.text;
      _text(canvas, token, at + Offset(match.start * font, 0), color, font);
    }
  }

  void _text(Canvas canvas, String text, Offset at, Color color, double size) {
    final shadow = TextPaint(
      style: TextStyle(
        fontFamily: _font,
        fontSize: size,
        color: const Color(0xFF07020D).withValues(alpha: _alpha * 0.8),
      ),
    );
    final paint = TextPaint(
      style: TextStyle(
        fontFamily: _font,
        fontSize: size,
        color: color.withValues(alpha: _alpha),
      ),
    );
    shadow.render(canvas, text, Vector2(at.dx + 1.5, at.dy + 1.5));
    paint.render(canvas, text, Vector2(at.dx, at.dy));
  }

  /// A moldura em 9 partes: cantos fixos (na escala [unit]), bordas e
  /// centro esticados.
  void _drawFrame(Canvas canvas, Rect dst, double unit) {
    final w = _frame.width.toDouble();
    final h = _frame.height.toDouble();
    final b = style.frameBorder;
    final d = b * unit;
    final xs = [0.0, b, w - b, w];
    final ys = [0.0, b, h - b, h];
    final dx = [dst.left, dst.left + d, dst.right - d, dst.right];
    final dy = [dst.top, dst.top + d, dst.bottom - d, dst.bottom];
    _paint
      ..shader = null
      ..color = Color.fromRGBO(255, 255, 255, _alpha);
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        canvas.drawImageRect(
          _frame,
          Rect.fromLTRB(xs[c], ys[r], xs[c + 1], ys[r + 1]),
          Rect.fromLTRB(dx[c], dy[r], dx[c + 1], dy[r + 1]),
          _paint,
        );
      }
    }
  }
}
