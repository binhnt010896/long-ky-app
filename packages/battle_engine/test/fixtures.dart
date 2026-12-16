// Fixed content for the rules tests. The game's real content lives in
// content/long_chien/*.json and is edited in the Long Chiến admin; these
// copies stay fixed so rules tests do not break when a kit is rebalanced.
import 'package:battle_engine/battle_engine.dart';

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
  tier: Tier.s,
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
  tier: Tier.c,
  starter: true,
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
  tier: Tier.b,
  starter: true,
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
  tier: Tier.b,
  starter: true,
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
  tier: Tier.b,
  starter: true,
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
  tier: Tier.c,
  starter: true,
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

const _f0 = Slot(FormationRow.front, 0);
const _f1 = Slot(FormationRow.front, 1);
const _b0 = Slot(FormationRow.back, 0);
const _b1 = Slot(FormationRow.back, 1);
const _b2 = Slot(FormationRow.back, 2);

/// Chapter 7 (Trần vs Nguyên, 1285–1288), stage 5: the first boss.
const stageBachDang = StageDef(
  id: 'tran-nguyen-05',
  name: 'Màn 5 · Sông Bạch Đằng, 1288',
  chapter: 7,
  number: 5,
  enemyPower: 1.8,
  drops: [
    GearDrop(boiDaoOMaNhi, 0.15),
    GearDrop(muTruNguyen, 0.15),
    GearDrop(keCocBachDang, 0.08),
  ],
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

/// Every stage that exists so far.
const allStages = [stageBachDang];

/// The prototype's default player line-up.
const defaultLineup = [
  StageSlot(tranKhanhDu, _f0),
  StageSlot(tranQuocToan, _f1),
  StageSlot(tranHungDao, _b0),
  StageSlot(tranNhanTong, _b1),
  StageSlot(tranQuangKhai, _b2),
];

/// The prototype's starting gear: a level-10 set for everyone, with Khánh Dư
/// on a war elephant at the front.
const defaultGearLevel = 10;
final Map<String, Loadout> defaultGear = {
  for (final s in defaultLineup)
    s.def.id: fullSet(
      defaultGearLevel,
      mount: s.def == tranKhanhDu ? voiChien : nguaChien,
    ),
};

// ------------------------------------------------------------------ catalog
// At level 100 a full set adds roughly half again to a Tướng quân's base
// stats, about what one hero stage adds.

const muTru = GearDef(
  id: 'mu-tru',
  name: 'Mũ trụ',
  slot: GearSlot.helm,
  base: GearStats(hp: 20, resist: 4),
  perLevel: GearStats(hp: 1.5, resist: 0.3),
  note: 'Máu và kháng tinh thần',
);

const giapTru = GearDef(
  id: 'giap-tru',
  name: 'Giáp trụ',
  slot: GearSlot.armour,
  base: GearStats(hp: 30, armour: 5),
  perLevel: GearStats(hp: 2, armour: 0.4),
  note: 'Máu và giáp',
);

const daoThep = GearDef(
  id: 'dao-thep',
  name: 'Đao thép',
  slot: GearSlot.weapon,
  base: GearStats(attack: 8, crit: 0.01),
  perLevel: GearStats(attack: 0.5, crit: 0.0005),
  note: 'Sức đánh vật lý và chí mạng',
);

const nguaChien = GearDef(
  id: 'ngua-chien',
  name: 'Ngựa chiến',
  slot: GearSlot.mount,
  base: GearStats(speed: 2),
  perLevel: GearStats(speed: 0.08),
  note: 'Tốc độ',
);

const voiChien = GearDef(
  id: 'voi-chien',
  name: 'Voi chiến',
  slot: GearSlot.mount,
  base: GearStats(hp: 40, armour: 4, speed: -8),
  perLevel: GearStats(hp: 2.5, armour: 0.3),
  note: 'Máu và giáp, nhưng chậm',
);

const binhThu = GearDef(
  id: 'binh-thu-yeu-luoc',
  name: 'Binh thư yếu lược',
  slot: GearSlot.book,
  base: GearStats(spirit: 8, energyGain: 0.05),
  perLevel: GearStats(spirit: 0.5, energyGain: 0.0015),
  note: 'Sức tinh thần và tích nộ nhanh hơn',
);

// ---------------------------------------------------------- boss gear
// Better than the starter piece in the same slot, and only won by beating a
// boss stage (stages 5, 10, 15 and 20 of each chapter). See drops.dart.

/// Ô Mã Nhi, chapter 7 stage 5 (Bạch Đằng, 1288).
const boiDaoOMaNhi = GearDef(
  id: 'boi-dao-o-ma-nhi',
  name: 'Bội đao Ô Mã Nhi',
  slot: GearSlot.weapon,
  base: GearStats(attack: 12, crit: 0.03),
  perLevel: GearStats(attack: 0.7, crit: 0.0007),
  note: 'Thanh đao thu được khi bắt sống Ô Mã Nhi',
  droppedBy: 'Ô Mã Nhi',
);

const muTruNguyen = GearDef(
  id: 'mu-tru-nguyen',
  name: 'Mũ trụ thủy quân Nguyên',
  slot: GearSlot.helm,
  base: GearStats(hp: 30, armour: 2, resist: 6),
  perLevel: GearStats(hp: 2, armour: 0.15, resist: 0.4),
  note: 'Máu, giáp và kháng tinh thần',
  droppedBy: 'Ô Mã Nhi',
);

const keCocBachDang = GearDef(
  id: 'ke-coc-bach-dang',
  name: 'Kế cọc Bạch Đằng',
  slot: GearSlot.book,
  base: GearStats(spirit: 10, energyGain: 0.08),
  perLevel: GearStats(spirit: 0.6, energyGain: 0.002),
  note: 'Cắm cọc chờ nước triều rút: tích nộ nhanh hơn hẳn',
  droppedBy: 'Ô Mã Nhi',
);

const allGear = [
  muTru,
  giapTru,
  daoThep,
  nguaChien,
  voiChien,
  binhThu,
  boiDaoOMaNhi,
  muTruNguyen,
  keCocBachDang,
];

List<GearDef> gearFor(GearSlot slot) =>
    allGear.where((g) => g.slot == slot).toList();

/// A full set at [level], riding [mount] (a horse unless told otherwise).
Loadout fullSet(int level, {GearDef mount = nguaChien}) => Loadout(
  helm: Gear(muTru, level: level),
  armour: Gear(giapTru, level: level),
  weapon: Gear(daoThep, level: level),
  mount: Gear(mount, level: level),
  book: Gear(binhThu, level: level),
);

/// The fixtures as game content. The default line-up swaps Trần Hưng Đạo
/// (S tier, not a starter) for Trần Nhật Duật.
final fixtureData = GameData(
  heroes: tranHeroes,
  enemies: const [
    kyBinhMongCo,
    boBinhNguyen,
    thuongBinhNguyen,
    phapSuMongCo,
    oMaNhi,
  ],
  gear: allGear,
  stages: allStages,
  lineup: const [
    LineupSlot(tranKhanhDu, _f0, mount: voiChien),
    LineupSlot(tranQuocToan, _f1),
    LineupSlot(tranNhatDuat, _b0),
    LineupSlot(tranNhanTong, _b1),
    LineupSlot(tranQuangKhai, _b2),
  ],
  starterSet: const {
    GearSlot.helm: muTru,
    GearSlot.armour: giapTru,
    GearSlot.weapon: daoThep,
    GearSlot.mount: nguaChien,
    GearSlot.book: binhThu,
  },
);
