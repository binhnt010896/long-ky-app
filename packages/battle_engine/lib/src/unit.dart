/// Hero and NPC definitions, and the live unit in a battle.
library;

import 'gear.dart';
import 'skill.dart';
import 'status.dart';
import 'types.dart';

/// Hero stages. Each raises base stats and the skill level cap.
enum HeroStage {
  binhThuong('Bình Thường', 1.0, 40),
  chienTuong('Chiến Tướng', 1.3, 70),
  thanThoai('Thần Thoại', 1.6, 100);

  const HeroStage(this.label, this.statMultiplier, this.skillCap);
  final String label;
  final double statMultiplier;
  final int skillCap;
}

/// Passives the prototype implements. Each is a hook in [Battle].
enum Passive {
  none,

  /// Allies act 5% faster while this unit stands (Trần Hưng Đạo).
  commander,

  /// +25 energy whenever an ally falls (Trần Quốc Toản).
  energyOnAllyFall,

  /// Shield of 15% max HP after an action that defeats an enemy
  /// (Trần Quang Khải).
  shieldOnKill,

  /// Starts the battle with 20 energy (Trần Nhật Duật).
  startEnergy20,

  /// Morale up applied to this unit also goes to every ally (Trần Nhân Tông).
  sharedMorale,

  /// Takes 20% of the damage aimed at Trần Hưng Đạo (Dã Tượng).
  guardsHungDao,

  /// Immune to morale down; morale up for every ally when he falls
  /// (Trần Bình Trọng).
  unbowed,

  /// Immune to bleed (Phạm Ngũ Lão).
  unfeltSpear,
}

/// What pays a hero's full shard cost once, besides boss drops: winning a
/// stage, the campaign's star total, or a trial of their own. The player still
/// recruits the hero with those shards.
class Joining {
  const Joining.stage(int this.chapter, int this.stage)
    : stars = null,
      trial = null;
  const Joining.stars(int this.stars)
    : chapter = null,
      stage = null,
      trial = null;
  const Joining.trial(String this.trial)
    : chapter = null,
      stage = null,
      stars = null;

  final int? chapter;
  final int? stage;
  final int? stars;

  /// The trial's name. Trials don't exist yet, so nothing pays this way.
  final String? trial;
}

class UnitDef {
  const UnitDef({
    required this.id,
    required this.name,
    required this.heroClass,
    required this.binhChung,
    required this.stats,
    required this.basic,
    this.skill,
    this.ultimate,
    this.passive = Passive.none,
    this.passiveText = '',
    this.era = '',
    this.isHero = true,
    this.tier = Tier.c,
    this.starter = false,
    this.joins,
    this.mount,
  });

  /// Matches the shared people id for heroes, so portraits and bios line up.
  final String id;
  final String name;

  /// Where the hero comes from, shown as a label only. Heroes of any era can
  /// fight together.
  final String era;

  /// Rarity, D to SS. Only matters for heroes.
  final Tier tier;

  /// One of the five heroes every player starts with.
  final bool starter;

  /// What pays this hero's shards once, besides boss drops.
  final Joining? joins;

  /// The mount a recruit arrives on, by gear id; null for the starter mount.
  final String? mount;
  final HeroClass heroClass;

  /// The one or two binh chủng this unit can switch between. The first is the
  /// default.
  final List<BinhChung> binhChung;
  final Stats stats;
  final SkillDef basic;
  final SkillDef? skill;
  final SkillDef? ultimate;
  final Passive passive;
  final String passiveText;

  /// False for nameless NPC units like Kỵ binh Mông Cổ.
  final bool isHero;
}

class Unit {
  Unit(
    this.def, {
    required this.side,
    required this.slot,
    this.stage = HeroStage.binhThuong,
    int skillLevel = 1,
    BinhChung? binhChung,
    double power = 1.0,
    this.gear = Loadout.none,
  }) : skillLevel = skillLevel.clamp(1, stage.skillCap),
       stats = gear.apply(def.stats.scaled(stage.statMultiplier * power)),
       binhChung = binhChung ?? def.binhChung.first {
    hp = stats.hp;
    assert(def.binhChung.contains(this.binhChung));
  }

  final UnitDef def;
  final Side side;
  final Slot slot;
  final HeroStage stage;
  final int skillLevel;

  /// Gear worn; already counted in [stats].
  final Loadout gear;
  final Stats stats;

  /// Multiplies energy gained (Sách lược).
  double get energyGain => 1 + gear.total.energyGain;

  BinhChung binhChung;
  late int hp;
  int energy = 0;
  final List<Status> statuses = [];

  /// Turns left on the skill's cooldown.
  int skillCooldown = 0;

  /// Action value: time left until this unit acts. Lower acts sooner.
  double av = 0;
  bool switchedThisTurn = false;

  static const maxEnergy = 100;

  String get id => '${side.name}-${slot.row.name}${slot.index}';
  String get name => def.name;
  int get maxHp => stats.hp;
  bool get alive => hp > 0;
  double get hpShare => hp / maxHp;
  bool get ultimateReady => def.ultimate != null && energy >= maxEnergy;
  bool get canSwitch => def.binhChung.length == 2 && !switchedThisTurn;
  BinhChung get otherBinhChung =>
      def.binhChung.firstWhere((b) => b != binhChung, orElse: () => binhChung);

  bool has(StatusKind kind) => statuses.any((s) => s.kind == kind);
  Status? status(StatusKind kind) {
    for (final s in statuses) {
      if (s.kind == kind) return s;
    }
    return null;
  }

  int get debuffCount => statuses.where((s) => !s.kind.isBuff).length;

  @override
  String toString() => '$name($id)';
}
