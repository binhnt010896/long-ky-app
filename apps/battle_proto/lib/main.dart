import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/battle_game.dart';
import 'hud/hud.dart';

/// Long Ky Battle — combat prototype. One stage: the Trần team against
/// Ô Mã Nhi at Bạch Đằng, 1288.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const BattleProtoApp());
}

class BattleProtoApp extends StatefulWidget {
  const BattleProtoApp({super.key});

  @override
  State<BattleProtoApp> createState() => _BattleProtoAppState();
}

class _BattleProtoAppState extends State<BattleProtoApp> {
  final _game = BattleGame(
    slow: double.tryParse(Uri.base.queryParameters['slow'] ?? '') ?? 1,
    fullEnergy: Uri.base.queryParameters['ult'] == '1',
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Long Ky Battle — prototype',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFFF2C14E),
      ),
      home: Scaffold(
        backgroundColor: const Color(0xFF15121C),
        body: GameWidget<BattleGame>(
          game: _game,
          overlayBuilderMap: {'hud': (context, game) => Hud(game)},
          initialActiveOverlays: const ['hud'],
          loadingBuilder: (_) =>
              const Center(child: CircularProgressIndicator()),
        ),
      ),
    );
  }
}
