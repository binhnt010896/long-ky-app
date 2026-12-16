import 'dart:convert';

import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/services.dart';

/// The game content from content/long_chien (edited in the Long Chiến
/// admin), loaded once at start-up.
late final GameData content;

/// The stage the prototype plays: the first boss stage.
StageDef get currentStage =>
    content.stagesInOrder.firstWhere((s) => s.isBossStage);

Future<void> loadContent() async {
  content = GameData.fromJson({
    for (final name in contentFiles)
      name: jsonDecode(
        await rootBundle.loadString('assets/long_chien/$name.json'),
      ),
  });
}
