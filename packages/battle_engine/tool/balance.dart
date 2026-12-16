// Sweeps a stage's enemy power and prints the auto-battle win rate of the
// starters' default line-up, using content/long_chien.
// Run: dart run tool/balance.dart [stageId] [gearLevel]
// ignore_for_file: avoid_print
import 'package:battle_engine/battle_engine.dart';
import 'package:battle_engine/content_io.dart';

void main(List<String> args) {
  final data = loadContent();
  final stage = args.isEmpty
      ? data.stagesInOrder.first
      : data.stage(args.first) ?? (throw ArgumentError('no stage ${args[0]}'));
  final level = args.length < 2 ? data.starterGearLevel : int.parse(args[1]);
  print('${stage.name}: gear level $level, set power ${stage.enemyPower}');
  for (final f in [0.9, 0.95, 1.0, 1.05, 1.1]) {
    final power = stage.enemyPower * f;
    final r = simulateStage(
      data,
      stage,
      runs: 1000,
      gearLevel: level,
      enemyPower: power,
    );
    print(
      'enemy power ${power.toStringAsFixed(2)}: '
      'player wins ${(r.winRate * 100).toStringAsFixed(1)}%, '
      'out of rounds ${(r.outOfRoundsRate * 100).toStringAsFixed(1)}%, '
      'wins take ${r.roundsPerWin.toStringAsFixed(1)} rounds',
    );
  }
}
