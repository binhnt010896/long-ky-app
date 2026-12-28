import 'dart:convert';

import 'package:battle_engine/battle_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _hero = 'tran-quoc-toan';

/// An army with [purse] to spend.
PlayerArmy _rich(Purse purse) => PlayerArmy.fromJson(fixtureData, {
  'purse': {for (final r in Resource.values) r.name: purse[r]},
});

PlayerArmy _reload(PlayerArmy a) =>
    PlayerArmy.fromJson(fixtureData, jsonDecode(jsonEncode(a.toJson())));

void main() {
  final start = fixtureData.starterGearLevel;

  test('a new player has starter gear, no training and an empty purse', () {
    final army = PlayerArmy(fixtureData);
    expect(army.heroes, hasLength(5));
    expect(army.gearOf(_hero).weapon!.level, start);
    expect(army.growthOf(_hero).skillLevel, 1);
    expect(army.canForge, isFalse);
    expect(army.canTrain, isFalse);
    expect(army.upgradeGear(_hero, GearSlot.helm), isFalse);
    expect(army.gearOf(_hero).helm!.level, start);
  });

  test('a win pays each time, a star only when new', () {
    final army = PlayerArmy(fixtureData);
    final first = army.collect(stageBachDang, StarGoal.values.toSet()).paid;
    final again = army.collect(stageBachDang, const {}).paid;
    final win = winReward(stageBachDang);
    expect(again.iron, win.iron);
    expect(again.haoKhi, 0);
    expect(first.iron, win.iron + 3 * starReward.iron);
    expect(first.haoKhi, 3);
    expect(army.purse.iron, first.iron + again.iron);
  });

  test('boss gear can be worn once it drops; a spare one becomes iron', () {
    final army = PlayerArmy(fixtureData);
    expect(army.wear(_hero, boiDaoOMaNhi), isFalse);
    expect(
      army.collect(stageBachDang, const {}, drop: boiDaoOMaNhi).newGear,
      isTrue,
    );
    final spare = army.collect(stageBachDang, const {}, drop: boiDaoOMaNhi);
    expect(spare.newGear, isFalse);
    expect(spare.paid.iron, winReward(stageBachDang).iron + spareGearIron);
    expect(army.wear(_hero, boiDaoOMaNhi), isTrue);
    expect(army.gearOf(_hero).weapon!.def, boiDaoOMaNhi);
    expect(army.gearOf(_hero).weapon!.level, start, reason: 'keeps its level');
  });

  test('a piece goes up one level for its price', () {
    final army = _rich(Purse(iron: gearCost(start)));
    expect(army.canForge, isTrue);
    expect(army.upgradeGear(_hero, GearSlot.helm), isTrue);
    expect(army.gearOf(_hero).helm!.level, start + 1);
    expect(army.purse.iron, 0);
    expect(army.upgradeGear(_hero, GearSlot.helm), isFalse);
  });

  test('the team upgrade lifts only the lowest pieces', () {
    final army = _rich(const Purse(iron: 100000));
    army.upgradeGear(_hero, GearSlot.helm);
    final up = army.teamGearUpgrade!;
    expect(up.level, start + 1);
    expect(up.cost.iron, 24 * gearCost(start));
    expect(army.upgradeTeamGear(), isTrue);
    for (final h in army.heroes) {
      expect(army.gearOf(h.id).pieces.map((g) => g.level).toSet(), {start + 1});
    }
  });

  test('gear stops at the top level', () {
    final army = _rich(const Purse(iron: 1 << 40));
    while (army.upgradeTeamGear()) {}
    expect(army.gearOf(_hero).helm!.level, maxGearLevel);
    expect(army.teamGearUpgrade, isNull);
    expect(army.gearUpgrade(_hero, GearSlot.helm), isNull);
    expect(army.canForge, isFalse);
  });

  test('skills stop at the stage cap until the hero is raised', () {
    final army = _rich(const Purse(binhThu: 1 << 40, haoKhi: 50));
    while (army.upgradeSkills(_hero)) {}
    expect(army.growthOf(_hero).skillLevel, HeroStage.binhThuong.skillCap);
    expect(army.promote(_hero), isTrue);
    expect(army.growthOf(_hero).stage, HeroStage.chienTuong);
    expect(army.purse.haoKhi, 40);
    expect(army.upgradeSkills(_hero), isTrue);
    expect(army.promote(_hero), isTrue);
    expect(army.promotion(_hero), isNull);
  });

  test('training counts in battle', () {
    final army = _rich(const Purse(binhThu: 1000, haoKhi: 10));
    final before = army.muster().firstWhere((u) => u.def.id == _hero);
    army
      ..upgradeSkills(_hero)
      ..promote(_hero);
    final after = army.muster().firstWhere((u) => u.def.id == _hero);
    expect(after.skillLevel, 2);
    expect(after.stage, HeroStage.chienTuong);
    expect(after.maxHp, greaterThan(before.maxHp));
  });

  test('training helps a hero whose skills deal no damage', () {
    // Energy an ally gets from Diên Hồng at [level].
    int given(int level) {
      final b = Battle(
        player: buildSide(
          fixtureData.starterLineup,
          Side.player,
          growth: {'tran-nhan-tong': HeroGrowth(skillLevel: level)},
        ),
        enemy: buildSide(stageBachDang.enemies, Side.enemy),
        seed: 1,
      );
      const ai = BattleAi();
      final king = b.units.firstWhere((u) => u.def.id == 'tran-nhan-tong');
      while (b.current != king) {
        ai.play(b, ai.choose(b));
      }
      final ally = b.units.firstWhere((u) => u.def.id == _hero)..energy = 0;
      b.act(king.def.skill!);
      return ally.energy;
    }

    expect(given(1), 20);
    expect(given(26), 30);
  });

  test('an army survives being saved', () {
    final army = _rich(const Purse(iron: 5000, binhThu: 500, haoKhi: 12));
    army
      ..collect(stageBachDang, StarGoal.values.toSet(), drop: boiDaoOMaNhi)
      ..wear(_hero, boiDaoOMaNhi)
      ..wear(_hero, voiChien)
      ..upgradeGear(_hero, GearSlot.weapon)
      ..upgradeSkills(_hero)
      ..promote(_hero);
    expect(_reload(army).toJson(), army.toJson());
    expect(_reload(army).gearOf(_hero).mount!.def, voiChien);
  });

  test('a damaged save costs only the damaged parts', () {
    final army = PlayerArmy.fromJson(fixtureData, {
      'purse': {'iron': -5, 'binhThu': 'many', 'haoKhi': 3},
      'dropped': ['no-such-gear', 7],
      'heroes': {
        _hero: {
          'stage': 'gone',
          'skill': 999,
          'gear': {
            'weapon': {'id': boiDaoOMaNhi.id, 'level': 500},
            'helm': 'lost',
          },
        },
        'nobody': <String, Object?>{},
      },
    });
    expect(army.purse.iron, 0);
    expect(army.purse.haoKhi, 3);
    expect(army.growthOf(_hero).skillLevel, HeroStage.binhThuong.skillCap);
    // Boss gear that never dropped isn't handed out by a save.
    expect(army.gearOf(_hero).weapon!.def, daoThep);
    expect(army.gearOf(_hero).weapon!.level, maxGearLevel);
    expect(army.gearOf(_hero).helm!.level, start);
    expect(PlayerArmy.fromJson(fixtureData, 'junk').heroes, hasLength(5));
  });
}
