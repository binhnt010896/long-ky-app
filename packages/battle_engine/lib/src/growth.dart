/// How the player's army grows between battles: what battles pay, and what
/// the citadel's buildings charge.
///
/// Everything here is earned by playing; none of it is ever sold.
library;

import 'dart:math';

import 'codec.dart';
import 'drops.dart';
import 'gear.dart';
import 'progress.dart';
import 'stage.dart';
import 'types.dart';
import 'unit.dart';

/// What upgrades cost. Each has one use only.
enum Resource {
  /// Levels gear at the smithy.
  iron('Sắt'),

  /// Levels skills at the martial hall.
  binhThu('Binh thư'),

  /// Raises a hero to the next [HeroStage], also at the martial hall.
  haoKhi('Hào khí');

  const Resource(this.label);
  final String label;
}

/// An amount of each [Resource].
class Purse {
  const Purse({this.iron = 0, this.binhThu = 0, this.haoKhi = 0});
  final int iron;
  final int binhThu;
  final int haoKhi;

  static const empty = Purse();

  int operator [](Resource r) => switch (r) {
    Resource.iron => iron,
    Resource.binhThu => binhThu,
    Resource.haoKhi => haoKhi,
  };

  Purse operator +(Purse o) => Purse(
    iron: iron + o.iron,
    binhThu: binhThu + o.binhThu,
    haoKhi: haoKhi + o.haoKhi,
  );

  Purse operator -(Purse o) => Purse(
    iron: iron - o.iron,
    binhThu: binhThu - o.binhThu,
    haoKhi: haoKhi - o.haoKhi,
  );

  bool covers(Purse cost) => Resource.values.every((r) => this[r] >= cost[r]);
}

// ------------------------------------------------------------------ rewards

/// Iron for a boss piece the player already has.
const spareGearIron = 200;

/// What every won battle on [stage] pays, first time or not: the higher the
/// level it is tuned for, the more.
Purse winReward(StageDef stage) {
  final boss = stage.isBossStage ? 1.5 : 1.0;
  return Purse(
    iron: ((100 + 10 * stage.level) * boss).round(),
    binhThu: ((20 + 2 * stage.level) * boss).round(),
  );
}

/// What each star pays, once.
const starReward = Purse(iron: 120, binhThu: 20, haoKhi: 1);

/// What winning a chapter's last stage pays, once, on top of its stars.
const chapterReward = Purse(haoKhi: 10);

// -------------------------------------------------------------------- costs

/// Iron to raise a piece from [level] to the next.
int gearCost(int level) => 5 + level;

/// Binh thư to raise a hero's skills from [level] to the next.
int skillCost(int level) => 5 + level;

/// Hào khí to raise a hero to [stage].
int stageCost(HeroStage stage) => switch (stage) {
  HeroStage.binhThuong => 0,
  HeroStage.chienTuong => 10,
  HeroStage.thanThoai => 40,
};

/// Everything the player has besides campaign progress: heroes' gear and
/// training, dropped gear, and what there is to spend.
class PlayerArmy {
  /// A new player's army.
  PlayerArmy(this.data)
    : armory = Armory(data.gear),
      _gear = data.starterGear();

  /// Reads [toJson]'s output. Anything missing, damaged or no longer in the
  /// game falls back to what a new player has.
  factory PlayerArmy.fromJson(GameData data, Object? json) {
    final army = PlayerArmy(data);
    if (json is! Map<Object?, Object?>) return army;
    int whole(Object? v, int fallback) => v is num ? v.toInt() : fallback;

    if (json['purse'] case final Map<Object?, Object?> m) {
      int amount(Resource r) => max(0, whole(m[r.name], 0));
      army._purse = Purse(
        iron: amount(Resource.iron),
        binhThu: amount(Resource.binhThu),
        haoKhi: amount(Resource.haoKhi),
      );
    }
    if (json['dropped'] case final List<Object?> l) {
      for (final id in l.whereType<String>()) {
        final g = data.gearById(id);
        if (g != null && !g.isStarter) army.armory.add(g);
      }
    }
    if (json['heroes'] case final Map<Object?, Object?> heroes) {
      final stages = HeroStage.values.asNameMap();
      for (final id in army._gear.keys.toList()) {
        final h = heroes[id];
        if (h is! Map<Object?, Object?>) continue;
        final stage = stages[h['stage']] ?? HeroStage.binhThuong;
        army._growth[id] = HeroGrowth(
          stage: stage,
          skillLevel: whole(h['skill'], 1).clamp(1, stage.skillCap),
        );
        if (h['gear'] case final Map<Object?, Object?> worn) {
          for (final slot in GearSlot.values) {
            final w = worn[slot.name];
            if (w is! Map<Object?, Object?>) continue;
            final now = army._gear[id]![slot];
            final saved = data.gearById('${w['id']}');
            final def =
                saved != null && saved.slot == slot && army.armory.owns(saved)
                ? saved
                : now?.def;
            if (def == null) continue;
            final level = whole(w['level'], 1).clamp(1, maxGearLevel);
            army._gear[id] = army._gear[id]!.put(slot, Gear(def, level: level));
          }
        }
      }
    }
    return army;
  }

  Map<String, Object?> toJson() => {
    'purse': {for (final r in Resource.values) r.name: _purse[r]},
    'dropped': [...armory.dropped],
    'heroes': {
      for (final e in _gear.entries)
        e.key: {
          'stage': growthOf(e.key).stage.name,
          'skill': growthOf(e.key).skillLevel,
          'gear': {
            for (final g in e.value.pieces)
              g.def.slot.name: {'id': g.def.id, 'level': g.level},
          },
        },
    },
  };

  final GameData data;
  final Armory armory;
  final Map<String, Loadout> _gear;
  final Map<String, HeroGrowth> _growth = {};
  Purse _purse = Purse.empty;

  Purse get purse => _purse;

  /// The player's heroes, in line-up order.
  List<UnitDef> get heroes => [for (final l in data.lineup) l.def];

  Loadout gearOf(String hero) => _gear[hero] ?? Loadout.none;
  HeroGrowth growthOf(String hero) => _growth[hero] ?? HeroGrowth.start;

  /// The team's usual gear level, rounded down.
  int get averageGearLevel {
    final pieces = [for (final l in _gear.values) ...l.pieces];
    return pieces.isEmpty
        ? 0
        : pieces.fold(0, (a, g) => a + g.level) ~/ pieces.length;
  }

  /// The team's usual skill level, rounded down.
  int get averageSkillLevel => _gear.isEmpty
      ? 0
      : _gear.keys.fold(0, (a, h) => a + growthOf(h).skillLevel) ~/
            _gear.length;

  /// The line-up as it goes into battle.
  List<Unit> muster() =>
      buildSide(data.starterLineup, Side.player, gear: _gear, growth: _growth);

  bool _pay(Purse cost) {
    if (!_purse.covers(cost)) return false;
    _purse = _purse - cost;
    return true;
  }

  // ----------------------------------------------------------------- rewards

  /// Takes in what a won battle on [stage] brought: [newStars] are the stars
  /// it earned for the first time, [drop] the boss gear it dropped. Returns
  /// the total paid, and whether [drop] is new.
  ({Purse paid, bool newGear}) collect(
    StageDef stage,
    Set<StarGoal> newStars, {
    GearDef? drop,
  }) {
    var paid = winReward(stage);
    for (var i = 0; i < newStars.length; i++) {
      paid += starReward;
    }
    if (stage.number == stagesPerChapter && newStars.contains(StarGoal.win)) {
      paid += chapterReward;
    }
    final newGear = drop != null && armory.add(drop);
    if (drop != null && !newGear) paid += const Purse(iron: spareGearIron);
    _purse += paid;
    return (paid: paid, newGear: newGear);
  }

  // ------------------------------------------------------------- the smithy

  /// What raising [hero]'s piece in [slot] costs; null when it can't go up.
  Purse? gearUpgrade(String hero, GearSlot slot) {
    final g = gearOf(hero)[slot];
    return g == null || g.level >= maxGearLevel
        ? null
        : Purse(iron: gearCost(g.level));
  }

  /// Raises one piece by a level. False when it is too dear or at the top.
  bool upgradeGear(String hero, GearSlot slot) {
    final cost = gearUpgrade(hero, slot);
    if (cost == null || !_pay(cost)) return false;
    final g = gearOf(hero)[slot]!;
    _gear[hero] = gearOf(hero).put(slot, g.withLevel(g.level + 1));
    return true;
  }

  /// Bringing every piece of the whole team up to one level above the lowest:
  /// that level and the cost, or null when all are at the top.
  ({int level, Purse cost})? get teamGearUpgrade {
    final pieces = [for (final l in _gear.values) ...l.pieces];
    if (pieces.isEmpty) return null;
    final lowest = pieces.map((g) => g.level).reduce(min);
    if (lowest >= maxGearLevel) return null;
    final behind = pieces.where((g) => g.level == lowest).length;
    return (level: lowest + 1, cost: Purse(iron: behind * gearCost(lowest)));
  }

  bool upgradeTeamGear() {
    final up = teamGearUpgrade;
    if (up == null || !_pay(up.cost)) return false;
    for (final hero in _gear.keys.toList()) {
      for (final g in gearOf(hero).pieces) {
        if (g.level < up.level) {
          _gear[hero] = gearOf(hero).put(g.def.slot, g.withLevel(up.level));
        }
      }
    }
    return true;
  }

  /// Puts [piece] on [hero]. The slot keeps its level, so trying another piece
  /// never wastes iron. False when the player doesn't own it.
  bool wear(String hero, GearDef piece) {
    if (!armory.owns(piece) || !_gear.containsKey(hero)) return false;
    final level = gearOf(hero)[piece.slot]?.level ?? 1;
    _gear[hero] = gearOf(hero).put(piece.slot, Gear(piece, level: level));
    return true;
  }

  // -------------------------------------------------------- the martial hall

  /// What the next skill level costs; null at the hero's stage's cap.
  Purse? skillUpgrade(String hero) {
    final g = growthOf(hero);
    return g.skillLevel >= g.stage.skillCap
        ? null
        : Purse(binhThu: skillCost(g.skillLevel));
  }

  bool upgradeSkills(String hero) {
    final cost = skillUpgrade(hero);
    if (cost == null || !_pay(cost)) return false;
    final g = growthOf(hero);
    _growth[hero] = HeroGrowth(stage: g.stage, skillLevel: g.skillLevel + 1);
    return true;
  }

  /// The stage [hero] can be raised to next and its cost; null at the top.
  ({HeroStage stage, Purse cost})? promotion(String hero) {
    final i = growthOf(hero).stage.index + 1;
    if (i >= HeroStage.values.length) return null;
    final next = HeroStage.values[i];
    return (stage: next, cost: Purse(haoKhi: stageCost(next)));
  }

  bool promote(String hero) {
    final next = promotion(hero);
    if (next == null || !_pay(next.cost)) return false;
    _growth[hero] = HeroGrowth(
      stage: next.stage,
      skillLevel: growthOf(hero).skillLevel,
    );
    return true;
  }

  // -------------------------------------------------------------- the badges

  /// Whether the smithy has something the player can pay for now.
  bool get canForge => _gear.keys.any(
    (h) => GearSlot.values.any((s) {
      final cost = gearUpgrade(h, s);
      return cost != null && _purse.covers(cost);
    }),
  );

  /// Whether the martial hall has something the player can pay for now.
  bool get canTrain => _gear.keys.any((h) {
    final skill = skillUpgrade(h), next = promotion(h);
    return skill != null && _purse.covers(skill) ||
        next != null && _purse.covers(next.cost);
  });
}
