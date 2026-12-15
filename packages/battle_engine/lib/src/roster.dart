/// Prototype content: the MVP's six Trần heroes, Nguyên NPC units and one
/// stage. Kits follow the design doc's "Signature hero kits" table, with the
/// river and boat mechanics left out until battlefields exist.
library;

import 'skill.dart';
import 'status.dart';
import 'types.dart';
import 'unit.dart';

// Base stats by class at Bình Thường. Mounted units get +10 speed.
const _tuongQuan = Stats(
  hp: 640,
  attack: 118,
  spirit: 60,
  armour: 60,
  resist: 35,
  speed: 100,
);
const _muuSi = Stats(
  hp: 480,
  attack: 60,
  spirit: 128,
  armour: 35,
  resist: 65,
  speed: 104,
  crit: 0.12,
);
const _hoTro = Stats(
  hp: 540,
  attack: 68,
  spirit: 100,
  armour: 48,
  resist: 55,
  speed: 110,
);

// ------------------------------------------------------------------ heroes

const tranHungDao = UnitDef(
  id: 'tran-hung-dao',
  name: 'Trần Hưng Đạo',
  era: 'Trần',
  heroClass: HeroClass.muuSi,
  binhChung: [BinhChung.thuatSi, BinhChung.boBinh],
  stats: Stats(
    hp: 560,
    attack: 80,
    spirit: 134,
    armour: 45,
    resist: 70,
    speed: 104,
    crit: 0.12,
  ),
  basic: SkillDef(
    id: 'tran-hung-dao.basic',
    name: 'Kiếm lệnh',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.spiritual)],
  ),
  skill: SkillDef(
    id: 'tran-hung-dao.skill',
    name: 'Hịch tướng sĩ',
    slot: SkillSlot.skill,
    target: TargetRule.enemyAll,
    cooldown: 3,
    effects: [
      DamageEffect(0.55, type: DamageType.spiritual),
      EnergyEffect(EnergyMode.burn, 15),
    ],
    note: 'His 1284 call to arms, read to the army before the second invasion.',
  ),
  ultimate: SkillDef(
    id: 'tran-hung-dao.ultimate',
    name: 'Cọc Bạch Đằng',
    slot: SkillSlot.ultimate,
    target: TargetRule.enemyAll,
    effects: [
      DamageEffect(
        1.1,
        type: DamageType.physical,
        scalesWithOverride: ScalesWith.spirit,
      ),
      TimelineEffect(push: 0.3),
    ],
    note: 'The stakes of 1288: the tide falls and the Nguyên fleet is caught.',
  ),
  passive: Passive.commander,
  passiveText: 'Allies act 5% faster while he stands.',
);

const tranQuocToan = UnitDef(
  id: 'tran-quoc-toan',
  name: 'Trần Quốc Toản',
  era: 'Trần',
  heroClass: HeroClass.tuongQuan,
  binhChung: [BinhChung.kyBinh, BinhChung.boBinh],
  stats: Stats(
    hp: 600,
    attack: 126,
    spirit: 55,
    armour: 55,
    resist: 32,
    speed: 110,
    crit: 0.15,
  ),
  basic: SkillDef(
    id: 'tran-quoc-toan.basic',
    name: 'Giáo',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.physical)],
  ),
  skill: SkillDef(
    id: 'tran-quoc-toan.skill',
    name: 'Bóp nát quả cam',
    slot: SkillSlot.skill,
    target: TargetRule.self,
    cooldown: 3,
    effects: [
      HpCostEffect(0.10),
      StatusEffect(StatusKind.empowered, turns: 3, scope: EffectScope.self),
    ],
    note: 'Too young for the war council, he crushed the orange he was given.',
  ),
  ultimate: SkillDef(
    id: 'tran-quoc-toan.ultimate',
    name: 'Phá cường địch',
    slot: SkillSlot.ultimate,
    target: TargetRule.enemyBackRow,
    effects: [DamageEffect(1.35, type: DamageType.physical)],
    note: 'His banner: "Phá cường địch, báo hoàng ân".',
  ),
  passive: Passive.energyOnAllyFall,
  passiveText: 'Gains 25 energy when an ally falls.',
);

const tranKhanhDu = UnitDef(
  id: 'tran-khanh-du',
  name: 'Trần Khánh Dư',
  era: 'Trần',
  heroClass: HeroClass.tuongQuan,
  binhChung: [BinhChung.boBinh, BinhChung.thuongBinh],
  stats: _tuongQuan,
  basic: SkillDef(
    id: 'tran-khanh-du.basic',
    name: 'Đao',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.physical)],
  ),
  skill: SkillDef(
    id: 'tran-khanh-du.skill',
    name: 'Đột kích',
    slot: SkillSlot.skill,
    target: TargetRule.enemySingle,
    cooldown: 2,
    effects: [
      DamageEffect(0.7, type: DamageType.physical),
      EnergyEffect(EnergyMode.drain, 20),
    ],
  ),
  ultimate: SkillDef(
    id: 'tran-khanh-du.ultimate',
    name: 'Vân Đồn',
    slot: SkillSlot.ultimate,
    target: TargetRule.enemyAll,
    effects: [
      DamageEffect(0.8, type: DamageType.physical),
      EnergyLockEffect(2),
    ],
    note: 'Vân Đồn, 1288: he sank the Nguyên supply fleet.',
  ),
);

const tranNhanTong = UnitDef(
  id: 'tran-nhan-tong',
  name: 'Trần Nhân Tông',
  era: 'Trần',
  heroClass: HeroClass.hoTro,
  binhChung: [BinhChung.thuatSi, BinhChung.boBinh],
  stats: _hoTro,
  basic: SkillDef(
    id: 'tran-nhan-tong.basic',
    name: 'Chiếu',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(0.8, type: DamageType.spiritual)],
  ),
  skill: SkillDef(
    id: 'tran-nhan-tong.skill',
    name: 'Diên Hồng',
    slot: SkillSlot.skill,
    target: TargetRule.allyAll,
    cooldown: 3,
    effects: [EnergyEffect(EnergyMode.give, 20)],
    note: 'The 1284 Diên Hồng conference: the elders answered "Đánh!".',
  ),
  ultimate: SkillDef(
    id: 'tran-nhan-tong.ultimate',
    name: 'Sát Thát',
    slot: SkillSlot.ultimate,
    target: TargetRule.allyAll,
    effects: [
      TimelineEffect(toFront: true),
      StatusEffect(StatusKind.moraleUp, turns: 2),
    ],
    note: 'Soldiers tattooed "Sát Thát" (kill the Mongols) on their arms.',
  ),
  passive: Passive.sharedMorale,
  passiveText: 'Morale up on him spreads to the team.',
);

const tranQuangKhai = UnitDef(
  id: 'tran-quang-khai',
  name: 'Trần Quang Khải',
  era: 'Trần',
  heroClass: HeroClass.muuSi,
  binhChung: [BinhChung.thuatSi, BinhChung.thuongBinh],
  stats: _muuSi,
  basic: SkillDef(
    id: 'tran-quang-khai.basic',
    name: 'Thơ',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.spiritual)],
  ),
  skill: SkillDef(
    id: 'tran-quang-khai.skill',
    name: 'Chương Dương',
    slot: SkillSlot.skill,
    target: TargetRule.enemySingle,
    cooldown: 2,
    effects: [
      DamageEffect(0.6, type: DamageType.spiritual),
      TimelineEffect(push: 0.5),
    ],
  ),
  ultimate: SkillDef(
    id: 'tran-quang-khai.ultimate',
    name: 'Đoạt sáo',
    slot: SkillSlot.ultimate,
    target: TargetRule.enemyFrontRow,
    effects: [
      DamageEffect(1.3, type: DamageType.spiritual),
      StatusEffect(StatusKind.stun, turns: 1),
    ],
    note: '"Chương Dương cướp giáo giặc": his poem on the 1285 victory.',
  ),
  passive: Passive.shieldOnKill,
  passiveText: 'Gains a shield after defeating an enemy.',
);

const tranNhatDuat = UnitDef(
  id: 'tran-nhat-duat',
  name: 'Trần Nhật Duật',
  era: 'Trần',
  heroClass: HeroClass.muuSi,
  binhChung: [BinhChung.thuatSi, BinhChung.kyBinh],
  stats: _muuSi,
  basic: SkillDef(
    id: 'tran-nhat-duat.basic',
    name: 'Bút',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.spiritual)],
  ),
  skill: SkillDef(
    id: 'tran-nhat-duat.skill',
    name: 'Thông ngôn',
    slot: SkillSlot.skill,
    target: TargetRule.enemySingle,
    cooldown: 2,
    effects: [
      DamageEffect(0.5, type: DamageType.spiritual),
      DispelEffect(),
      StatusEffect(StatusKind.moraleDown, turns: 2),
    ],
    note: 'He spoke the languages of the peoples around Đại Việt.',
  ),
  ultimate: SkillDef(
    id: 'tran-nhat-duat.ultimate',
    name: 'Hàm Tử',
    slot: SkillSlot.ultimate,
    target: TargetRule.enemySingle,
    effects: [
      DamageEffect(1.6, type: DamageType.spiritual, bonusPerDebuff: 0.3),
    ],
    note: 'Hàm Tử, 1285: his victory over Toa Đô\'s fleet.',
  ),
  passive: Passive.startEnergy20,
  passiveText: 'Starts with 20 energy.',
);

const tranHeroes = [
  tranHungDao,
  tranQuocToan,
  tranKhanhDu,
  tranNhanTong,
  tranQuangKhai,
  tranNhatDuat,
];

// ---------------------------------------------------------- Nguyên units

const kyBinhMongCo = UnitDef(
  id: 'ky-binh-mong-co',
  name: 'Kỵ binh Mông Cổ',
  heroClass: HeroClass.tuongQuan,
  binhChung: [BinhChung.kyBinh],
  isHero: false,
  stats: Stats(
    hp: 460,
    attack: 100,
    spirit: 40,
    armour: 40,
    resist: 25,
    speed: 112,
  ),
  basic: SkillDef(
    id: 'ky-binh-mong-co.basic',
    name: 'Mã tấu',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.physical)],
  ),
  skill: SkillDef(
    id: 'ky-binh-mong-co.skill',
    name: 'Cung ngựa',
    slot: SkillSlot.skill,
    target: TargetRule.enemyBackRow,
    cooldown: 3,
    effects: [DamageEffect(0.55, type: DamageType.physical)],
  ),
);

const boBinhNguyen = UnitDef(
  id: 'bo-binh-nguyen',
  name: 'Bộ binh Nguyên',
  heroClass: HeroClass.tuongQuan,
  binhChung: [BinhChung.boBinh],
  isHero: false,
  stats: Stats(
    hp: 560,
    attack: 88,
    spirit: 40,
    armour: 62,
    resist: 30,
    speed: 94,
  ),
  basic: SkillDef(
    id: 'bo-binh-nguyen.basic',
    name: 'Đao',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.physical)],
  ),
  skill: SkillDef(
    id: 'bo-binh-nguyen.skill',
    name: 'Khiên mây',
    slot: SkillSlot.skill,
    target: TargetRule.self,
    cooldown: 4,
    effects: [
      StatusEffect(StatusKind.taunt, turns: 2, scope: EffectScope.self),
      ShieldEffect(1.6, scope: EffectScope.self),
    ],
  ),
);

const thuongBinhNguyen = UnitDef(
  id: 'thuong-binh-nguyen',
  name: 'Thương binh Nguyên',
  heroClass: HeroClass.tuongQuan,
  binhChung: [BinhChung.thuongBinh],
  isHero: false,
  stats: Stats(
    hp: 500,
    attack: 96,
    spirit: 40,
    armour: 50,
    resist: 28,
    speed: 98,
  ),
  basic: SkillDef(
    id: 'thuong-binh-nguyen.basic',
    name: 'Thương',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.physical)],
  ),
  skill: SkillDef(
    id: 'thuong-binh-nguyen.skill',
    name: 'Trận giáo',
    slot: SkillSlot.skill,
    target: TargetRule.enemyFrontRow,
    cooldown: 3,
    effects: [
      DamageEffect(0.6, type: DamageType.physical),
      StatusEffect(StatusKind.bleed, turns: 2, power: 0.25),
    ],
  ),
);

const phapSuMongCo = UnitDef(
  id: 'phap-su-mong-co',
  name: 'Pháp sư Mông Cổ',
  heroClass: HeroClass.muuSi,
  binhChung: [BinhChung.thuatSi],
  isHero: false,
  stats: Stats(
    hp: 380,
    attack: 40,
    spirit: 104,
    armour: 28,
    resist: 55,
    speed: 102,
  ),
  basic: SkillDef(
    id: 'phap-su-mong-co.basic',
    name: 'Bùa',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.spiritual)],
  ),
  skill: SkillDef(
    id: 'phap-su-mong-co.skill',
    name: 'Khấn trời',
    slot: SkillSlot.skill,
    target: TargetRule.enemySingle,
    cooldown: 3,
    effects: [
      DamageEffect(0.5, type: DamageType.spiritual),
      EnergyEffect(EnergyMode.drain, 15),
    ],
  ),
);

/// The stage's named general. Bạch Đằng, 1288.
const oMaNhi = UnitDef(
  id: 'o-ma-nhi',
  name: 'Ô Mã Nhi',
  era: 'Nguyên',
  heroClass: HeroClass.tuongQuan,
  binhChung: [BinhChung.thuongBinh, BinhChung.boBinh],
  stats: Stats(
    hp: 900,
    attack: 124,
    spirit: 60,
    armour: 64,
    resist: 40,
    speed: 102,
  ),
  basic: SkillDef(
    id: 'o-ma-nhi.basic',
    name: 'Trường thương',
    slot: SkillSlot.basic,
    target: TargetRule.enemySingle,
    respectsReach: true,
    effects: [DamageEffect(1.0, type: DamageType.physical)],
  ),
  skill: SkillDef(
    id: 'o-ma-nhi.skill',
    name: 'Hiệu lệnh',
    slot: SkillSlot.skill,
    target: TargetRule.allyAll,
    cooldown: 4,
    effects: [StatusEffect(StatusKind.moraleUp, turns: 2)],
  ),
  ultimate: SkillDef(
    id: 'o-ma-nhi.ultimate',
    name: 'Thủy quân xung trận',
    slot: SkillSlot.ultimate,
    target: TargetRule.enemyFrontRow,
    effects: [
      DamageEffect(1.2, type: DamageType.physical),
      EnergyEffect(EnergyMode.burn, 25),
    ],
  ),
);

// ------------------------------------------------------------------ stages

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
    this.enemyPower = 1.0,
  });
  final String id;

  /// Multiplies every enemy's stats; the main difficulty dial per stage.
  final double enemyPower;
  final String name;
  final String intro;
  final List<StageSlot> enemies;
}

const _f0 = Slot(FormationRow.front, 0);
const _f1 = Slot(FormationRow.front, 1);
const _b0 = Slot(FormationRow.back, 0);
const _b1 = Slot(FormationRow.back, 1);
const _b2 = Slot(FormationRow.back, 2);

/// Chapter 2 (Trần vs Nguyên), stage 5: the first named general.
const stageBachDang = StageDef(
  id: 'tran-nguyen-05',
  name: 'Màn 5 · Sông Bạch Đằng, 1288',
  enemyPower: 1.25,
  intro:
      'Ô Mã Nhi leads the Nguyên fleet home down the Bạch Đằng. '
      'The tide is about to turn.',
  enemies: [
    StageSlot(boBinhNguyen, _f0),
    StageSlot(oMaNhi, _f1),
    StageSlot(kyBinhMongCo, _b0),
    StageSlot(phapSuMongCo, _b1),
    StageSlot(thuongBinhNguyen, _b2),
  ],
);

/// The prototype's default player line-up.
const defaultLineup = [
  StageSlot(tranKhanhDu, _f0),
  StageSlot(tranQuocToan, _f1),
  StageSlot(tranHungDao, _b0),
  StageSlot(tranNhanTong, _b1),
  StageSlot(tranQuangKhai, _b2),
];

List<Unit> buildSide(
  List<StageSlot> slots,
  Side side, {
  HeroStage stage = HeroStage.binhThuong,
  int skillLevel = 1,
  double power = 1.0,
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
    ),
];
