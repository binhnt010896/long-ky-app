import 'package:battle_engine/battle_engine.dart';
import 'package:test/test.dart';

const _f0 = Slot(FormationRow.front, 0);
const _f1 = Slot(FormationRow.front, 1);
const _b0 = Slot(FormationRow.back, 0);

Battle _stageBattle({int seed = 1}) => Battle(
  player: buildSide(defaultLineup, Side.player),
  enemy: buildSide(
    stageBachDang.enemies,
    Side.enemy,
    power: stageBachDang.enemyPower,
  ),
  seed: seed,
);

/// Plays [b] to the end with the AI on both sides.
void _autoPlay(Battle b) {
  const ai = BattleAi();
  while (!b.isOver) {
    ai.play(b, ai.choose(b));
  }
}

void main() {
  group('binh chủng', () {
    test('triangle: kỵ > bộ > thương > kỵ', () {
      expect(binhChungModifier(BinhChung.kyBinh, BinhChung.boBinh), 1.3);
      expect(binhChungModifier(BinhChung.boBinh, BinhChung.thuongBinh), 1.3);
      expect(binhChungModifier(BinhChung.thuongBinh, BinhChung.kyBinh), 1.3);
      expect(binhChungModifier(BinhChung.boBinh, BinhChung.kyBinh), 0.8);
      expect(binhChungModifier(BinhChung.kyBinh, BinhChung.kyBinh), 1.0);
    });

    test('Thuật sĩ deals and takes +20% against the others', () {
      for (final other in [
        BinhChung.boBinh,
        BinhChung.thuongBinh,
        BinhChung.kyBinh,
      ]) {
        expect(binhChungModifier(BinhChung.thuatSi, other), 1.2);
        expect(binhChungModifier(other, BinhChung.thuatSi), 1.2);
      }
      expect(binhChungModifier(BinhChung.thuatSi, BinhChung.thuatSi), 1.0);
    });

    test('switching is free and once per turn', () {
      final b = _stageBattle();
      final u = b.current;
      if (u.def.binhChung.length < 2) return;
      final before = u.binhChung;
      b.switchBinhChung();
      expect(u.binhChung, isNot(before));
      expect(b.current, same(u));
      expect(() => b.switchBinhChung(), throwsStateError);
    });
  });

  test('every unit has one or two binh chủng', () {
    for (final d in [
      ...tranHeroes,
      ...stageBachDang.enemies.map((s) => s.def),
    ]) {
      expect(d.binhChung.length, inInclusiveRange(1, 2), reason: d.name);
    }
  });

  group('reach and taunt', () {
    test('bộ binh basic attacks cannot reach the back row', () {
      final b = Battle(
        player: [Unit(tranKhanhDu, side: Side.player, slot: _f0)],
        enemy: [
          Unit(boBinhNguyen, side: Side.enemy, slot: _f0),
          Unit(phapSuMongCo, side: Side.enemy, slot: _b0),
        ],
      );
      final khanhDu = b.units.first;
      final targets = b.validTargets(khanhDu, khanhDu.def.basic);
      expect(targets.map((t) => t.def), [boBinhNguyen]);
    });

    test('kỵ binh and Thuật sĩ reach the back row', () {
      final b = Battle(
        player: [Unit(tranQuocToan, side: Side.player, slot: _f0)],
        enemy: [
          Unit(boBinhNguyen, side: Side.enemy, slot: _f0),
          Unit(phapSuMongCo, side: Side.enemy, slot: _b0),
        ],
      );
      final toan = b.units.first;
      expect(b.validTargets(toan, toan.def.basic), hasLength(2));
    });

    test('taunt forces single-target attacks', () {
      final b = Battle(
        player: [Unit(tranHungDao, side: Side.player, slot: _b0)],
        enemy: [
          Unit(boBinhNguyen, side: Side.enemy, slot: _f0),
          Unit(kyBinhMongCo, side: Side.enemy, slot: _f1),
        ],
      );
      final guard = b.units[1];
      guard.statuses.add(Status(StatusKind.taunt, turns: 2));
      final thd = b.units.first;
      expect(b.validTargets(thd, thd.def.basic), [guard]);
    });
  });

  group('energy', () {
    test('basic attack gives 25, guard gives 35', () {
      final b = _stageBattle();
      final u = b.current;
      final e0 = u.energy;
      b.act(u.def.basic, target: b.validTargets(u, u.def.basic).first);
      expect(u.energy, e0 + energyForBasic);

      final v = b.current;
      final e1 = v.energy;
      b.act(guardSkill);
      expect(v.energy, e1 + energyForGuard);
      expect(v.has(StatusKind.guard), isTrue);
    });

    test('ultimate needs a full bar and empties it', () {
      final b = _stageBattle();
      final u = b.current;
      expect(b.usableSkills(u), isNot(contains(u.def.ultimate)));
      u.energy = Unit.maxEnergy;
      final ult = u.def.ultimate;
      if (ult == null) return;
      final target = ult.target.needsChoice
          ? b.validTargets(u, ult).first
          : null;
      b.act(ult, target: target);
      expect(u.energy, lessThan(Unit.maxEnergy));
    });

    test('energy lock blocks gains', () {
      final b = _stageBattle();
      final u = b.current;
      u.statuses.add(Status(StatusKind.energyLock, turns: 3));
      final e0 = u.energy;
      b.act(guardSkill);
      expect(u.energy, e0);
    });

    test('Trần Nhật Duật starts with 20 energy', () {
      final b = Battle(
        player: [Unit(tranNhatDuat, side: Side.player, slot: _b0)],
        enemy: [Unit(boBinhNguyen, side: Side.enemy, slot: _f0)],
      );
      expect(b.units.first.energy, greaterThanOrEqualTo(20));
    });
  });

  group('statuses', () {
    test('stun skips the next turn', () {
      final b = Battle(
        player: [Unit(tranQuocToan, side: Side.player, slot: _f0)],
        enemy: [Unit(boBinhNguyen, side: Side.enemy, slot: _f0)],
      );
      final toan = b.units[0];
      final enemy = b.units[1];
      // Make sure the player acts first, then stun the enemy.
      if (b.current != toan) b.act(guardSkill);
      enemy.statuses.add(Status(StatusKind.stun, turns: 1));
      final events = b.act(guardSkill);
      expect(events.whereType<TurnSkipped>().map((e) => e.unit), [enemy]);
      expect(b.current, toan);
      expect(enemy.has(StatusKind.stun), isFalse);
    });

    test('Bóp nát quả cam costs 10% HP and doubles the next hit', () {
      final b = Battle(
        player: [Unit(tranQuocToan, side: Side.player, slot: _f0)],
        enemy: [Unit(boBinhNguyen, side: Side.enemy, slot: _f0)],
        seed: 7,
      );
      final toan = b.units[0];
      if (b.current != toan) b.act(guardSkill);
      final hp0 = toan.hp;
      b.act(tranQuocToan.skill!);
      expect(toan.hp, hp0 - (toan.maxHp * 0.1).round());
      expect(toan.has(StatusKind.empowered), isTrue);
      while (b.current != toan) {
        b.act(guardSkill);
      }
      b.act(toan.def.basic, target: b.units[1]);
      expect(toan.has(StatusKind.empowered), isFalse);
    });

    test('shield absorbs before HP', () {
      final b = Battle(
        player: [Unit(tranQuocToan, side: Side.player, slot: _f0)],
        enemy: [Unit(boBinhNguyen, side: Side.enemy, slot: _f0)],
      );
      final enemy = b.units[1];
      enemy.statuses.add(Status(StatusKind.shield, turns: 2, amount: 10000));
      while (b.current != b.units[0]) {
        b.act(guardSkill);
      }
      final events = b.act(tranQuocToan.basic, target: enemy);
      final hit = events.whereType<Damaged>().first;
      expect(hit.amount, 0);
      expect(hit.absorbed, greaterThan(0));
      expect(enemy.hp, enemy.maxHp);
    });

    test('Sát Thát moves every ally to the front of the timeline', () {
      final b = _stageBattle();
      final nhanTong = b.units.firstWhere((u) => u.def == tranNhanTong);
      while (b.current != nhanTong) {
        b.act(guardSkill);
      }
      nhanTong.energy = Unit.maxEnergy;
      b.act(tranNhanTong.ultimate!);
      // The next four actors are the other living allies.
      final next = b.previewOrder(4);
      expect(next.every((u) => u.side == Side.player), isTrue);
    });
  });

  group('turn order', () {
    test('faster units act more often', () {
      final b = _stageBattle();
      final order = b.previewOrder(100);
      int count(UnitDef d) => order.where((u) => u.def == d).length;
      expect(count(tranNhanTong), greaterThan(count(boBinhNguyen)));
    });

    test('preview starts with the current unit', () {
      final b = _stageBattle();
      expect(b.previewOrder(8).first, b.current);
      expect(b.previewOrder(8), hasLength(8));
    });
  });

  group('simulation', () {
    test('AI battles always end, and the stage is winnable but not free', () {
      var playerWins = 0;
      var totalActions = 0;
      const runs = 500;
      for (var seed = 0; seed < runs; seed++) {
        final b = _stageBattle(seed: seed);
        _autoPlay(b);
        expect(b.isOver, isTrue);
        expect(b.actionCount, lessThan(Battle.actionLimit));
        if (b.winner == Side.player) playerWins++;
        totalActions += b.actionCount;
      }
      final winRate = playerWins / runs;
      final avgActions = totalActions / runs;
      // ignore: avoid_print
      print(
        'Auto vs AI on ${stageBachDang.name}: '
        'player wins ${(winRate * 100).toStringAsFixed(1)}%, '
        '${avgActions.toStringAsFixed(1)} actions per battle',
      );
      expect(winRate, inInclusiveRange(0.35, 0.95));
      expect(avgActions, inInclusiveRange(20, 90));
    });

    test('same seed, same battle', () {
      final a = _stageBattle(seed: 42);
      final b = _stageBattle(seed: 42);
      _autoPlay(a);
      _autoPlay(b);
      expect(a.actionCount, b.actionCount);
      expect(a.winner, b.winner);
      expect([for (final u in a.units) u.hp], [for (final u in b.units) u.hp]);
    });
  });
}
