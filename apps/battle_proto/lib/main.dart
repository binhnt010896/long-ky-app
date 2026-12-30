import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'content.dart';
import 'game/battle_game.dart';
import 'home/home_screen.dart';
import 'hud/hud.dart';
import 'landscape.dart';
import 'map/stage_map.dart';
import 'progress_store.dart';

/// Long Chiến — prototype: the citadel, where the army grows; the chapter map;
/// and the battles fought from it with the five starter heroes.
///
/// `?rich=1` in the URL starts with plenty to spend and saves nothing;
/// `?from=11` starts at stage 11 with a team to match, and saves nothing.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadContent();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final from = int.tryParse(Uri.base.queryParameters['from'] ?? '');
  final start = content.stagesInOrder
      .where((s) => s.number == from)
      .firstOrNull;
  runApp(
    BattleProtoApp(
      start != null
          ? ProgressStore.at(start)
          : Uri.base.queryParameters['rich'] == '1'
          ? ProgressStore.rich()
          : await ProgressStore.load(),
    ),
  );
}

class BattleProtoApp extends StatefulWidget {
  const BattleProtoApp(this.store, {super.key});
  final ProgressStore store;

  @override
  State<BattleProtoApp> createState() => _BattleProtoAppState();
}

class _BattleProtoAppState extends State<BattleProtoApp> {
  late final _game = BattleGame(
    widget.store,
    slow: double.tryParse(Uri.base.queryParameters['slow'] ?? '') ?? 1,
    fullEnergy: Uri.base.queryParameters['ult'] == '1',
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Long Chiến — prototype',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFFF2C14E),
      ),
      builder: (_, child) => LandscapeFrame(child: child!),
      home: Scaffold(
        backgroundColor: const Color(0xFF15121C),
        // Browsers hold sound back until the first tap.
        body: Listener(
          onPointerUp: (_) => _game.audio.unlock(),
          child: GameWidget<BattleGame>(
            game: _game,
            overlayBuilderMap: {
              BattleGame.homeOverlay: (context, game) => HomeScreen(game),
              BattleGame.mapOverlay: (context, game) => StageMap(game),
              BattleGame.hudOverlay: (context, game) => Hud(game),
            },
            initialActiveOverlays: const [BattleGame.homeOverlay],
            loadingBuilder: (_) =>
                const Center(child: CircularProgressIndicator()),
          ),
        ),
      ),
    );
  }
}
