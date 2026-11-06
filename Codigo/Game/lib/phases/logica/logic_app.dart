import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'duel/logic_duel_game.dart';

void main() => runApp(const LogicApp());

class LogicApp extends StatelessWidget {
  const LogicApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: LogicDuelGame.stageName,
    debugShowCheckedModeBanner: false,
    home: const LogicScreen(),
  );
}

class LogicScreen extends StatefulWidget {
  const LogicScreen({super.key, this.onExit});

  final VoidCallback? onExit;

  @override
  State<LogicScreen> createState() => _LogicScreenState();
}

class _LogicScreenState extends State<LogicScreen> {
  late LogicDuelGame _game;
  final FocusNode _focus = FocusNode();
  int _checkpoint = 0;

  @override
  void initState() {
    super.initState();
    _newGame();
  }

  void _newGame() {
    _game = LogicDuelGame(
      withBridgeArena: true,
      checkpoint: _checkpoint,
      onCheckpoint: (checkpoint) => _checkpoint = checkpoint,
      onExit: widget.onExit,
      onFinished: (won) {
        Future<void>.delayed(Duration(seconds: won ? 4 : 2), () {
          if (!mounted) return;
          if (won) _checkpoint = 0;
          setState(_newGame);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _focus.requestFocus(),
          );
        });
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: GameWidget<LogicDuelGame>(
      key: ObjectKey(_game),
      game: _game,
      focusNode: _focus,
    ),
  );
}
