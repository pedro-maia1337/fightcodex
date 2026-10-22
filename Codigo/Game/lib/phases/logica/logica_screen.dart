import 'package:flutter/material.dart';

import 'logic_app.dart';

/// Entry point for the logic phase inside the main game.
class TelaLogica extends StatelessWidget {
  const TelaLogica({super.key, this.aoSair});

  final VoidCallback? aoSair;

  @override
  Widget build(BuildContext context) => LogicScreen(onExit: aoSair);
}
