import 'dart:math';

import 'package:battle_engine/battle_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _f0 = Slot(FormationRow.front, 0);
const _f1 = Slot(FormationRow.front, 1);
const _b0 = Slot(FormationRow.back, 0);

/// The stage battle. Heroes wear no gear unless [gear] is given, so rule
/// tests see base numbers.
Battle _stageBattle({int seed = 1, Map<String, Loadout> gear = const {}}) =>
    Battle(
      player: buildSide(defaultLineup, Side.player, gear: gear),
      enemy: buildSide(
        stageBachDang.enemies,
        Side.enemy,
        power: stageBachDang.enemyPower,
      ),
      seed: seed,
    );

/// One AI action for whoever is up.
void _step(Battle b) {
  const ai = BattleAi();
  ai.play(b, ai.choose(b));
}

/// Plays until it is [u]'s own (not ultimate) turn.
void _stepUntil(Battle b, Unit u) {
  while (b.current != u || b.isUltimateTurn) {
    _step(b);
  }
}

/// Gear so tough that nothing dies inside 20 rounds.
const _wall = GearDef(
  id: 'test-wall',
  name: 'Wall',
  slot: GearSlot.armour,
  base: GearStats(hp: 1e7),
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
    test('basic attack gives 25', () {
      final b = _stageBattle();
      final u = b.current;
      final e0 = u.energy;
      b.act(u.def.basic, target: b.validTargets(u, u.def.basic).first);
      expect(u.energy, e0 + energyForBasic);
    });

    test('ultimates are never picked on a normal turn', () {
      final b = _stageBattle();
      for (var i = 0; i < 40 && !b.isOver; i++) {
        if (!b.isUltimateTurn) {
          expect(
            b.usableSkills(b.current).map((s) => s.slot),
            isNot(contains(SkillSlot.ultimate)),
          );
        }
        _step(b);
      }
    });

    test('a full bar fires the ultimate at once, out of turn', () {
      final b = Battle(
        player: [Unit(tranQuocToan, side: Side.player, slot: _f0)],
        enemy: [Unit(tranKhanhDu, side: Side.enemy, slot: _f0)],
      );
      final u = b.current;
      final w = b.units.firstWhere((x) => x != u);
      w.energy = Unit.maxEnergy;
      final events = b.act(u.def.basic, target: w);
      // w jumps in straight after u, before any time passes.
      expect(events.whereType<TurnStarted>().single.ultimate, isTrue);
      expect(b.current, w);
      expect(b.isUltimateTurn, isTrue);
      expect(b.usableSkills(w), [w.def.ultimate]);
      final av = w.av;
      final ult = w.def.ultimate!;
      b.act(ult, target: ult.target.needsChoice ? u : null);
      expect(w.energy, 0);
      // It keeps its place on the timeline, so its normal turn comes next.
      expect(w.av, lessThanOrEqualTo(av));
      expect(b.current, w);
      expect(b.isUltimateTurn, isFalse);
    });

    test('a stunned unit fires its ultimate once the stun ends', () {
      final b = Battle(
        player: [Unit(tranQuocToan, side: Side.player, slot: _f0)],
        enemy: [Unit(tranKhanhDu, side: Side.enemy, slot: _f0)],
      );
      final u = b.current;
      final w = b.units.firstWhere((x) => x != u);
      w
        ..energy = Unit.maxEnergy
        ..statuses.add(Status(StatusKind.stun, turns: 1));
      final events = b.act(u.def.basic, target: w);
      final started = events.whereType<TurnStarted>().toList();
      expect(events.whereType<TurnSkipped>().single.unit, w);
      expect(started.single.unit, w);
      expect(started.single.ultimate, isTrue);
    });

    test('energy lock blocks gains', () {
      final b = _stageBattle();
      final u = b.current;
      u.statuses.add(Status(StatusKind.energyLock, turns: 3));
      final e0 = u.energy;
      b.act(u.def.basic, target: b.validTargets(u, u.def.basic).first);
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
      _stepUntil(b, toan);
      enemy.statuses.add(Status(StatusKind.stun, turns: 1));
      final events = b.act(toan.def.basic, target: enemy);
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
      _stepUntil(b, toan);
      final hp0 = toan.hp;
      b.act(tranQuocToan.skill!);
      expect(toan.hp, hp0 - (toan.maxHp * 0.1).round());
      expect(toan.has(StatusKind.empowered), isTrue);
      b.act(b.units[1].def.basic, target: toan);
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
      _stepUntil(b, b.units[0]);
      final events = b.act(tranQuocToan.basic, target: enemy);
      final hit = events.whereType<Damaged>().first;
      expect(hit.amount, 0);
      expect(hit.absorbed, greaterThan(0));
      expect(enemy.hp, enemy.maxHp);
    });

    test('Sát Thát moves every ally to the front of the timeline', () {
      final b = _stageBattle();
      final nhanTong = b.units.firstWhere((u) => u.def == tranNhanTong);
      nhanTong.energy = Unit.maxEnergy;
      while (b.current != nhanTong) {
        _step(b);
      }
      expect(b.isUltimateTurn, isTrue);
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
        final b = _stageBattle(seed: seed, gear: defaultGear);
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
      final a = _stageBattle(seed: 42, gear: defaultGear);
      final b = _stageBattle(seed: 42, gear: defaultGear);
      _autoPlay(a);
      _autoPlay(b);
      expect(a.actionCount, b.actionCount);
      expect(a.winner, b.winner);
      expect([for (final u in a.units) u.hp], [for (final u in b.units) u.hp]);
    });
  });

  group('rounds', () {
    test('the first turns fall in round 1, and rounds count up', () {
      final b = _stageBattle();
      expect(b.round, 1);
      expect(Battle.roundAt(Battle.firstRoundTime), 1);
      expect(Battle.roundAt(Battle.firstRoundTime + 0.01), 2);
      expect(Battle.roundAt(Battle.firstRoundTime + Battle.roundTime), 2);
      expect(
        Battle.roundAt(Battle.firstRoundTime + Battle.roundTime + 0.01),
        3,
      );
    });

    test('after 20 rounds without a winner the player loses', () {
      // Both sides are too tough to fall in 20 rounds.
      const wall = Loadout(armour: Gear(_wall));
      final b = Battle(
        player: [
          for (final u in buildSide(defaultLineup, Side.player))
            Unit(u.def, side: u.side, slot: u.slot, gear: wall),
        ],
        enemy: [
          for (final u in buildSide(stageBachDang.enemies, Side.enemy))
            Unit(u.def, side: u.side, slot: u.slot, gear: wall),
        ],
      );
      final events = <BattleEvent>[...b.openingEvents];
      var lastRound = b.round;
      const ai = BattleAi();
      while (!b.isOver) {
        events.addAll(ai.play(b, ai.choose(b)));
        if (!b.isOver) {
          expect(b.round, greaterThanOrEqualTo(lastRound));
          expect(b.round, lessThanOrEqualTo(Battle.maxRounds));
          lastRound = b.round;
        }
      }
      expect(b.winner, Side.enemy);
      expect(b.endReason, EndReason.outOfRounds);
      expect(lastRound, Battle.maxRounds);
      final rounds = events.whereType<RoundStarted>().map((e) => e.round);
      expect(rounds, [for (var r = 2; r <= Battle.maxRounds; r++) r]);
      final end = events.whereType<BattleEnded>().single;
      expect(end.reason, EndReason.outOfRounds);
    });

    test('a battle won by defeating everyone says so', () {
      final b = _stageBattle(gear: defaultGear);
      _autoPlay(b);
      expect(b.endReason, isNotNull);
      if (b.winner == Side.player) expect(b.endReason, EndReason.defeat);
    });
  });

  group('gear', () {
    test('a piece grows linearly with its level and is capped', () {
      expect(giapTru.at(1).hp, 30);
      expect(giapTru.at(11).hp, 50);
      expect(giapTru.at(maxGearLevel + 50).hp, giapTru.at(maxGearLevel).hp);
      expect(const Gear(muTru, level: 500).withLevel(500).level, maxGearLevel);
    });

    test('gear adds to a hero\'s stats', () {
      final bare = Unit(tranKhanhDu, side: Side.player, slot: _f0);
      final geared = Unit(
        tranKhanhDu,
        side: Side.player,
        slot: _f0,
        gear: fullSet(21),
      );
      // Level 21: helm 50 HP, armour 70 HP.
      expect(geared.maxHp, bare.maxHp + 50 + 70);
      expect(geared.stats.attack, bare.stats.attack + 18);
      expect(geared.stats.speed, bare.stats.speed + 4); // 2 + 0.08 × 20
    });

    test('an elephant is tougher but slower than a horse', () {
      Unit on(GearDef mount) => Unit(
        tranKhanhDu,
        side: Side.player,
        slot: _f0,
        gear: Loadout(mount: Gear(mount, level: 50)),
      );
      final horse = on(nguaChien), elephant = on(voiChien);
      expect(elephant.maxHp, greaterThan(horse.maxHp));
      expect(elephant.stats.armour, greaterThan(horse.stats.armour));
      expect(elephant.stats.speed, lessThan(horse.stats.speed));
    });

    test('the strategy book speeds up energy gain', () {
      final b = Battle(
        player: [
          Unit(
            tranKhanhDu,
            side: Side.player,
            slot: _f0,
            gear: const Loadout(book: Gear(binhThu, level: maxGearLevel)),
          ),
        ],
        enemy: [Unit(boBinhNguyen, side: Side.enemy, slot: _f0)],
      );
      final hero = b.units.first;
      expect(hero.energyGain, closeTo(1.1985, 1e-9)); // 5% + 0.15% × 99
      _stepUntil(b, hero);
      final before = hero.energy;
      b.act(hero.def.basic, target: b.units[1]);
      expect(hero.energy - before, (energyForBasic * 1.1985).round());
    });

    test('more gear wins more', () {
      double winRate(int level) {
        final gear = {
          for (final e in defaultGear.entries) e.key: e.value.atLevel(level),
        };
        var wins = 0;
        for (var seed = 0; seed < 200; seed++) {
          final b = _stageBattle(seed: seed, gear: gear);
          _autoPlay(b);
          if (b.winner == Side.player) wins++;
        }
        return wins / 200;
      }

      expect(winRate(30), greaterThan(winRate(1)));
    });
  });

  group('boss drops', () {
    test('stages 5, 10, 15 and 20 are boss stages', () {
      expect(stageBachDang.isBossStage, isTrue);
      expect(stageBachDang.drops, isNotEmpty);
      for (final s in allStages) {
        expect(s.drops.isNotEmpty, s.isBossStage);
        final total = s.drops.fold(0.0, (a, d) => a + d.chance);
        expect(total, lessThan(1));
      }
    });

    test('a win drops at most one piece, at the listed rates', () {
      final rng = Random(3);
      const runs = 20000;
      final counts = <String, int>{};
      var nothing = 0;
      for (var i = 0; i < runs; i++) {
        final g = rollDrop(stageBachDang, rng);
        if (g == null) {
          nothing++;
        } else {
          counts[g.id] = (counts[g.id] ?? 0) + 1;
        }
      }
      for (final d in stageBachDang.drops) {
        expect(counts[d.gear.id]! / runs, closeTo(d.chance, 0.01));
      }
      final total = stageBachDang.drops.fold(0.0, (a, d) => a + d.chance);
      expect(nothing / runs, closeTo(1 - total, 0.01));
    });

    test('boss gear has to drop before it can be worn', () {
      final armory = Armory(allGear);
      expect(armory.owns(daoThep), isTrue);
      expect(armory.owns(boiDaoOMaNhi), isFalse);
      expect(armory.usable(GearSlot.weapon), [daoThep]);
      expect(armory.add(boiDaoOMaNhi), isTrue);
      expect(armory.add(boiDaoOMaNhi), isFalse);
      expect(armory.copies(boiDaoOMaNhi), 2);
      expect(armory.usable(GearSlot.weapon), [daoThep, boiDaoOMaNhi]);
    });

    test('every boss piece beats the starter piece in its slot', () {
      for (final g in allGear.where((g) => !g.isStarter)) {
        expect(fixtureData.dropSource(g), isNotNull, reason: g.name);
        final starter = gearFor(g.slot).firstWhere((s) => s.isStarter);
        double sum(GearStats s) =>
            s.hp / 10 +
            s.attack +
            s.spirit +
            s.armour +
            s.resist +
            s.crit * 200 +
            s.energyGain * 100;
        for (final level in [1, 50, 100]) {
          expect(
            sum(g.at(level)),
            greaterThan(sum(starter.at(level))),
            reason: '${g.name} at $level',
          );
        }
      }
    });
  });
}
