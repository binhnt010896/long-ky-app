/// Boss gear drops, and the gear a player owns.
library;

import 'dart:math';

import 'gear.dart';
import 'stage.dart';

/// Stages in a chapter. Chapters and stages can be added later without
/// changing the rules: a stage only needs a number and, for a boss, drops.
const stagesPerChapter = 20;

/// A piece a boss can drop, and the chance per win.
class GearDrop {
  const GearDrop(this.gear, this.chance);
  final GearDef gear;
  final double chance;
}

/// What a won battle on [stage] drops: at most one piece, or null.
/// The chances of a stage add up to less than 1; the rest is nothing.
GearDef? rollDrop(StageDef stage, Random rng) {
  var r = rng.nextDouble();
  for (final d in stage.drops) {
    if (r < d.chance) return d.gear;
    r -= d.chance;
  }
  return null;
}

/// The gear a player owns. Starter gear is always owned; boss gear has to
/// drop first. Extra copies are counted: they are meant to pay for levels
/// once gear levelling is designed.
class Armory {
  Armory(this.catalog);

  /// Every piece of gear in the game.
  final List<GearDef> catalog;
  final Map<String, int> _copies = {};

  bool owns(GearDef g) => g.isStarter || (_copies[g.id] ?? 0) > 0;

  int copies(GearDef g) => _copies[g.id] ?? 0;

  /// Adds one copy. Returns true when it is the first.
  bool add(GearDef g) {
    final n = (_copies[g.id] ?? 0) + 1;
    _copies[g.id] = n;
    return n == 1;
  }

  /// The pieces of [slot] the player can wear.
  List<GearDef> usable(GearSlot slot) =>
      catalog.where((g) => g.slot == slot && owns(g)).toList();
}
