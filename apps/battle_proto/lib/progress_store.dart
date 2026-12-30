import 'dart:async';
import 'dart:convert';

import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content.dart';

/// Campaign progress and the player's army, kept on this device between
/// sessions.
class ProgressStore extends ChangeNotifier {
  ProgressStore(this.progress, this.army, {this.saves = true});

  static const _starsKey = 'campaign.stars', _armyKey = 'campaign.army';

  final CampaignProgress progress;
  final PlayerArmy army;

  /// False while trying things out: nothing is written to the device.
  final bool saves;

  static Future<ProgressStore> load() async {
    Object? stars, army;
    try {
      final p = await SharedPreferences.getInstance();
      stars = _decode(p.getString(_starsKey));
      army = _decode(p.getString(_armyKey));
    } catch (e) {
      debugPrint('Progress not read: $e');
    }
    final progress = CampaignProgress.fromJson(stars);
    return ProgressStore(
      progress,
      // Content may have changed since the last battle.
      PlayerArmy.fromJson(content, army)..collectMilestones(progress),
    );
  }

  static Object? _decode(String? text) {
    if (text == null) return null;
    try {
      return jsonDecode(text);
    } on FormatException catch (e) {
      debugPrint('Damaged save: $e');
      return null;
    }
  }

  /// A new player with plenty to spend, for trying the buildings out. Leaves
  /// the real save alone.
  factory ProgressStore.rich() => ProgressStore(
    CampaignProgress(),
    PlayerArmy.fromJson(content, {
      'purse': {
        Resource.iron.name: 200000,
        Resource.binhThu.name: 50000,
        Resource.haoKhi.name: 300,
      },
      'shards': {
        for (final h in content.heroes)
          if (!h.starter && h.joins?.trial == null)
            h.id: shardsToRecruit(h.tier) * 2 - 6,
      },
    }),
    saves: false,
  );

  /// A player who has just reached [stage], with the team it is tuned for, for
  /// trying a later stage out. Leaves the real save alone.
  factory ProgressStore.at(StageDef stage) {
    final progress = CampaignProgress();
    for (final s in content.stagesInOrder.takeWhile((s) => s != stage)) {
      progress.record(s, {StarGoal.win, StarGoal.fast});
    }
    return ProgressStore(
      progress,
      PlayerArmy.fromJson(content, {
        'heroes': {
          for (final (i, l) in content.lineup.indexed)
            l.def.id: {
              'stage':
                  (i < stage.promoted
                          ? HeroStage.chienTuong
                          : HeroStage.binhThuong)
                      .name,
              'skill': stage.level,
              'gear': {
                for (final g
                    in content.starterGear(stage.level)[l.def.id]!.pieces)
                  g.def.slot.name: {'id': g.def.id, 'level': g.level},
              },
            },
        },
      })..collectMilestones(progress),
      saves: false,
    );
  }

  /// Takes in a won battle: its [stars] and what it [drop]ped, with any
  /// [shards]. Returns the stars held for the first time, what was paid,
  /// whether [drop] is new, and the heroes whose full shards it paid.
  ({Set<StarGoal> newStars, Purse paid, bool newGear, List<UnitDef> milestones})
  recordWin(
    StageDef stage,
    Set<StarGoal> stars,
    GearDef? drop,
    ShardDrop? shards,
  ) {
    final newStars = progress.record(stage, stars);
    final r = army.collect(stage, newStars, drop: drop, shards: shards);
    final milestones = army.collectMilestones(progress);
    _changed();
    return (
      newStars: newStars,
      paid: r.paid,
      newGear: r.newGear,
      milestones: milestones,
    );
  }

  /// Runs an [upgrade] on the army and keeps the result. False when the army
  /// turned it down.
  bool change(bool Function(PlayerArmy army) upgrade) {
    final done = upgrade(army);
    if (done) _changed();
    return done;
  }

  void _changed() {
    notifyListeners();
    if (saves) unawaited(_save());
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_starsKey, jsonEncode(progress.toJson()));
      await p.setString(_armyKey, jsonEncode(army.toJson()));
    } catch (e) {
      debugPrint('Progress not saved: $e');
    }
  }
}
