/// Hero gear: five slots, each piece levelled from 1 to [maxGearLevel].
library;

import 'types.dart';

const maxGearLevel = 100;

enum GearSlot {
  helm('Mũ'),
  armour('Giáp'),
  weapon('Vũ khí'),
  mount('Thú cưỡi'),
  book('Sách lược');

  const GearSlot(this.label);
  final String label;
}

/// Flat stat changes. Gear adds these on top of a hero's scaled stats.
class GearStats {
  const GearStats({
    this.hp = 0,
    this.attack = 0,
    this.spirit = 0,
    this.armour = 0,
    this.resist = 0,
    this.speed = 0,
    this.crit = 0,
    this.energyGain = 0,
  });

  final double hp;
  final double attack;
  final double spirit;
  final double armour;
  final double resist;
  final double speed;

  /// Added to the crit chance (0–1).
  final double crit;

  /// Extra share of energy gained, e.g. 0.1 for +10%.
  final double energyGain;

  static const zero = GearStats();

  GearStats operator +(GearStats o) => GearStats(
    hp: hp + o.hp,
    attack: attack + o.attack,
    spirit: spirit + o.spirit,
    armour: armour + o.armour,
    resist: resist + o.resist,
    speed: speed + o.speed,
    crit: crit + o.crit,
    energyGain: energyGain + o.energyGain,
  );

  GearStats operator *(double f) => GearStats(
    hp: hp * f,
    attack: attack * f,
    spirit: spirit * f,
    armour: armour * f,
    resist: resist * f,
    speed: speed * f,
    crit: crit * f,
    energyGain: energyGain * f,
  );
}

/// A kind of gear. Its effect at level L is `base + perLevel × (L − 1)`.
class GearDef {
  const GearDef({
    required this.id,
    required this.name,
    required this.slot,
    required this.base,
    this.perLevel = GearStats.zero,
    this.note = '',
    this.droppedBy,
  });

  final String id;
  final String name;
  final GearSlot slot;
  final GearStats base;
  final GearStats perLevel;
  final String note;

  /// The boss that drops this piece. Null for starter gear, which every
  /// player has from the start.
  final String? droppedBy;

  bool get isStarter => droppedBy == null;

  GearStats at(int level) =>
      base + perLevel * (level.clamp(1, maxGearLevel) - 1).toDouble();
}

/// One piece a hero wears, at a level.
class Gear {
  const Gear(this.def, {this.level = 1});
  final GearDef def;
  final int level;

  GearStats get stats => def.at(level);
  Gear withLevel(int level) => Gear(def, level: level.clamp(1, maxGearLevel));
}

/// What a hero wears: at most one piece per slot.
class Loadout {
  const Loadout({this.helm, this.armour, this.weapon, this.mount, this.book});

  final Gear? helm;
  final Gear? armour;
  final Gear? weapon;
  final Gear? mount;
  final Gear? book;

  static const none = Loadout();

  Gear? operator [](GearSlot s) => switch (s) {
    GearSlot.helm => helm,
    GearSlot.armour => armour,
    GearSlot.weapon => weapon,
    GearSlot.mount => mount,
    GearSlot.book => book,
  };

  Iterable<Gear> get pieces =>
      [helm, armour, weapon, mount, book].whereType<Gear>();

  GearStats get total => pieces.fold(GearStats.zero, (sum, g) => sum + g.stats);

  /// A copy with [slot] holding [gear] (or emptied when null).
  Loadout put(GearSlot slot, Gear? gear) => Loadout(
    helm: slot == GearSlot.helm ? gear : helm,
    armour: slot == GearSlot.armour ? gear : armour,
    weapon: slot == GearSlot.weapon ? gear : weapon,
    mount: slot == GearSlot.mount ? gear : mount,
    book: slot == GearSlot.book ? gear : book,
  );

  /// Every piece set to [level].
  Loadout atLevel(int level) => Loadout(
    helm: helm?.withLevel(level),
    armour: armour?.withLevel(level),
    weapon: weapon?.withLevel(level),
    mount: mount?.withLevel(level),
    book: book?.withLevel(level),
  );

  /// [stats] with this gear on.
  Stats apply(Stats stats) {
    final g = total;
    return Stats(
      hp: stats.hp + g.hp.round(),
      attack: stats.attack + g.attack.round(),
      spirit: stats.spirit + g.spirit.round(),
      armour: stats.armour + g.armour.round(),
      resist: stats.resist + g.resist.round(),
      speed: stats.speed + g.speed.round(),
      crit: stats.crit + g.crit,
    );
  }
}
