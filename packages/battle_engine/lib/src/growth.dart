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

/// Shards that raise a hero to [stage] in place of hào khí: once as many as
/// recruit them, then twice as many. Starters have no shards.
int stageShards(Tier tier, HeroStage stage) =>
    shardsToRecruit(tier) * stage.index;

/// Everything the player has besides campaign progress: the heroes, their gear
/// and training, who fights, shards, dropped gear, and what there is to spend.
class PlayerArmy {
  /// A new player's army.
  PlayerArmy(this.data)
    : armory = Armory(data.gear),
      _gear = data.starterGear(),
      _lineup = [...data.starterLineup];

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
      for (final h in data.heroes) {
        if (!h.starter && heroes[h.id] is Map) army._outfit(h, 1);
      }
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
    if (json['shards'] case final Map<Object?, Object?> m) {
      for (final h in data.heroes.where((h) => !h.starter)) {
        final n = whole(m[h.id], 0);
        if (n > 0) army._shards[h.id] = n;
      }
    }
    army._emptyWins = max(0, whole(json['emptyWins'], 0));
    if (json['joined'] case final List<Object?> l) {
      army._joined.addAll(l.whereType<String>());
    }
    army._readLineup(json['lineup']);
    return army;
  }

  /// Takes a saved line-up only if it fills every place with a different hero
  /// the player has.
  void _readLineup(Object? json) {
    if (json is! List<Object?>) return;
    final read = <StageSlot>[];
    for (final place in _lineup) {
      for (final m in json.whereType<Map<Object?, Object?>>()) {
        if (m['slot'] != slotName(place.slot)) continue;
        final def = data.unit('${m['unit']}');
        if (def == null || !owns(def.id)) return;
        if (read.any((s) => s.def.id == def.id)) return;
        final binh = BinhChung.values.asNameMap()[m['binhChung']];
        read.add(
          StageSlot(
            def,
            place.slot,
            binhChung: def.binhChung.contains(binh) ? binh : null,
          ),
        );
        break;
      }
    }
    if (read.length == _lineup.length) _lineup = read;
  }

  Map<String, Object?> toJson() => {
    'shards': {..._shards},
    'emptyWins': _emptyWins,
    'joined': [..._joined],
    'lineup': [
      for (final s in _lineup)
        {
          'unit': s.def.id,
          'slot': slotName(s.slot),
          'binhChung': ?s.binhChung?.name,
        },
    ],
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
  final Map<String, int> _shards = {};

  /// Heroes whose [UnitDef.joins] has been met and paid out.
  final Set<String> _joined = {};
  List<StageSlot> _lineup;
  int _emptyWins = 0;
  Purse _purse = Purse.empty;

  Purse get purse => _purse;

  bool owns(String hero) => _gear.containsKey(hero);

  /// Who fights, and where.
  List<StageSlot> get lineup => List.unmodifiable(_lineup);
  bool fights(String hero) => _lineup.any((s) => s.def.id == hero);

  /// The player's heroes: those who fight first, then the rest.
  List<UnitDef> get heroes => [
    for (final s in _lineup) s.def,
    for (final h in data.heroes)
      if (owns(h.id) && !fights(h.id)) h,
  ];

  Iterable<Loadout> get _teamGear => _lineup.map((s) => gearOf(s.def.id));

  Loadout gearOf(String hero) => _gear[hero] ?? Loadout.none;
  HeroGrowth growthOf(String hero) => _growth[hero] ?? HeroGrowth.start;

  /// The team's usual gear level, rounded down.
  int get averageGearLevel {
    final pieces = [for (final l in _teamGear) ...l.pieces];
    return pieces.isEmpty
        ? 0
        : pieces.fold(0, (a, g) => a + g.level) ~/ pieces.length;
  }

  /// The team's usual skill level, rounded down.
  int get averageSkillLevel =>
      _lineup.fold(0, (a, s) => a + growthOf(s.def.id).skillLevel) ~/
      _lineup.length;

  /// How many of the team are at Chiến Tướng or above.
  int get promotedCount => _lineup
      .where((s) => growthOf(s.def.id).stage != HeroStage.binhThuong)
      .length;

  /// The line-up as it goes into battle.
  List<Unit> muster() =>
      buildSide(_lineup, Side.player, gear: _gear, growth: _growth);

  /// [hero] with their gear and training, whether or not they fight. A hero
  /// the player doesn't have comes as they are.
  Unit unitOf(UnitDef hero) {
    final at = _lineup.where((s) => s.def.id == hero.id).firstOrNull;
    return buildSide(
      [at ?? StageSlot(hero, _lineup.first.slot)],
      Side.player,
      gear: _gear,
      growth: _growth,
    ).single;
  }

  bool _pay(Purse cost) {
    if (!_purse.covers(cost)) return false;
    _purse = _purse - cost;
    return true;
  }

  // ----------------------------------------------------------------- the team

  /// Puts [hero] in [slot]. Whoever stood there takes the hero's old place, or
  /// sits out if the hero wasn't fighting. False when the player doesn't have
  /// the hero or there is no such place.
  bool place(String hero, Slot slot) {
    final to = _lineup.indexWhere((s) => s.slot == slot);
    final def = data.unit(hero);
    if (to < 0 || def == null || !owns(hero)) return false;
    final from = _lineup.indexWhere((s) => s.def.id == hero);
    final other = _lineup[to];
    _lineup[to] = StageSlot(
      def,
      slot,
      binhChung: from < 0 ? null : _lineup[from].binhChung,
    );
    if (from >= 0 && from != to) {
      _lineup[from] = StageSlot(
        other.def,
        _lineup[from].slot,
        binhChung: other.binhChung,
      );
    }
    return true;
  }

  /// The binh chủng a fighting hero starts battles as.
  BinhChung binhChungOf(String hero) {
    final s = _lineup.firstWhere((s) => s.def.id == hero);
    return s.binhChung ?? s.def.binhChung.first;
  }

  bool startAs(String hero, BinhChung binh) {
    final i = _lineup.indexWhere((s) => s.def.id == hero);
    if (i < 0 || !_lineup[i].def.binhChung.contains(binh)) return false;
    _lineup[i] = StageSlot(_lineup[i].def, _lineup[i].slot, binhChung: binh);
    return true;
  }

  // -------------------------------------------------------------- recruiting

  int shardsOf(String hero) => _shards[hero] ?? 0;

  /// Wins in a row without shards, on stages that drop them.
  int get emptyWins => _emptyWins;

  /// Heroes the player doesn't have yet.
  List<UnitDef> get missing => [
    for (final h in data.heroes)
      if (!owns(h.id)) h,
  ];

  /// Whether [hero]'s [UnitDef.joins] has already paid its shards.
  bool gotMilestone(UnitDef hero) => _joined.contains(hero.id);

  bool canRecruit(UnitDef hero) =>
      !hero.starter &&
      !owns(hero.id) &&
      shardsOf(hero.id) >= shardsToRecruit(hero.tier);

  /// Whether a hero is waiting to be recruited.
  bool get canRecruitAny => missing.any(canRecruit);

  /// Trades shards for [hero]; spare shards are kept.
  bool recruit(UnitDef hero) {
    if (!canRecruit(hero)) return false;
    _addShards(hero.id, -shardsToRecruit(hero.tier));
    _welcome(hero);
    return true;
  }

  /// Pays the full shard cost of every hero whose [UnitDef.joins] [progress]
  /// now meets, once each, and returns those heroes. They are still recruited
  /// with the shards.
  List<UnitDef> collectMilestones(CampaignProgress progress) {
    final out = <UnitDef>[];
    for (final h in data.heroes) {
      final how = h.joins;
      if (how == null || _joined.contains(h.id) || !progress.meets(data, how)) {
        continue;
      }
      _joined.add(h.id);
      _addShards(h.id, shardsToRecruit(h.tier));
      out.add(h);
    }
    return out;
  }

  /// A recruit arrives as well trained as the team, so nobody has to start
  /// over to use one.
  void _welcome(UnitDef hero) {
    final skill = averageSkillLevel;
    _outfit(hero, averageGearLevel);
    _growth[hero.id] = HeroGrowth(
      skillLevel: skill.clamp(1, HeroStage.binhThuong.skillCap),
    );
  }

  void _outfit(UnitDef hero, int level) {
    final mount = hero.mount;
    _gear[hero.id] = data.starterLoadout(
      max(level, 1),
      mount: mount == null ? null : data.gearById(mount),
    );
  }

  void _addShards(String hero, int n) {
    final left = shardsOf(hero) + n;
    left > 0 ? _shards[hero] = left : _shards.remove(hero);
  }

  // ----------------------------------------------------------------- rewards

  /// Takes in what a won battle on [stage] brought: [newStars] are the stars
  /// it earned for the first time, [drop] and [shards] what the boss dropped.
  /// Returns the total paid, and whether [drop] is new.
  ({Purse paid, bool newGear}) collect(
    StageDef stage,
    Set<StarGoal> newStars, {
    GearDef? drop,
    ShardDrop? shards,
  }) {
    if (stage.shards.isNotEmpty) {
      _emptyWins = shards == null ? _emptyWins + 1 : 0;
    }
    if (shards != null) _addShards(shards.hero.id, shards.count);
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
    final pieces = [for (final l in _teamGear) ...l.pieces];
    if (pieces.isEmpty) return null;
    final lowest = pieces.map((g) => g.level).reduce(min);
    if (lowest >= maxGearLevel) return null;
    final behind = pieces.where((g) => g.level == lowest).length;
    return (level: lowest + 1, cost: Purse(iron: behind * gearCost(lowest)));
  }

  bool upgradeTeamGear() {
    final up = teamGearUpgrade;
    if (up == null || !_pay(up.cost)) return false;
    for (final hero in _lineup.map((s) => s.def.id)) {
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
    _raise(hero, next.stage);
    return true;
  }

  /// The shards that raise [hero] a stage in place of hào khí; null at the top
  /// and for starters, who have none.
  int? promotionShards(String hero) {
    final next = promotion(hero), def = data.unit(hero);
    return next == null || def == null || def.starter
        ? null
        : stageShards(def.tier, next.stage);
  }

  bool promoteWithShards(String hero) {
    final cost = promotionShards(hero);
    if (cost == null || shardsOf(hero) < cost) return false;
    _addShards(hero, -cost);
    _raise(hero, promotion(hero)!.stage);
    return true;
  }

  void _raise(String hero, HeroStage stage) {
    _growth[hero] = HeroGrowth(
      stage: stage,
      skillLevel: growthOf(hero).skillLevel,
    );
  }

  // -------------------------------------------------------------- the badges

  // Only for heroes who fight, or the badges would never go away.

  /// Whether the smithy has something the player can pay for now.
  bool get canForge => _lineup.any(
    (l) => GearSlot.values.any((s) {
      final cost = gearUpgrade(l.def.id, s);
      return cost != null && _purse.covers(cost);
    }),
  );

  /// Whether the martial hall has something the player can pay for now.
  bool get canTrain => _lineup.any((l) {
    final h = l.def.id;
    final skill = skillUpgrade(h), next = promotion(h);
    final shards = promotionShards(h);
    return shards != null && shardsOf(h) >= shards ||
        skill != null && _purse.covers(skill) ||
        next != null && _purse.covers(next.cost);
  });
}
