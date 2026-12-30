/// How far the player has come in the campaign: stars per stage, and which
/// stages are open.
library;

import 'battle.dart';
import 'codec.dart';
import 'drops.dart';
import 'stage.dart';
import 'types.dart';
import 'unit.dart';

/// The three stars of a stage. Each is earned on its own and kept for good,
/// but only a won battle earns any.
///
/// Tuned on Bạch Đằng (chapter 7, stage 5). Of 400 battles there with gear and
/// skills at level 8 / 12 / 16, 87% / 99% / 100% are won, 53% / 98% / 100% are
/// [fast] and 4% / 48% / 83% are [fewLosses]. Losing nobody is too rare at
/// those levels to be a goal.
enum StarGoal {
  win,
  fast,
  fewLosses;

  static const maxRounds = 7;
  static const maxFallen = 1;

  String get label => switch (this) {
    win => 'Thắng trận',
    fast => 'Thắng trong $maxRounds lượt',
    fewLosses => 'Mất không quá $maxFallen tướng',
  };
}

/// The stars [battle] earned; empty unless the player has won it.
Set<StarGoal> starsFor(Battle battle) {
  if (battle.winner != Side.player) return const {};
  final fallen = battle.units.where((u) => u.side == Side.player && !u.alive);
  return {
    StarGoal.win,
    if (battle.round <= StarGoal.maxRounds) StarGoal.fast,
    if (fallen.length <= StarGoal.maxFallen) StarGoal.fewLosses,
  };
}

class CampaignProgress {
  CampaignProgress([Map<String, Set<StarGoal>> stars = const {}])
    : _stars = {
        for (final e in stars.entries) e.key: {...e.value},
      };

  /// Reads [toJson]'s output. Skips anything it doesn't know, so an old or
  /// damaged save costs at most those entries.
  factory CampaignProgress.fromJson(Object? json) {
    final goals = StarGoal.values.asNameMap();
    return CampaignProgress({
      if (json is Map)
        for (final e in json.entries)
          if (e.key is String && e.value is List)
            e.key as String: {for (final name in e.value as List) ?goals[name]},
    });
  }

  final Map<String, Set<StarGoal>> _stars;

  Map<String, Object?> toJson() => {
    for (final e in _stars.entries)
      e.key: [
        for (final g in StarGoal.values)
          if (e.value.contains(g)) g.name,
      ],
  };

  Set<StarGoal> stars(StageDef stage) => _stars[stage.id] ?? const {};

  bool won(StageDef stage) => stars(stage).contains(StarGoal.win);

  /// Adds the stars of one battle; returns those not held before.
  Set<StarGoal> record(StageDef stage, Set<StarGoal> earned) {
    final added = earned.difference(stars(stage));
    if (added.isNotEmpty) (_stars[stage.id] ??= {}).addAll(added);
    return added;
  }

  /// Whether [stage] can be fought: it is won already, or every earlier stage
  /// is. Stages nobody has made yet don't stand in the way.
  bool isOpen(GameData data, StageDef stage) =>
      won(stage) ||
      data.stagesInOrder.takeWhile((s) => s.id != stage.id).every(won);

  /// The stage to fight next, or null once every stage is won.
  StageDef? next(GameData data) {
    for (final s in data.stagesInOrder) {
      if (!won(s)) return s;
    }
    return null;
  }

  int stagesWon(GameData data, int chapter) =>
      data.stages.where((s) => s.chapter == chapter && won(s)).length;

  /// Stars over every chapter.
  int totalStars(GameData data) =>
      data.stages.fold(0, (sum, s) => sum + stars(s).length);

  /// Whether the player has done what [how] asks.
  bool meets(GameData data, Joining how) {
    if (how.stars case final n?) return totalStars(data) >= n;
    return data.stages.any(
      (s) => s.chapter == how.chapter && s.number == how.stage && won(s),
    );
  }

  int starsIn(GameData data, int chapter) => data.stages
      .where((s) => s.chapter == chapter)
      .fold(0, (sum, s) => sum + stars(s).length);
}

/// The stars a whole chapter holds.
final int starsPerChapter = stagesPerChapter * StarGoal.values.length;
