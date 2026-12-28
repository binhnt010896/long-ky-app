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
    return ProgressStore(
      CampaignProgress.fromJson(stars),
      PlayerArmy.fromJson(content, army),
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
    }),
    saves: false,
  );

  /// Takes in a won battle: its [stars] and what it [drop]ped. Returns the
  /// stars held for the first time, what was paid, and whether [drop] is new.
  ({Set<StarGoal> newStars, Purse paid, bool newGear}) recordWin(
    StageDef stage,
    Set<StarGoal> stars,
    GearDef? drop,
  ) {
    final newStars = progress.record(stage, stars);
    final r = army.collect(stage, newStars, drop: drop);
    _changed();
    return (newStars: newStars, paid: r.paid, newGear: r.newGear);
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
