/// Battlefields and their one special rule.
library;

import 'types.dart';

enum FieldKind {
  plain('Trên bộ'),

  /// Wooded hills: no special rule.
  forest('Rừng núi'),

  /// A shore among islets: no special rule.
  coast('Bờ biển'),

  /// Beside a river, out of the tide's reach: no special rule.
  bank('Bến sông'),

  /// The tide rule; see [Tide].
  river('Sông · thủy triều');

  const FieldKind(this.label);
  final String label;
}

/// Where the tide stands in one round of a river battle.
///
/// The tide rises for three rounds and falls for three, over and over. The
/// invaders come by ship, so the river works for them at high tide and
/// against them after it turns: hold on until the water drops.
///
/// | Round of the cycle | 1 | 2 | 3 | 4 | 5 | 6 |
/// | Level              | 1 | 2 | 3 | 2 | 1 | 0 |
class Tide {
  const Tide._(
    this.level, {
    required this.falling,
    required this.turning,
    required this.roundsToStakes,
  });

  factory Tide.at(int round) {
    final i = (round - 1) % cycle;
    return Tide._(
      _levels[i],
      falling: i >= 3,
      turning: i == 3,
      roundsToStakes: (3 - i) % cycle,
    );
  }

  static const cycle = 6;
  static const maxLevel = 3;
  static const _levels = [1, 2, 3, 2, 1, 0];

  /// The side that came by ship.
  static const fleet = Side.enemy;

  /// Fleet damage at high tide.
  static const highTideDamage = 1.15;

  /// Fleet speed at low tide.
  static const lowTideSpeed = 0.85;

  /// Share of max HP each fleet unit loses to the stakes as the tide turns.
  static const stakesShare = 0.18;

  /// 0 (low) to [maxLevel] (high).
  final int level;
  final bool falling;

  /// The round the tide starts to fall, when the stakes strike.
  final bool turning;

  /// Rounds until the stakes strike; 0 when they strike now.
  final int roundsToStakes;

  bool get high => level == maxLevel;
  bool get low => falling && level <= 1;
}
