/// Runs many auto battles on a stage to measure how hard it is.
library;

import 'ai.dart';
import 'battle.dart';
import 'codec.dart';
import 'events.dart';
import 'stage.dart';
import 'types.dart';
import 'unit.dart';

class SimResult {
  const SimResult({
    required this.runs,
    required this.wins,
    required this.outOfRounds,
    required this.winRounds,
  });

  final int runs;
  final int wins;

  /// Battles that hit the round limit.
  final int outOfRounds;

  /// Rounds summed over the battles the player won.
  final int winRounds;

  double get winRate => runs == 0 ? 0 : wins / runs;
  double get outOfRoundsRate => runs == 0 ? 0 : outOfRounds / runs;
  double get roundsPerWin => wins == 0 ? 0 : winRounds / wins;

  Map<String, Object?> toJson() => {
    'runs': runs,
    'wins': wins,
    'winRate': winRate,
    'outOfRoundsRate': outOfRoundsRate,
    'roundsPerWin': roundsPerWin,
  };
}

/// The starters' default line-up against [stage], [runs] times, with every
/// starter's gear and skills at [level] (default: the one the stage is tuned
/// for) and as many of them promoted as the stage expects.
/// [enemyPower] overrides the stage's own.
SimResult simulateStage(
  GameData data,
  StageDef stage, {
  int runs = 500,
  int? level,
  double? enemyPower,
}) {
  const ai = BattleAi();
  final at = level ?? stage.level;
  final gear = data.starterGear(at);
  final growth = {
    for (final (i, l) in data.lineup.indexed)
      l.def.id: HeroGrowth(
        stage: i < stage.promoted ? HeroStage.chienTuong : HeroStage.binhThuong,
        skillLevel: at,
      ),
  };
  var wins = 0, timeouts = 0, rounds = 0;
  for (var seed = 0; seed < runs; seed++) {
    final b = Battle(
      player: buildSide(
        data.starterLineup,
        Side.player,
        gear: gear,
        growth: growth,
      ),
      enemy: buildSide(
        stage.enemies,
        Side.enemy,
        power: enemyPower ?? stage.enemyPower,
      ),
      seed: seed,
      field: stage.field,
    );
    while (!b.isOver) {
      ai.play(b, ai.choose(b));
    }
    if (b.winner == Side.player) {
      wins++;
      rounds += b.round;
    }
    if (b.endReason == EndReason.outOfRounds) timeouts++;
  }
  return SimResult(
    runs: runs,
    wins: wins,
    outOfRounds: timeouts,
    winRounds: rounds,
  );
}
