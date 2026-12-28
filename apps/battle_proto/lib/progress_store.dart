import 'dart:async';
import 'dart:convert';

import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Campaign progress, kept on this device between sessions.
class ProgressStore extends ChangeNotifier {
  ProgressStore(this.progress);

  static const _key = 'campaign.stars';

  final CampaignProgress progress;

  static Future<ProgressStore> load() async {
    Object? saved;
    try {
      final p = await SharedPreferences.getInstance();
      final text = p.getString(_key);
      if (text != null) saved = jsonDecode(text);
    } catch (e) {
      debugPrint('Progress not read: $e');
    }
    return ProgressStore(CampaignProgress.fromJson(saved));
  }

  /// Adds a won battle's stars; returns the ones that are new.
  Set<StarGoal> record(StageDef stage, Set<StarGoal> earned) {
    final added = progress.record(stage, earned);
    if (added.isNotEmpty) {
      notifyListeners();
      unawaited(_save());
    }
    return added;
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode(progress.toJson()));
    } catch (e) {
      debugPrint('Progress not saved: $e');
    }
  }
}
