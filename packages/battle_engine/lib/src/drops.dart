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
/// drop first. One copy is enough for every hero to wear it.
class Armory {
  Armory(this.catalog, [Iterable<String> owned = const []])
    : _owned = {
        for (final g in catalog)
          if (!g.isStarter && owned.contains(g.id)) g.id,
      };

  /// Every piece of gear in the game.
  final List<GearDef> catalog;
  final Set<String> _owned;

  bool owns(GearDef g) => g.isStarter || _owned.contains(g.id);

  /// Ids of the boss gear that has dropped.
  Iterable<String> get dropped => _owned;

  /// Takes in a dropped piece. Returns true when it is the first copy.
  bool add(GearDef g) => _owned.add(g.id);

  /// The pieces of [slot] the player can wear.
  List<GearDef> usable(GearSlot slot) =>
      catalog.where((g) => g.slot == slot && owns(g)).toList();
}
