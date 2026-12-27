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

class StageDef {
  const StageDef({
    required this.id,
    required this.name,
    required this.intro,
    required this.enemies,
    required this.chapter,
    required this.number,
    this.enemyPower = 1.0,
    this.field = FieldKind.plain,
    this.drops = const [],
  });
  final String id;
  final int chapter;

  /// The stage's place in its chapter, from 1 to [stagesPerChapter].
  final int number;

  /// Stages 5, 10, 15 and 20 of every chapter end with a boss.
  bool get isBossStage => number % 5 == 0;

  /// What the boss can drop on each win; empty for ordinary stages.
  final List<GearDrop> drops;

  /// Multiplies every enemy's stats; the main difficulty dial per stage.
  final double enemyPower;

  /// Where the battle is fought; decides its special rule.
  final FieldKind field;
  final String name;
  final String intro;
  final List<StageSlot> enemies;
}

/// Builds a side's units. [gear] maps a hero id to what that hero wears.
List<Unit> buildSide(
  List<StageSlot> slots,
  Side side, {
  HeroStage stage = HeroStage.binhThuong,
  int skillLevel = 1,
  double power = 1.0,
  Map<String, Loadout> gear = const {},
}) => [
  for (final s in slots)
    Unit(
      s.def,
      side: side,
      slot: s.slot,
      stage: stage,
      skillLevel: skillLevel,
      binhChung: s.binhChung,
      power: power,
      gear: gear[s.def.id] ?? Loadout.none,
    ),
];
