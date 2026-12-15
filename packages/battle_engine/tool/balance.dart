// Sweeps the stage's enemy power and prints the auto-battle win rate.
// Run: dart run tool/balance.dart
// ignore_for_file: avoid_print
import 'package:battle_engine/battle_engine.dart';

void main() {
  const ai = BattleAi();
  for (final power in [1.0, 1.1, 1.2, 1.25, 1.3, 1.4]) {
    var wins = 0, actions = 0;
    const runs = 1000;
    for (var seed = 0; seed < runs; seed++) {
      final b = Battle(
        player: buildSide(defaultLineup, Side.player),
        enemy: buildSide(stageBachDang.enemies, Side.enemy, power: power),
        seed: seed,
      );
      while (!b.isOver) {
        ai.play(b, ai.choose(b));
      }
      if (b.winner == Side.player) wins++;
      actions += b.actionCount;
    }
    print(
      'enemy power ${power.toStringAsFixed(2)}: '
      'player wins ${(wins / runs * 100).toStringAsFixed(1)}%, '
      '${(actions / runs).toStringAsFixed(1)} actions',
    );
  }
}
