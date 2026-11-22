// Tela da prova: uma folha de papel na mesa, o cartão-resposta ao lado e o
// professor de olho. Depois da entrega, a correção em caneta vermelha.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shared/settings/game_settings.dart';
import '../../shared/settings/key_labels.dart';
import 'exam_paper.dart';
import 'quiz_controller.dart';

TextStyle _ink(double size, {Color color = ExamColors.ink, double height = 1.4}) =>
    TextStyle(fontFamily: 'PressStart2P', fontSize: size, color: color, height: height);

class QuizOverlay extends StatefulWidget {
  const QuizOverlay({super.key, required this.controller});

  final QuizController controller;

  @override
  State<QuizOverlay> createState() => _QuizOverlayState();
}

class _QuizOverlayState extends State<QuizOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  )..forward();

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return LayoutBuilder(
      builder: (context, box) {
        final s = math.min(box.maxWidth / 1280, box.maxHeight / 720);
        final u = 3 * s;
        final origin = Offset((box.maxWidth - 1280 * s) / 2, (box.maxHeight - 720 * s) / 2);
        Rect at(double x, double y, double w, double h) => Rect.fromLTWH(origin.dx + x * s, origin.dy + y * s, w * s, h * s);

        final sheet = at(110, 20, 760, 640);
        final card = at(905, 30, 260, 250);
        final buttons = at(905, 296, 260, 110);
        final bubble = at(920, 420, 300, 72);
        final portraitH = 280 * s;

        return AnimatedBuilder(
          animation: _entry,
          builder: (context, _) {
            final t = Curves.easeOutCubic.transform(_entry.value);
            final rise = (1 - t) * 160 * s;
            return Opacity(
              opacity: t,
              child: ListenableBuilder(
                listenable: Listenable.merge([controller, GameSettings.instance]),
                builder: (context, _) => Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: DeskPainter(u: u, origin: origin))),
                    Positioned.fromRect(
                      rect: sheet.translate(0, rise),
                      child: _ExamSheet(controller: controller, s: s, u: u),
                    ),
                    Positioned.fromRect(
                      rect: card.translate(0, rise * 1.3),
                      child: _AnswerCard(controller: controller, s: s, u: u),
                    ),
                    Positioned.fromRect(
                      rect: buttons.translate(0, rise * 1.3),
                      child: _SheetButtons(controller: controller, s: s, u: u),
                    ),
                    Positioned(
                      right: origin.dx + 24 * s - (1 - t) * 200 * s,
                      bottom: origin.dy - 40 * s,
                      height: portraitH,
                      child: Image.asset(
                        controller.teacher.portrait,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                    Positioned.fromRect(
                      rect: bubble,
                      child: _SpeechBubble(text: controller.teacherLine, s: s, u: u),
                    ),
                    Positioned(
                      left: sheet.left,
                      top: sheet.bottom + 16 * s,
                      child: Row(
                        children: [
                          Text(_hints(controller), style: _ink(9 * s, color: const Color(0xFFE9DCC0))),
                          if (controller.phase != QuizPhase.grading) ...[
                            SizedBox(width: 24 * s),
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: controller.phase == QuizPhase.confirming
                                    ? () => controller.confirmSubmit(false)
                                    : controller.exit,
                                child: Text(
                                  GameSettings.instance.touchControlsVisible
                                      ? (controller.phase == QuizPhase.confirming ? 'VOLTAR' : 'SAIR')
                                      : (controller.phase == QuizPhase.confirming ? 'ESC VOLTAR' : 'ESC SAIR'),
                                  style: _ink(9 * s, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (controller.phase == QuizPhase.confirming) ...[
                      const Positioned.fill(child: ColoredBox(color: Color(0x99050B18))),
                      Positioned.fromRect(
                        rect: at(430, 250, 420, 200),
                        child: _ConfirmNote(controller: controller, s: s, u: u),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _hints(QuizController c) {
    if (GameSettings.instance.touchControlsVisible) {
      return switch (c.phase) {
        QuizPhase.answering => 'TOQUE NA ALTERNATIVA OU NO CARTÃO-RESPOSTA',
        QuizPhase.confirming => 'TOQUE PARA CONFIRMAR OU VOLTAR',
        QuizPhase.grading => 'CORRIGINDO PROVA...',
        QuizPhase.review => 'TOQUE NO CARTÃO PARA REVER AS QUESTÕES',
      };
    }
    String key(GameAction action) => keyLabel(GameSettings.instance.keysFor(action).firstOrNull);
    final interact = key(GameAction.interact);
    final updown = '${key(GameAction.moveUp)} ${key(GameAction.moveDown)}';
    final leftright = '${key(GameAction.moveLeft)} ${key(GameAction.moveRight)}';
    return switch (c.phase) {
      QuizPhase.answering => '$leftright QUESTÃO   $updown ALTERNATIVA   $interact OU 1-4 MARCAR',
      QuizPhase.confirming => '$leftright ESCOLHER   $interact CONFIRMAR',
      QuizPhase.grading => '$interact PULAR CORREÇÃO',
      QuizPhase.review => '$leftright QUESTÃO   $updown OPÇÃO   $interact CONFIRMAR',
    };
  }
}

// ---------------------------------------------------------------------------
// Folha

class _ExamSheet extends StatelessWidget {
  const _ExamSheet({required this.controller, required this.s, required this.u});

  final QuizController controller;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final d = c.date;
    String two(int v) => v.toString().padLeft(2, '0');
    final date = '${two(d.day)}/${two(d.month)}/${d.year}';
    final small = _ink(8 * s, color: ExamColors.inkMuted);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: CustomPaint(painter: PaperPainter(u: u, marginX: 56 * s))),
        Padding(
          padding: EdgeInsets.fromLTRB(76 * s, 26 * s, 48 * s, 20 * s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('PUC MINAS · CIÊNCIA DA COMPUTAÇÃO', style: small),
                        SizedBox(height: 10 * s),
                        Text('AVALIAÇÃO DE ${c.quiz.nome.toUpperCase()}', style: _ink(15 * s)),
                        SizedBox(height: 12 * s),
                        Wrap(
                          spacing: 22 * s,
                          runSpacing: 6 * s,
                          children: [
                            Text('PROF.: ${c.teacher.speaker}', style: small),
                            Text('ALUNO(A): ${c.student.toUpperCase()}', style: small),
                            Text('DATA: $date', style: small),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 16 * s),
                  _GradeBox(controller: c, s: s, u: u),
                ],
              ),
              SizedBox(height: 12 * s),
              Container(height: u, color: ExamColors.ink),
              SizedBox(height: u),
              Container(height: u, color: ExamColors.ink),
              SizedBox(height: 16 * s),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(animation),
                      child: child,
                    ),
                  ),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...previous, ?current],
                  ),
                  child: _QuestionView(
                    key: ValueKey((c.current, c.questions)),
                    controller: c,
                    index: c.current,
                    s: s,
                    u: u,
                  ),
                ),
              ),
              Row(
                children: [
                  if (c.previousGrade case final grade?) Text('ÚLTIMA NOTA: $grade', style: small),
                  const Spacer(),
                  Text('FOLHA ${c.current + 1}/${c.questions.length}', style: small),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          right: 150 * s,
          top: 30 * s,
          child: IgnorePointer(child: _Stamp(controller: c, s: s)),
        ),
      ],
    );
  }
}

class _QuestionView extends StatelessWidget {
  const _QuestionView({super.key, required this.controller, required this.index, required this.s, required this.u});

  final QuizController controller;
  final int index;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final q = c.questions[index];
    final revealed = c.isRevealed(index);
    final answer = c.answers[index];
    final points = QuizController.formatGrade(c.pointsEach);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text('QUESTÃO ${index + 1}', style: _ink(13 * s)),
            SizedBox(width: 12 * s),
            Text('($points PONTOS)', style: _ink(8 * s, color: ExamColors.inkMuted)),
            const Spacer(),
            if (revealed)
              _AnimatedMark(key: ValueKey(('mark', index)), right: c.isCorrect(index), size: 34 * s, u: u),
            if (revealed && answer == null) ...[
              SizedBox(width: 8 * s),
              Text('EM BRANCO', style: _ink(9 * s, color: ExamColors.red)),
            ],
          ],
        ),
        SizedBox(height: 16 * s),
        Text(q.pergunta.conteudo, style: _ink(12 * s, height: 1.75)),
        SizedBox(height: 18 * s),
        for (var i = 0; i < q.options.length; i++)
          _AlternativeRow(
            letter: QuizController.letters[i],
            text: q.options[i].texto,
            marked: answer == i,
            highlighted: !GameSettings.instance.touchControlsVisible &&
                c.phase == QuizPhase.answering &&
                c.cursor == i,
            circled: revealed && i == q.correct,
            crossed: revealed && answer == i && i != q.correct,
            s: s,
            u: u,
            onHover: c.phase == QuizPhase.answering ? () => c.hover(i) : null,
            onTap: c.phase == QuizPhase.answering ? () => c.mark(i) : null,
          ),
        const Spacer(),
        if (revealed && q.pergunta.explicacao != null)
          _TeacherNote(text: q.pergunta.explicacao!, teacher: c.teacher.speaker, s: s, u: u),
      ],
    );
  }
}

class _AlternativeRow extends StatelessWidget {
  const _AlternativeRow({
    required this.letter,
    required this.text,
    required this.marked,
    required this.highlighted,
    required this.circled,
    required this.crossed,
    required this.s,
    required this.u,
    required this.onHover,
    required this.onTap,
  });

  final String letter;
  final String text;
  final bool marked;
  final bool highlighted;
  final bool circled;
  final bool crossed;
  final double s;
  final double u;
  final VoidCallback? onHover;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bubble = 30 * s;
    return MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: onHover == null ? null : (_) => onHover!(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: EdgeInsets.only(bottom: 8 * s),
          padding: EdgeInsets.symmetric(horizontal: 10 * s, vertical: 8 * s),
          color: highlighted ? ExamColors.highlight : Colors.transparent,
          child: Row(
            children: [
              SizedBox.square(
                dimension: bubble,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: marked ? 1 : 0),
                  duration: Duration(milliseconds: marked ? 280 : 120),
                  builder: (context, fill, _) => CustomPaint(
                    painter: BubblePainter(u: u * 0.75, letter: letter, fill: fill, circled: circled, crossed: crossed),
                  ),
                ),
              ),
              SizedBox(width: 16 * s),
              Expanded(child: Text(text, style: _ink(10.5 * s, height: 1.6))),
            ],
          ),
        ),
      ),
    );
  }
}

/// Comentário do professor no pé da folha, em caneta vermelha.
class _TeacherNote extends StatelessWidget {
  const _TeacherNote({required this.text, required this.teacher, required this.s, required this.u});

  final String text;
  final String teacher;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: PixelBoxPainter(u: u * 0.67, color: ExamColors.red, fill: const Color(0x14C8323C)),
      child: Padding(
        padding: EdgeInsets.all(12 * s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('COMENTÁRIO DO PROF. $teacher:', style: _ink(8 * s, color: ExamColors.red)),
            SizedBox(height: 8 * s),
            Text(text, style: _ink(9 * s, color: ExamColors.red, height: 1.6)),
          ],
        ),
      ),
    );
  }
}

class _AnimatedMark extends StatelessWidget {
  const _AnimatedMark({super.key, required this.right, required this.size, required this.u});

  final bool right;
  final double size;
  final double u;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 320),
        builder: (context, v, _) => CustomPaint(painter: RedMarkPainter(u: u, right: right, progress: v)),
      ),
    );
  }
}

class _GradeBox extends StatelessWidget {
  const _GradeBox({required this.controller, required this.s, required this.u});

  final QuizController controller;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    final shown = controller.gradeShown;
    return SizedBox(
      width: 112 * s,
      height: 78 * s,
      child: CustomPaint(
        painter: PixelBoxPainter(u: u * 0.67, color: ExamColors.ink),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(left: 8 * s, top: 8 * s, child: Text('NOTA', style: _ink(7 * s, color: ExamColors.inkMuted))),
            if (shown)
              Positioned.fill(
                top: 14 * s,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 700),
                  builder: (context, v, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      Opacity(
                        opacity: (v * 2).clamp(0.0, 1.0),
                        child: Text(controller.grade, style: _ink(20 * s, color: ExamColors.red)),
                      ),
                      Positioned.fill(
                        left: 8 * s,
                        right: 8 * s,
                        top: 4 * s,
                        bottom: 4 * s,
                        child: CustomPaint(painter: RedCirclePainter(u: u * 0.67, progress: v)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Carimbo de aprovado/reprovado que bate na folha junto com a nota.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.controller, required this.s});

  final QuizController controller;
  final double s;

  @override
  Widget build(BuildContext context) {
    if (!controller.gradeShown) return const SizedBox.shrink();
    final label = controller.passed ? 'APROVADO' : 'ESTUDE MAIS';
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0.0, 1.0) * 0.82,
        child: Transform.rotate(angle: -0.18, child: Transform.scale(scale: 2.2 - 1.2 * v, child: child)),
      ),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 10 * s),
        decoration: BoxDecoration(border: Border.all(color: ExamColors.red, width: 4 * s)),
        child: Text(label, style: _ink(16 * s, color: ExamColors.red, height: 1)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cartão-resposta e botões

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.controller, required this.s, required this.u});

  final QuizController controller;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final options = c.questions.map((q) => q.options.length).fold(0, math.max);
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: PaperPainter(
              u: u,
              color: ExamColors.card,
              edge: ExamColors.cardEdge,
              holes: false,
              dogEar: false,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16 * s, 16 * s, 16 * s, 12 * s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('CARTÃO-RESPOSTA', style: _ink(9 * s, color: ExamColors.cardInk), textAlign: TextAlign.center),
              SizedBox(height: 8 * s),
              Row(
                children: [
                  SizedBox(width: 34 * s),
                  for (var j = 0; j < options; j++)
                    Expanded(
                      child: Text(
                        QuizController.letters[j],
                        textAlign: TextAlign.center,
                        style: _ink(7 * s, color: ExamColors.cardInk),
                      ),
                    ),
                  SizedBox(width: 26 * s),
                ],
              ),
              SizedBox(height: 4 * s),
              for (var i = 0; i < c.questions.length; i++)
                Expanded(child: _CardRow(controller: c, index: i, options: options, s: s, u: u)),
            ],
          ),
        ),
      ],
    );
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow({
    required this.controller,
    required this.index,
    required this.options,
    required this.s,
    required this.u,
  });

  final QuizController controller;
  final int index;
  final int options;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final q = c.questions[index];
    final answer = c.answers[index];
    final revealed = c.isRevealed(index);
    final active = c.current == index;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => c.goTo(index),
        child: Container(
          color: active ? ExamColors.highlight : Colors.transparent,
          padding: EdgeInsets.symmetric(vertical: 3 * s),
          child: Row(
            children: [
              SizedBox(
                width: 34 * s,
                child: Text((index + 1).toString().padLeft(2, '0'), style: _ink(9 * s, color: ExamColors.cardInk)),
              ),
              for (var j = 0; j < options; j++)
                Expanded(
                  child: j >= q.options.length
                      ? const SizedBox.shrink()
                      : Center(
                          child: SizedBox.square(
                            dimension: 22 * s,
                            child: CustomPaint(
                              painter: BubblePainter(
                                u: u * 0.6,
                                letter: '',
                                fill: answer == j ? 1 : 0,
                                ink: ExamColors.cardInk,
                                circled: revealed && j == q.correct && answer != j,
                                crossed: revealed && answer == j && j != q.correct,
                              ),
                            ),
                          ),
                        ),
                ),
              SizedBox(
                width: 26 * s,
                height: 20 * s,
                child: revealed
                    ? _AnimatedMark(key: ValueKey(('card', index)), right: c.isCorrect(index), size: 20 * s, u: u * 0.6)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetButtons extends StatelessWidget {
  const _SheetButtons({required this.controller, required this.s, required this.u});

  final QuizController controller;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return switch (c.phase) {
      QuizPhase.answering || QuizPhase.confirming => Align(
          alignment: Alignment.topCenter,
          child: _PaperButton(
            label: c.blanks == 0 ? 'ENTREGAR PROVA' : 'ENTREGAR (${c.answeredCount}/${c.questions.length})',
            selected: c.phase == QuizPhase.answering && c.cursor == c.submitSlot,
            primary: c.blanks == 0,
            s: s,
            u: u,
            onHover: () => c.hover(c.submitSlot),
            onTap: c.submit,
          ),
        ),
      QuizPhase.grading => const SizedBox.shrink(),
      QuizPhase.review => Column(
          children: [
            _PaperButton(
              label: 'REFAZER PROVA',
              selected: c.cursor == 0,
              s: s,
              u: u,
              onHover: () => c.hover(0),
              onTap: c.retry,
            ),
            SizedBox(height: 10 * s),
            _PaperButton(
              label: c.canContinue ? 'ENFRENTAR A SENTINELA' : 'SAIR',
              selected: c.cursor == 1,
              s: s,
              u: u,
              onHover: () => c.hover(1),
              onTap: c.continueOrExit,
            ),
          ],
        ),
    };
  }
}

class _PaperButton extends StatelessWidget {
  const _PaperButton({
    required this.label,
    required this.selected,
    required this.s,
    required this.u,
    required this.onHover,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final bool selected;
  final bool primary;
  final double s;
  final double u;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? ExamColors.red : ExamColors.ink;
    final fill = selected
        ? const Color(0xFFFFF4C2)
        : primary
            ? const Color(0xFFF7EFD9)
            : ExamColors.paper;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.04 : 1,
          duration: const Duration(milliseconds: 120),
          child: SizedBox(
            width: double.infinity,
            height: 46 * s,
            child: CustomPaint(
              painter: PixelBoxPainter(u: u * 0.67, color: color, fill: fill, thickness: 2),
              child: Center(child: Text(label, style: _ink(9 * s, color: color, height: 1))),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfirmNote extends StatelessWidget {
  const _ConfirmNote({required this.controller, required this.s, required this.u});

  final QuizController controller;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final blanks = c.blanks;
    final what = blanks == 1 ? '1 questão em branco' : '$blanks questões em branco';
    return Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: PaperPainter(u: u, holes: false))),
        Padding(
          padding: EdgeInsets.all(26 * s),
          child: Column(
            children: [
              Text(
                'Ainda há $what. Entregar mesmo assim?',
                textAlign: TextAlign.center,
                style: _ink(11 * s, height: 1.7),
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: _PaperButton(
                      label: 'ENTREGAR',
                      selected: c.cursor == 0,
                      s: s,
                      u: u,
                      onHover: () => c.hover(0),
                      onTap: () => c.confirmSubmit(true),
                    ),
                  ),
                  SizedBox(width: 16 * s),
                  Expanded(
                    child: _PaperButton(
                      label: 'VOLTAR',
                      selected: c.cursor == 1,
                      s: s,
                      u: u,
                      onHover: () => c.hover(1),
                      onTap: () => c.confirmSubmit(false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Balão de fala do professor, acima do retrato.
class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({required this.text, required this.s, required this.u});

  final String text;
  final double s;
  final double u;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BubblePainter(u: u * 0.67),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14 * s, 12 * s, 14 * s, 18 * s),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Align(
            key: ValueKey(text),
            alignment: Alignment.centerLeft,
            child: Text(text, style: _ink(8.5 * s, height: 1.6)),
          ),
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter({required this.u});

  final double u;

  @override
  void paint(Canvas canvas, Size size) {
    final tail = u * 6;
    final body = Size(size.width, size.height - tail);
    PixelBoxPainter(u: u, color: ExamColors.ink, fill: Colors.white, thickness: 1.5).paint(canvas, body);
    // Rabinho apontando para o professor, embaixo à direita.
    final x = size.width * 0.72;
    for (var i = 0; i < 4; i++) {
      final w = u * (4 - i) * 1.5;
      canvas.drawRect(Rect.fromLTWH(x + i * u, body.height - u + i * u * 1.5, w, u * 1.5), Paint()..color = Colors.white);
      canvas.drawRect(Rect.fromLTWH(x + i * u - u, body.height - u + i * u * 1.5, u, u * 1.5), Paint()..color = ExamColors.ink);
      canvas.drawRect(Rect.fromLTWH(x + i * u + w, body.height - u + i * u * 1.5, u, u * 1.5), Paint()..color = ExamColors.ink);
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.u != u;
}
