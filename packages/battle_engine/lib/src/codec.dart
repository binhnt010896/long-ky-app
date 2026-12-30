/// Game content as JSON: heroes, enemies, gear, stages and starter settings.
///
/// The files live in `content/long_chien/` and are edited in the Long Chiến
/// admin. Each collection is its own file so changes diff cleanly:
/// `heroes.json`, `enemies.json`, `gear.json`, `stages.json` and `game.json`.
library;

import 'dart:convert';

import 'drops.dart';
import 'field.dart';
import 'gear.dart';
import 'skill.dart';
import 'stage.dart';
import 'status.dart';
import 'types.dart';
import 'unit.dart';

/// The content files, in the order the admin shows them.
const contentFiles = ['heroes', 'enemies', 'gear', 'stages', 'game'];

/// How the content files are written: two-space indent, trailing newline.
String encodeContent(Object? json) =>
    '${const JsonEncoder.withIndent('  ').convert(normalizeJson(json))}\n';

/// [json] with every whole-number double written as an int (`1.0` → `1`).
///
/// Compiled to JavaScript, Dart cannot tell `1.0` from `1`, so the canonical
/// layout never depends on it: the command-line tool and the browser build
/// write byte-identical files. Readers accept either.
Object? normalizeJson(Object? json) => switch (json) {
  final double d when d.isFinite && d == d.truncateToDouble() => d.toInt(),
  final Map<String, Object?> m => {
    for (final e in m.entries) e.key: normalizeJson(e.value),
  },
  final List<Object?> l => [for (final x in l) normalizeJson(x)],
  _ => json,
};

/// A problem found in the content. Errors stop the content from loading;
/// warnings do not.
class ContentIssue {
  const ContentIssue(this.where, this.message, {this.error = true});

  /// The collection and item, e.g. `stages/tran-nguyen-05`.
  final String where;
  final String message;
  final bool error;

  Map<String, Object?> toJson() => {
    'where': where,
    'message': message,
    'error': error,
  };

  @override
  String toString() => '${error ? 'error' : 'warning'} $where: $message';
}

class ContentException implements Exception {
  ContentException(this.issues);
  final List<ContentIssue> issues;

  @override
  String toString() =>
      'Content has errors:\n${issues.where((i) => i.error).join('\n')}';
}

/// One starter in the default line-up, with the mount they ride.
class LineupSlot {
  const LineupSlot(this.def, this.slot, {this.mount});
  final UnitDef def;
  final Slot slot;
  final GearDef? mount;
}

class GameData {
  GameData({
    required this.heroes,
    required this.enemies,
    required this.gear,
    required this.stages,
    required this.lineup,
    required this.starterSet,
    this.starterGearLevel = 1,
  });

  /// Playable heroes.
  final List<UnitDef> heroes;

  /// Enemy-only units: nameless NPC units and named generals.
  final List<UnitDef> enemies;
  final List<GearDef> gear;
  final List<StageDef> stages;

  /// Where the starters stand by default.
  final List<LineupSlot> lineup;

  /// The piece of each slot a new player has.
  final Map<GearSlot, GearDef> starterSet;

  /// The gear level a new player starts with.
  final int starterGearLevel;

  Iterable<UnitDef> get units => [...heroes, ...enemies];
  List<UnitDef> get starters => heroes.where((h) => h.starter).toList();

  UnitDef? unit(String id) => _find(units, (u) => u.id == id);
  GearDef? gearById(String id) => _find(gear, (g) => g.id == id);
  StageDef? stage(String id) => _find(stages, (s) => s.id == id);

  List<GearDef> gearFor(GearSlot slot) =>
      gear.where((g) => g.slot == slot).toList();

  /// Stages in play order: by chapter, then number.
  List<StageDef> get stagesInOrder => [...stages]
    ..sort(
      (a, b) => a.chapter != b.chapter
          ? a.chapter.compareTo(b.chapter)
          : a.number.compareTo(b.number),
    );

  /// Where [g] drops: the stage and the chance per win, or null.
  ({StageDef stage, double chance})? dropSource(GearDef g) {
    for (final s in stagesInOrder) {
      for (final d in s.drops) {
        if (d.gear.id == g.id) return (stage: s, chance: d.chance);
      }
    }
    return null;
  }

  /// The stages that drop [hero]'s shards, in play order.
  List<({StageDef stage, ShardDrop drop})> shardSources(UnitDef hero) => [
    for (final s in stagesInOrder)
      for (final d in s.shards)
        if (d.hero.id == hero.id) (stage: s, drop: d),
  ];

  List<StageSlot> get starterLineup => [
    for (final l in lineup) StageSlot(l.def, l.slot),
  ];

  /// The starter set at [level], riding [mount] when given.
  Loadout starterLoadout(int level, {GearDef? mount}) => Loadout(
    helm: _piece(GearSlot.helm, level),
    armour: _piece(GearSlot.armour, level),
    weapon: _piece(GearSlot.weapon, level),
    mount: mount != null
        ? Gear(mount, level: level)
        : _piece(GearSlot.mount, level),
    book: _piece(GearSlot.book, level),
  );

  /// What each starter in the line-up wears at [level] (default: what a new
  /// player has).
  Map<String, Loadout> starterGear([int? level]) => {
    for (final l in lineup)
      l.def.id: starterLoadout(level ?? starterGearLevel, mount: l.mount),
  };

  Gear? _piece(GearSlot s, int level) {
    final def = starterSet[s];
    return def == null ? null : Gear(def, level: level);
  }

  // ---------------------------------------------------------------- JSON

  /// Reads the content files. [files] maps a name in [contentFiles] to its
  /// decoded JSON. Throws [ContentException] if anything is an error.
  factory GameData.fromJson(Map<String, Object?> files) {
    final r = readContent(files);
    if (r.data == null) throw ContentException(r.issues);
    return r.data!;
  }

  /// Reads and checks the content files, collecting every problem rather
  /// than stopping at the first. [data] is null when there are errors.
  static ({GameData? data, List<ContentIssue> issues}) readContent(
    Map<String, Object?> files,
  ) => _Reader(files).read();

  Map<String, Object?> toJson() => {
    'heroes': [for (final h in heroes) unitToJson(h, hero: true)],
    'enemies': [for (final e in enemies) unitToJson(e, hero: false)],
    'gear': [for (final g in gear) gearToJson(g)],
    'stages': [for (final s in stages) stageToJson(s)],
    'game': {
      'starterGearLevel': starterGearLevel,
      'starterSet': {
        for (final e in starterSet.entries) e.key.name: e.value.id,
      },
      'lineup': [
        for (final l in lineup)
          {
            'unit': l.def.id,
            'slot': slotName(l.slot),
            if (l.mount != null) 'mount': l.mount!.id,
          },
      ],
    },
  };
}

T? _find<T>(Iterable<T> xs, bool Function(T) test) {
  for (final x in xs) {
    if (test(x)) return x;
  }
  return null;
}

// ------------------------------------------------------------------ writers

String slotName(Slot s) => '${s.row.name}${s.index}';

Slot parseSlot(String s) {
  final m = RegExp(r'^(front|back)([0-2])$').firstMatch(s);
  if (m == null) {
    throw FormatException('"$s" is not a slot (front0–1, back0–2)');
  }
  final slot = Slot(FormationRow.values.byName(m[1]!), int.parse(m[2]!));
  if (slot.row == FormationRow.front && slot.index >= Slot.frontCount) {
    throw FormatException('the front row has only 2 slots: "$s"');
  }
  return slot;
}

Map<String, Object?> statsToJson(Stats s) => {
  'hp': s.hp,
  'attack': s.attack,
  'spirit': s.spirit,
  'armour': s.armour,
  'resist': s.resist,
  'speed': s.speed,
  'crit': s.crit,
};

Map<String, Object?> gearStatsToJson(GearStats s) => {
  if (s.hp != 0) 'hp': s.hp,
  if (s.attack != 0) 'attack': s.attack,
  if (s.spirit != 0) 'spirit': s.spirit,
  if (s.armour != 0) 'armour': s.armour,
  if (s.resist != 0) 'resist': s.resist,
  if (s.speed != 0) 'speed': s.speed,
  if (s.crit != 0) 'crit': s.crit,
  if (s.energyGain != 0) 'energyGain': s.energyGain,
};

Map<String, Object?> effectToJson(Effect e) {
  final scope = e.scope == EffectScope.targets || e is HpCostEffect
      ? null
      : e.scope.name;
  final body = switch (e) {
    DamageEffect() => {
      'type': 'damage',
      'power': e.power,
      'damageType': e.type.name,
      if (e.scalesWithOverride != null)
        'scalesWith': e.scalesWithOverride!.name,
      if (e.bonusPerDebuff != 0) 'bonusPerDebuff': e.bonusPerDebuff,
    },
    HealEffect() => {'type': 'heal', 'power': e.power},
    ShieldEffect() => {'type': 'shield', 'power': e.power, 'turns': e.turns},
    StatusEffect() => {
      'type': 'status',
      'status': e.kind.name,
      'turns': e.turns,
      if (e.power != 0) 'power': e.power,
    },
    EnergyEffect() => {
      'type': 'energy',
      'mode': e.mode.name,
      'amount': e.amount,
    },
    EnergyLockEffect() => {'type': 'energyLock', 'turns': e.turns},
    TimelineEffect() => {
      'type': 'timeline',
      if (e.push != 0) 'push': e.push,
      if (e.toFront) 'toFront': true,
    },
    DispelEffect() => {'type': 'dispel'},
    CleanseEffect() => {'type': 'cleanse'},
    HpCostEffect() => {'type': 'hpCost', 'share': e.share},
  };
  return {...body, 'scope': ?scope};
}

Map<String, Object?> skillToJson(SkillDef s) => {
  'name': s.name,
  'target': s.target.name,
  if (s.cooldown != 0) 'cooldown': s.cooldown,
  if (s.respectsReach) 'respectsReach': true,
  'effects': [for (final e in s.effects) effectToJson(e)],
  if (s.note.isNotEmpty) 'note': s.note,
};

Map<String, Object?> unitToJson(UnitDef u, {required bool hero}) => {
  'id': u.id,
  'name': u.name,
  if (u.era.isNotEmpty) 'origin': u.era,
  if (hero) 'tier': u.tier.label,
  if (hero) 'starter': u.starter,
  if (u.joins case final j?)
    'joins': {
      'chapter': ?j.chapter,
      'stage': ?j.stage,
      'stars': ?j.stars,
      'trial': ?j.trial,
    },
  'mount': ?u.mount,
  if (!hero) 'named': u.isHero,
  'class': u.heroClass.name,
  'binhChung': [for (final b in u.binhChung) b.name],
  'stats': statsToJson(u.stats),
  'basic': skillToJson(u.basic),
  if (u.skill != null) 'skill': skillToJson(u.skill!),
  if (u.ultimate != null) 'ultimate': skillToJson(u.ultimate!),
  if (u.passive != Passive.none) 'passive': u.passive.name,
  if (u.passiveText.isNotEmpty) 'passiveText': u.passiveText,
};

Map<String, Object?> gearToJson(GearDef g) => {
  'id': g.id,
  'name': g.name,
  'slot': g.slot.name,
  'base': gearStatsToJson(g.base),
  'perLevel': gearStatsToJson(g.perLevel),
  if (g.note.isNotEmpty) 'note': g.note,
  if (g.droppedBy != null) 'droppedBy': g.droppedBy,
};

Map<String, Object?> stageToJson(StageDef s) => {
  'id': s.id,
  'chapter': s.chapter,
  'number': s.number,
  'name': s.name,
  'intro': s.intro,
  if (s.history case final h?)
    'history': {
      'title': h.title,
      'result': h.result,
      'text': h.text,
      'source': h.source,
    },
  if (s.field != FieldKind.plain) 'field': s.field.name,
  'enemyPower': s.enemyPower,
  'level': s.level,
  if (s.promoted != 0) 'promoted': s.promoted,
  'enemies': [
    for (final e in s.enemies)
      {
        'unit': e.def.id,
        'slot': slotName(e.slot),
        if (e.binhChung != null) 'binhChung': e.binhChung!.name,
      },
  ],
  if (s.drops.isNotEmpty)
    'drops': [
      for (final d in s.drops) {'gear': d.gear.id, 'chance': d.chance},
    ],
  if (s.shards.isNotEmpty)
    'shards': [
      for (final d in s.shards)
        {'hero': d.hero.id, 'chance': d.chance, 'count': d.count},
    ],
};

// ------------------------------------------------------------------ reader

final _idPattern = RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$');

class _Reader {
  _Reader(this.files);
  final Map<String, Object?> files;
  final issues = <ContentIssue>[];

  void _err(String where, String msg) => issues.add(ContentIssue(where, msg));
  void _warn(String where, String msg) =>
      issues.add(ContentIssue(where, msg, error: false));

  List<Map<String, Object?>> _list(String name) {
    final v = files[name];
    if (v == null) return const [];
    if (v is! List) {
      _err(name, 'must be a list');
      return const [];
    }
    final out = <Map<String, Object?>>[];
    for (final (i, item) in v.indexed) {
      if (item is Map<String, Object?>) {
        out.add(item);
      } else {
        _err('$name/$i', 'must be an object');
      }
    }
    return out;
  }

  String _where(String file, Map<String, Object?> m, int i) {
    final id = m['id'];
    return '$file/${id is String && id.isNotEmpty ? id : '#${i + 1}'}';
  }

  /// Runs [f]; a thrown error becomes an issue at [where].
  T? _try<T>(String where, T Function() f) {
    try {
      return f();
    } on FormatException catch (e) {
      _err(where, e.message);
    } on ArgumentError catch (e) {
      _err(where, '${e.message}');
    } on TypeError catch (_) {
      _err(where, 'a field has the wrong type');
    } on StateError catch (e) {
      _err(where, e.message);
    }
    return null;
  }

  ({GameData? data, List<ContentIssue> issues}) read() {
    final heroes = _units('heroes', hero: true);
    final enemies = _units('enemies', hero: false);
    final unitIds = <String, String>{};
    for (final (file, list) in [('heroes', heroes), ('enemies', enemies)]) {
      for (final u in list) {
        final other = unitIds[u.id];
        if (other != null) {
          _err('$file/${u.id}', 'id is also used in $other');
        }
        unitIds[u.id] = file;
      }
    }

    final gear = <GearDef>[];
    for (final (i, m) in _list('gear').indexed) {
      final where = _where('gear', m, i);
      final g = _try(where, () => _gear(m));
      if (g == null) continue;
      if (gear.any((x) => x.id == g.id)) _err(where, 'id is used twice');
      gear.add(g);
    }

    final allUnits = {
      for (final u in [...heroes, ...enemies]) u.id: u,
    };
    final gearById = {for (final g in gear) g.id: g};
    final heroIds = {for (final h in heroes) h.id};
    for (final h in heroes) {
      if (h.starter && h.joins != null) {
        _err('heroes/${h.id}', 'a starter cannot also join later');
      }
      final mount = h.mount;
      if (mount != null && gearById[mount]?.slot != GearSlot.mount) {
        _err('heroes/${h.id}', '"$mount" is not a mount');
      }
    }

    final stages = <StageDef>[];
    for (final (i, m) in _list('stages').indexed) {
      final where = _where('stages', m, i);
      final s = _try(
        where,
        () => _stage(m, allUnits, heroIds, gearById, where),
      );
      if (s == null) continue;
      if (stages.any((x) => x.id == s.id)) _err(where, 'id is used twice');
      final same = _find(
        stages,
        (x) => x.chapter == s.chapter && x.number == s.number,
      );
      if (same != null) {
        _err(
          where,
          'chapter ${s.chapter} already has a stage ${s.number}: ${same.id}',
        );
      }
      stages.add(s);
    }

    for (final g in gear.where((g) => !g.isStarter)) {
      final dropped = stages.any((s) => s.drops.any((d) => d.gear.id == g.id));
      if (!dropped) {
        _warn(
          'gear/${g.id}',
          'boss gear that no stage drops yet, so players cannot get it',
        );
      }
    }

    for (final h in heroes.where((h) => !h.starter)) {
      if (h.joins == null &&
          !stages.any((s) => s.shards.any((d) => d.hero.id == h.id))) {
        _warn('heroes/${h.id}', 'players have no way to recruit this hero');
      }
    }

    final game = _try('game', () => _game(allUnits, gearById));

    final starters = heroes.where((h) => h.starter).length;
    if (starters != 5) {
      _warn(
        'heroes',
        'there should be exactly 5 starter heroes, not $starters',
      );
    }

    if (issues.any((i) => i.error) || game == null) {
      return (data: null, issues: issues);
    }
    return (
      data: GameData(
        heroes: heroes,
        enemies: enemies,
        gear: gear,
        stages: stages,
        lineup: game.lineup,
        starterSet: game.starterSet,
        starterGearLevel: game.level,
      ),
      issues: issues,
    );
  }

  List<UnitDef> _units(String file, {required bool hero}) {
    final out = <UnitDef>[];
    for (final (i, m) in _list(file).indexed) {
      final where = _where(file, m, i);
      final u = _try(where, () => _unit(m, hero: hero, where: where));
      if (u == null) continue;
      if (out.any((x) => x.id == u.id)) _err(where, 'id is used twice');
      out.add(u);
    }
    return out;
  }

  UnitDef _unit(
    Map<String, Object?> m, {
    required bool hero,
    required String where,
  }) {
    final id = _id(m);
    final binh = [
      for (final b in _req<List<Object?>>(m, 'binhChung'))
        BinhChung.values.byName(b! as String),
    ];
    if (binh.isEmpty || binh.length > 2) {
      throw const FormatException('needs one or two binh chủng');
    }
    if (binh.toSet().length != binh.length) {
      throw const FormatException('binh chủng is listed twice');
    }
    final stats = _stats(_req(m, 'stats'));
    final skillMap = m['skill'] as Map<String, Object?>?;
    final ultMap = m['ultimate'] as Map<String, Object?>?;
    if (hero && ultMap == null) _warn(where, 'hero has no ultimate');
    return UnitDef(
      id: id,
      name: _name(m),
      era: (m['origin'] as String?) ?? '',
      heroClass: HeroClass.values.byName(_req(m, 'class')),
      binhChung: binh,
      stats: stats,
      basic: _skill(_req(m, 'basic'), id, SkillSlot.basic),
      skill: skillMap == null ? null : _skill(skillMap, id, SkillSlot.skill),
      ultimate: ultMap == null ? null : _skill(ultMap, id, SkillSlot.ultimate),
      passive: m['passive'] == null
          ? Passive.none
          : Passive.values.byName(m['passive']! as String),
      passiveText: (m['passiveText'] as String?) ?? '',
      isHero: hero || (m['named'] as bool? ?? false),
      tier: hero ? Tier.parse(_req(m, 'tier')) : Tier.c,
      starter: hero && (m['starter'] as bool? ?? false),
      joins: hero ? _joining(m['joins'] as Map<String, Object?>?) : null,
      mount: hero ? m['mount'] as String? : null,
    );
  }

  Joining? _joining(Map<String, Object?>? m) {
    if (m == null) return null;
    int whole(String k) {
      final n = _req<num>(m, k).toInt();
      if (n < 1) throw FormatException('"$k" must be 1 or more');
      return n;
    }

    final trial = (m['trial'] as String?)?.trim() ?? '';
    if (trial.isNotEmpty) return Joining.trial(trial);
    if (m['stars'] != null) return Joining.stars(whole('stars'));
    final stage = whole('stage');
    if (stage > stagesPerChapter) {
      throw const FormatException(
        'the stage a hero joins on must be from 1 to $stagesPerChapter',
      );
    }
    return Joining.stage(whole('chapter'), stage);
  }

  Stats _stats(Map<String, Object?> m) {
    int i(String k) => _req<num>(m, k).round();
    final s = Stats(
      hp: i('hp'),
      attack: i('attack'),
      spirit: i('spirit'),
      armour: i('armour'),
      resist: i('resist'),
      speed: i('speed'),
      crit: ((m['crit'] as num?) ?? 0.1).toDouble(),
    );
    if (s.hp <= 0) throw const FormatException('HP must be above 0');
    if (s.speed <= 0) throw const FormatException('speed must be above 0');
    if (s.crit < 0 || s.crit > 1) {
      throw const FormatException('crit must be between 0 and 1');
    }
    return s;
  }

  SkillDef _skill(Map<String, Object?> m, String unitId, SkillSlot slot) {
    final effects = [
      for (final e in _req<List<Object?>>(m, 'effects'))
        _effect(e! as Map<String, Object?>),
    ];
    if (effects.isEmpty) {
      throw FormatException('the ${slot.name} skill has no effects');
    }
    final cd = (m['cooldown'] as num?)?.toInt() ?? 0;
    if (cd < 0) throw const FormatException('cooldown cannot be negative');
    return SkillDef(
      id: '$unitId.${slot.name}',
      name: _name(m),
      slot: slot,
      target: TargetRule.values.byName(_req(m, 'target')),
      effects: effects,
      cooldown: cd,
      respectsReach: m['respectsReach'] as bool? ?? false,
      note: (m['note'] as String?) ?? '',
    );
  }

  Effect _effect(Map<String, Object?> m) {
    final scope = m['scope'] == null
        ? EffectScope.targets
        : EffectScope.values.byName(m['scope']! as String);
    double d(String k, [double? fallback]) {
      final v = m[k] as num?;
      if (v == null) {
        if (fallback != null) return fallback;
        throw FormatException('effect is missing "$k"');
      }
      return v.toDouble();
    }

    int n(String k, [int? fallback]) => d(k, fallback?.toDouble()).round();
    final type = _req<String>(m, 'type');
    return switch (type) {
      'damage' => DamageEffect(
        d('power'),
        type: DamageType.values.byName(_req(m, 'damageType')),
        scalesWithOverride: m['scalesWith'] == null
            ? null
            : ScalesWith.values.byName(m['scalesWith']! as String),
        bonusPerDebuff: d('bonusPerDebuff', 0),
        scope: scope,
      ),
      'heal' => HealEffect(d('power'), scope: scope),
      'shield' => ShieldEffect(d('power'), turns: n('turns', 2), scope: scope),
      'status' => StatusEffect(
        StatusKind.values.byName(_req(m, 'status')),
        turns: n('turns', 1),
        power: d('power', 0),
        scope: scope,
      ),
      'energy' => EnergyEffect(
        EnergyMode.values.byName(_req(m, 'mode')),
        n('amount'),
        scope: scope,
      ),
      'energyLock' => EnergyLockEffect(n('turns'), scope: scope),
      'timeline' => TimelineEffect(
        push: d('push', 0),
        toFront: m['toFront'] as bool? ?? false,
        scope: scope,
      ),
      'dispel' => DispelEffect(scope: scope),
      'cleanse' => CleanseEffect(scope: scope),
      'hpCost' => HpCostEffect(d('share')),
      _ => throw FormatException('unknown effect type "$type"'),
    };
  }

  GearStats _gearStats(Map<String, Object?>? m) {
    if (m == null) return GearStats.zero;
    double d(String k) => ((m[k] as num?) ?? 0).toDouble();
    return GearStats(
      hp: d('hp'),
      attack: d('attack'),
      spirit: d('spirit'),
      armour: d('armour'),
      resist: d('resist'),
      speed: d('speed'),
      crit: d('crit'),
      energyGain: d('energyGain'),
    );
  }

  GearDef _gear(Map<String, Object?> m) {
    final boss = (m['droppedBy'] as String?)?.trim();
    return GearDef(
      id: _id(m),
      name: _name(m),
      slot: GearSlot.values.byName(_req(m, 'slot')),
      base: _gearStats(m['base'] as Map<String, Object?>?),
      perLevel: _gearStats(m['perLevel'] as Map<String, Object?>?),
      note: (m['note'] as String?) ?? '',
      droppedBy: boss == null || boss.isEmpty ? null : boss,
    );
  }

  HistoryCard? _history(Map<String, Object?>? m) {
    if (m == null) return null;
    String part(String key) {
      final v = (m[key] as String?)?.trim() ?? '';
      if (v.isEmpty) throw FormatException('the history card has no $key');
      return v;
    }

    return HistoryCard(
      title: part('title'),
      result: part('result'),
      text: part('text'),
      source: part('source'),
    );
  }

  StageDef _stage(
    Map<String, Object?> m,
    Map<String, UnitDef> units,
    Set<String> heroIds,
    Map<String, GearDef> gear,
    String where,
  ) {
    final chapter = _req<num>(m, 'chapter').toInt();
    final number = _req<num>(m, 'number').toInt();
    if (chapter < 1) throw const FormatException('chapter starts at 1');
    if (number < 1 || number > stagesPerChapter) {
      throw const FormatException(
        'stage number must be from 1 to $stagesPerChapter',
      );
    }
    final power = _req<num>(m, 'enemyPower').toDouble();
    if (power <= 0) throw const FormatException('enemy power must be above 0');
    final level = (m['level'] as num?)?.toInt() ?? StageDef.defaultLevel;
    if (level < 1 || level > maxGearLevel) {
      throw const FormatException('stage level must be 1–$maxGearLevel');
    }
    final promoted = (m['promoted'] as num?)?.toInt() ?? 0;
    if (promoted < 0 || promoted > 5) {
      throw const FormatException('promoted heroes must be 0–5');
    }

    final enemies = <StageSlot>[];
    for (final e in _req<List<Object?>>(m, 'enemies')) {
      final em = e! as Map<String, Object?>;
      final id = _req<String>(em, 'unit');
      final def = units[id];
      if (def == null) throw FormatException('no unit has the id "$id"');
      final slot = parseSlot(_req(em, 'slot'));
      if (enemies.any((x) => x.slot == slot)) {
        throw FormatException('two enemies stand in ${slotName(slot)}');
      }
      final b = em['binhChung'] == null
          ? null
          : BinhChung.values.byName(em['binhChung']! as String);
      if (b != null && !def.binhChung.contains(b)) {
        throw FormatException('${def.name} cannot fight as ${b.label}');
      }
      enemies.add(StageSlot(def, slot, binhChung: b));
    }
    if (enemies.isEmpty) {
      throw const FormatException('the stage has no enemies');
    }

    final drops = <GearDrop>[];
    for (final d in (m['drops'] as List<Object?>?) ?? const []) {
      final dm = d! as Map<String, Object?>;
      final id = _req<String>(dm, 'gear');
      final g = gear[id];
      if (g == null) throw FormatException('no gear has the id "$id"');
      final chance = _req<num>(dm, 'chance').toDouble();
      if (chance <= 0 || chance > 1) {
        throw FormatException(
          'the chance for $id must be above 0 and at most 1',
        );
      }
      drops.add(GearDrop(g, chance));
    }
    final total = drops.fold(0.0, (s, d) => s + d.chance);
    if (total > 1 + 1e-9) {
      throw FormatException(
        'drop chances add up to ${(total * 100).round()}%, more than 100%',
      );
    }
    final shards = <ShardDrop>[];
    for (final d in (m['shards'] as List<Object?>?) ?? const []) {
      final dm = d! as Map<String, Object?>;
      final id = _req<String>(dm, 'hero');
      final hero = units[id];
      if (hero == null) throw FormatException('no unit has the id "$id"');
      if (hero.starter || !heroIds.contains(id)) {
        throw FormatException('${hero.name} is not a hero players recruit');
      }
      if (shards.any((x) => x.hero.id == id)) {
        throw FormatException('${hero.name} drops shards twice');
      }
      final chance = _req<num>(dm, 'chance').toDouble();
      if (chance <= 0 || chance > 1) {
        throw FormatException(
          'the shard chance for $id must be above 0 and at most 1',
        );
      }
      final count = (dm['count'] as num?)?.toInt() ?? 1;
      if (count < 1) throw FormatException('shards of $id must be 1 or more');
      shards.add(ShardDrop(hero, chance, count: count));
    }
    final shardTotal = shards.fold(0.0, (s, d) => s + d.chance);
    if (shardTotal > 1 + 1e-9) {
      throw FormatException(
        'shard chances add up to ${(shardTotal * 100).round()}%, '
        'more than 100%',
      );
    }
    final s = StageDef(
      id: _id(m),
      name: _name(m),
      intro: (m['intro'] as String?) ?? '',
      history: _history(m['history'] as Map<String, Object?>?),
      chapter: chapter,
      number: number,
      enemyPower: power,
      level: level,
      promoted: promoted,
      field: m['field'] == null
          ? FieldKind.plain
          : FieldKind.values.byName(_req(m, 'field')),
      enemies: enemies,
      drops: drops,
      shards: shards,
    );
    if (shards.isNotEmpty && !s.isBossStage) {
      _warn(where, 'drops shards but is not a boss stage (5, 10, 15 or 20)');
    }
    if (drops.isNotEmpty && !s.isBossStage) {
      _warn(where, 'drops gear but is not a boss stage (5, 10, 15 or 20)');
    }
    if (s.isBossStage && drops.isEmpty) {
      _warn(where, 'boss stage with no gear drops');
    }
    if (s.history == null) _warn(where, 'no history card');
    return s;
  }

  ({List<LineupSlot> lineup, Map<GearSlot, GearDef> starterSet, int level})
  _game(Map<String, UnitDef> units, Map<String, GearDef> gear) {
    final m = files['game'];
    if (m is! Map<String, Object?>) {
      throw const FormatException('game settings are missing');
    }
    final level = _req<num>(m, 'starterGearLevel').toInt();
    if (level < 1 || level > maxGearLevel) {
      throw const FormatException('starter gear level must be 1–100');
    }
    final set = <GearSlot, GearDef>{};
    for (final e in _req<Map<String, Object?>>(m, 'starterSet').entries) {
      final slot = GearSlot.values.byName(e.key);
      final g = gear[e.value];
      if (g == null) throw FormatException('no gear has the id "${e.value}"');
      if (g.slot != slot) {
        throw FormatException('${g.name} is not a ${slot.label} piece');
      }
      if (!g.isStarter) {
        throw FormatException('${g.name} is boss gear, not starter gear');
      }
      set[slot] = g;
    }
    final lineup = <LineupSlot>[];
    for (final e in _req<List<Object?>>(m, 'lineup')) {
      final em = e! as Map<String, Object?>;
      final id = _req<String>(em, 'unit');
      final def = units[id];
      if (def == null) throw FormatException('no unit has the id "$id"');
      if (!def.starter) {
        throw FormatException(
          '${def.name} is in the line-up but not a starter',
        );
      }
      final slot = parseSlot(_req(em, 'slot'));
      if (lineup.any((x) => x.slot == slot)) {
        throw FormatException('two starters stand in ${slotName(slot)}');
      }
      if (lineup.any((x) => x.def.id == id)) {
        throw FormatException('${def.name} is in the line-up twice');
      }
      final mountId = em['mount'] as String?;
      final mount = mountId == null ? null : gear[mountId];
      if (mountId != null && (mount == null || mount.slot != GearSlot.mount)) {
        throw FormatException('"$mountId" is not a mount');
      }
      lineup.add(LineupSlot(def, slot, mount: mount));
    }
    if (lineup.isEmpty || lineup.length > 5) {
      throw const FormatException('the line-up needs 1 to 5 starters');
    }
    return (lineup: lineup, starterSet: set, level: level);
  }

  String _id(Map<String, Object?> m) {
    final id = _req<String>(m, 'id');
    if (!_idPattern.hasMatch(id)) {
      throw FormatException(
        'id "$id" must be lowercase letters, digits and dashes',
      );
    }
    return id;
  }

  String _name(Map<String, Object?> m) {
    final n = _req<String>(m, 'name').trim();
    if (n.isEmpty) throw const FormatException('name is empty');
    return n;
  }
}

T _req<T>(Map<String, Object?> m, String k) {
  final v = m[k];
  if (v == null) throw FormatException('"$k" is missing');
  if (v is! T) throw FormatException('"$k" has the wrong type');
  return v as T;
}
