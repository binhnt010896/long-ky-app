import 'dart:convert';

import 'package:battle_engine/battle_engine.dart';
import 'package:flutter/services.dart';

/// The game content from content/long_chien (edited in the Long Chiến
/// admin), loaded once at start-up.
late final GameData content;

/// The chapter being played: the first one with stages, for now.
int get currentChapter => content.stagesInOrder.first.chapter;

/// A chapter's map: its picture, and where its stages stand on it. Each chapter
/// is a landscape of its own, with its own road through it, drawn by
/// docs/battle/sprite-test/build_map.py from the same file.
class ChapterMap {
  ChapterMap.fromJson(this.number, Map<String, dynamic> json)
    : name = json['name'] as String,
      size = _size(json['size']),
      stages = [for (final p in json['stages'] as List) _pair(p)] {
    if (stages.length != stagesPerChapter) {
      throw FormatException('chapter $number places ${stages.length} stages');
    }
  }

  static Offset _pair(Object? p) {
    final [x as num, y as num] = p! as List;
    return Offset(x.toDouble(), y.toDouble());
  }

  static Size _size(Object? p) => Size(_pair(p).dx, _pair(p).dy);

  final int number;
  final String name;
  final Size size;

  /// The feet of each stage's troops, in order.
  final List<Offset> stages;

  /// Its picture, among the game's images.
  String get image => 'maps/chapter-$number.png';
}

late final ChapterMap chapterMap;

Future<void> loadContent() async {
  content = GameData.fromJson({
    for (final name in contentFiles)
      name: jsonDecode(
        await rootBundle.loadString('assets/long_chien/$name.json'),
      ),
  });
  chapterMap = ChapterMap.fromJson(
    currentChapter,
    jsonDecode(
      await rootBundle.loadString('assets/maps/chapter-$currentChapter.json'),
    ) as Map<String, dynamic>,
  );
}
