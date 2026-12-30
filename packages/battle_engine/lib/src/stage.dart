/// Stages and line-ups: who stands where, and how strong a stage's enemies are.
library;

import 'drops.dart';
import 'field.dart';
import 'gear.dart';
import 'types.dart';
import 'unit.dart';

class StageSlot {
  const StageSlot(this.def, this.slot, {this.binhChung});
  final UnitDef def;
  final Slot slot;
  final BinhChung? binhChung;
}

/// The card shown after a won battle: what really happened there. The campaign
/// is its own branch of history, so this is where players learn the real one.
class HistoryCard {
  const HistoryCard({
    required this.title,
    required this.result,
    required this.text,
    required this.source,
  });

  /// Where and when.
  final String title;

  /// Who really won.
  final String result;

  /// How it went, short enough to read in about 20 seconds.
  final String text;

  /// The work the facts were read in. Every card must name one.
  final String source;
}

class StageDef {
  const StageDef({
    required this.id,
    required this.name,
    required this.intro,
    required this.enemies,
    required this.chapter,
    required this.number,
    this.enemyPower = 1.0,
    this.level = defaultLevel,
    this.promoted = 0,
    this.field = FieldKind.plain,
    this.drops = const [],
    this.shards = const [],
    this.history,
  });
  final String id;
  final int chapter;

  /// The stage's place in its chapter, from 1 to [stagesPerChapter].
  final int number;

  /// Stages 5, 10, 15 and 20 of every chapter end with a boss.
  bool get isBossStage => number % 5 == 0;

  /// What the boss can drop on each win; empty for ordinary stages.
  final List<GearDrop> drops;

  /// Hero shards the boss can drop on each win, apart from [drops].
  final List<ShardDrop> shards;

  /// Multiplies every enemy's stats; the main difficulty dial per stage.
  final double enemyPower;

  /// The gear and skill level [enemyPower] is tuned for, shown to players as
  /// advice.
  final int level;
  static const defaultLevel = 10;

  /// How many of the team [enemyPower] expects at Chiến Tướng; also advice.
  final int promoted;

  /// Where the battle is fought; decides its special rule.
  final FieldKind field;
  final String name;
  final String intro;

  /// What really happened, or null while nobody has written it.
  final HistoryCard? history;
  final List<StageSlot> enemies;
}

/// How far a hero has been trained.
class HeroGrowth {
  const HeroGrowth({this.stage = HeroStage.binhThuong, this.skillLevel = 1});
  final HeroStage stage;
  final int skillLevel;

  static const start = HeroGrowth();
}

/// Builds a side's units. [gear] maps a hero id to what that hero wears, and
/// [growth] to how far that hero is trained.
List<Unit> buildSide(
  List<StageSlot> slots,
  Side side, {
  double power = 1.0,
  Map<String, Loadout> gear = const {},
  Map<String, HeroGrowth> growth = const {},
}) => [
  for (final s in slots)
    Unit(
      s.def,
      side: side,
      slot: s.slot,
      stage: (growth[s.def.id] ?? HeroGrowth.start).stage,
      skillLevel: (growth[s.def.id] ?? HeroGrowth.start).skillLevel,
      binhChung: s.binhChung,
      power: power,
      gear: gear[s.def.id] ?? Loadout.none,
    ),
];
