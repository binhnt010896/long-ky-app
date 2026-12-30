import 'dart:convert';
import 'dart:math';

import 'package:battle_engine/battle_engine.dart';
import 'package:battle_engine/content_io.dart';
import 'package:test/test.dart';

/// Uses the real content: Dã Tượng (D), Trần Bình Trọng and Phạm Ngũ Lão (B)
/// drop as shards on chapter 7's stage 5.
void main() {
  final data = loadContent();
  final boss = data.stage('tran-nguyen-05')!;
  final daTuong = data.unit('da-tuong')!;
  final nguLao = data.unit('pham-ngu-lao')!;
  final binhTrong = data.unit('tran-binh-trong')!;
  const front = Slot(FormationRow.front, 0);

  ShardDrop shards(UnitDef hero, int count) => ShardDrop(hero, 1, count: count);
  PlayerArmy reload(PlayerArmy a) =>
      PlayerArmy.fromJson(data, jsonDecode(jsonEncode(a.toJson())));

  /// An army that has recruited [hero].
  PlayerArmy with_(UnitDef hero) {
    final army = PlayerArmy(data)
      ..collect(
        boss,
        const {},
        shards: shards(hero, shardsToRecruit(hero.tier)),
      );
    expect(army.recruit(hero), isTrue);
    return army;
  }

  group('shards', () {
    test('drop at their chances, and always after enough empty wins', () {
      final rng = Random(1);
      const n = 20000;
      final got = <String, int>{};
      for (var i = 0; i < n; i++) {
        final d = rollShards(boss, rng);
        if (d != null) got.update(d.hero.id, (x) => x + 1, ifAbsent: () => 1);
        expect(rollShards(boss, rng, emptyWins: maxEmptyWins), isNotNull);
      }
      for (final d in boss.shards) {
        expect(got[d.hero.id]! / n, closeTo(d.chance, 0.02));
      }
      expect(rollShards(data.stage('tran-nguyen-01')!, rng), isNull);
    });

    test('empty wins count up only on stages with shards', () {
      final army = PlayerArmy(data)
        ..collect(data.stage('tran-nguyen-01')!, const {})
        ..collect(boss, const {})
        ..collect(boss, const {});
      expect(reload(army).emptyWins, 2);
      army.collect(boss, const {}, shards: shards(daTuong, 2));
      expect(army.emptyWins, 0);
      expect(army.shardsOf(daTuong.id), 2);
    });

    test('recruit a hero once there are enough, keeping the rest', () {
      final army = PlayerArmy(data)
        ..collect(boss, const {}, shards: shards(daTuong, 9));
      expect(army.canRecruitAny, isFalse);
      expect(army.recruit(daTuong), isFalse);
      army.collect(boss, const {}, shards: shards(daTuong, 3));
      expect(army.canRecruitAny, isTrue);
      expect(army.recruit(daTuong), isTrue);
      expect(army.shardsOf(daTuong.id), 2);
      expect(army.heroes.last, daTuong);
      expect(army.fights(daTuong.id), isFalse);
      expect(army.recruit(daTuong), isFalse, reason: 'only once');
      expect(army.gearOf(daTuong.id).mount!.def.id, daTuong.mount);
    });

    test('raise a recruit in place of hào khí, but never a starter', () {
      final army = with_(daTuong);
      expect(army.promoteWithShards(daTuong.id), isFalse);
      army.collect(boss, const {}, shards: shards(daTuong, 35));
      expect(army.promotionShards(daTuong.id), 10);
      expect(army.promoteWithShards(daTuong.id), isTrue);
      expect(army.growthOf(daTuong.id).stage, HeroStage.chienTuong);
      expect(army.promotionShards(daTuong.id), 20);
      expect(army.promoteWithShards(daTuong.id), isTrue);
      expect(army.shardsOf(daTuong.id), 5);
      expect(army.promotionShards(daTuong.id), isNull);
      expect(army.promotionShards('tran-quoc-toan'), isNull);
    });
  });

  group('milestones', () {
    // The real stages stop short of 20 for now, so this makes up the rest.
    final full = GameData(
      heroes: data.heroes,
      enemies: data.enemies,
      gear: data.gear,
      lineup: data.lineup,
      starterSet: data.starterSet,
      stages: [
        for (var n = 1; n <= 20; n++)
          StageDef(
            id: 's$n',
            name: '$n',
            intro: '',
            chapter: 7,
            number: n,
            enemies: boss.enemies,
          ),
      ],
    );

    test('stage wins pay the full shards, once each; nobody joins free', () {
      final army = PlayerArmy(full), progress = CampaignProgress();
      final when = <String, int>{};
      for (final s in full.stagesInOrder) {
        progress.record(s, {StarGoal.win, StarGoal.fast});
        for (final h in army.collectMilestones(progress)) {
          expect(army.owns(h.id), isFalse);
          expect(army.shardsOf(h.id), shardsToRecruit(h.tier));
          when[h.id] = s.number;
        }
      }
      expect(when, {daTuong.id: 10, binhTrong.id: 20});
      expect(army.collectMilestones(progress), isEmpty);
      final again = PlayerArmy.fromJson(
        full,
        jsonDecode(jsonEncode(army.toJson())),
      );
      expect(again.collectMilestones(progress), isEmpty);
      expect(again.recruit(daTuong), isTrue);
      expect(again.heroes, hasLength(6));
      expect(again.shardsOf('tran-hung-dao'), 0, reason: 'needs his trial');
    });

    test('a star total can be the condition too', () {
      final progress = CampaignProgress();
      const how = Joining.stars(4);
      progress.record(full.stages[0], {StarGoal.win, StarGoal.fast});
      expect(progress.meets(full, how), isFalse);
      progress.record(full.stages[1], {StarGoal.win, StarGoal.fast});
      expect(progress.meets(full, how), isTrue);
    });

    test('a hero already recruited gets the shards to spare', () {
      final army = PlayerArmy(full)
        ..collect(boss, const {}, shards: shards(daTuong, 10))
        ..recruit(daTuong);
      final progress = CampaignProgress();
      for (final s in full.stagesInOrder.take(10)) {
        progress.record(s, {StarGoal.win});
      }
      expect(army.collectMilestones(progress), [daTuong]);
      expect(army.shardsOf(daTuong.id), 10);
    });

    test('a recruit is as well trained as the team', () {
      final army = PlayerArmy.fromJson(data, {
        'purse': {'iron': 100000, 'binhThu': 100000},
        'shards': {daTuong.id: 10},
      });
      while (army.averageGearLevel < 12) {
        army.upgradeTeamGear();
      }
      for (final h in army.heroes) {
        while (army.growthOf(h.id).skillLevel < 9) {
          army.upgradeSkills(h.id);
        }
      }
      army.recruit(daTuong);
      expect(army.gearOf(daTuong.id).helm!.level, 12);
      expect(army.growthOf(daTuong.id).skillLevel, 9);
    });
  });

  group('the team', () {
    test('a recruit takes a place; the one who stood there sits out', () {
      final army = with_(daTuong);
      final out = army.lineup.firstWhere((s) => s.slot == front).def;
      expect(army.place(daTuong.id, front), isTrue);
      expect(army.lineup, hasLength(5));
      expect(army.fights(out.id), isFalse);
      expect(army.heroes.last, out);
      expect(army.muster().map((u) => u.def.id), contains(daTuong.id));
    });

    test('two who fight swap places and keep their binh chủng', () {
      final army = PlayerArmy(data);
      final a = army.lineup[0], b = army.lineup[3];
      expect(army.startAs(a.def.id, a.def.binhChung.last), isTrue);
      expect(army.place(a.def.id, b.slot), isTrue);
      expect(army.lineup[3].def, a.def);
      expect(army.lineup[0].def, b.def);
      expect(army.binhChungOf(a.def.id), a.def.binhChung.last);
      final unit = army.muster().firstWhere((u) => u.def == a.def);
      expect(unit.binhChung, a.def.binhChung.last);
    });

    test('nobody the player lacks can fight', () {
      final army = PlayerArmy(data);
      expect(army.place(daTuong.id, front), isFalse);
      expect(army.startAs(daTuong.id, BinhChung.boBinh), isFalse);
      expect(
        army.startAs(army.lineup.first.def.id, BinhChung.kyBinh),
        isFalse,
        reason: 'not one of their binh chủng',
      );
    });

    test('is saved; a broken line-up falls back to the starters', () {
      final army = with_(daTuong)..place(daTuong.id, front);
      army.startAs(daTuong.id, BinhChung.boBinh);
      final back = reload(army);
      expect(back.lineup.first.def, daTuong);
      expect(back.binhChungOf(daTuong.id), BinhChung.boBinh);
      expect(back.toJson(), army.toJson());

      final json = jsonDecode(jsonEncode(army.toJson())) as Map;
      (json['heroes'] as Map).remove(daTuong.id);
      expect(
        PlayerArmy.fromJson(data, json).lineup.map((s) => s.def.id),
        data.lineup.map((l) => l.def.id),
      );
    });

    test('only those who fight count for team costs and badges', () {
      final army = with_(daTuong);
      final cost = PlayerArmy(data).teamGearUpgrade!.cost.iron;
      expect(army.teamGearUpgrade!.cost.iron, cost);
    });
  });

  group('kits', () {
    Battle fight(List<UnitDef> mine, {double enemy = 1}) => Battle(
      player: [
        for (final (i, h) in mine.indexed)
          Unit(h, side: Side.player, slot: Slot(FormationRow.back, i)),
      ],
      enemy: buildSide(boss.enemies, Side.enemy, power: enemy),
      seed: 3,
    );

    /// Plays until [test] holds for one action's events.
    List<BattleEvent> until(Battle b, bool Function(List<BattleEvent>) test) {
      const ai = BattleAi();
      while (!b.isOver) {
        final ev = ai.play(b, ai.choose(b));
        if (test(ev)) return ev;
      }
      fail('never happened');
    }

    test('Phạm Ngũ Lão: the attack after his skill is a crit, no bleeding', () {
      final b = fight([nguLao]);
      final me = b.aliveOn(Side.player).first;
      me.statuses.add(Status(StatusKind.focused, turns: 3));
      final ev = until(b, (e) => e.any((x) => x is Damaged && x.source == me));
      final hits = ev.whereType<Damaged>().where((d) => d.source == me);
      expect(hits.every((d) => d.crit), isTrue);
      expect(me.has(StatusKind.focused), isFalse);
    });

    test('Trần Bình Trọng: his fall raises the others', () {
      final b = fight([binhTrong, nguLao], enemy: 3);
      final [me, other] = b.aliveOn(Side.player).toList();
      me.hp = 1;
      until(b, (e) => e.any((x) => x is Defeated && x.unit == me));
      expect(other.has(StatusKind.moraleUp), isTrue);
    });

    test('Trần Bình Trọng: his ultimate brings the others forward', () {
      final b = fight([binhTrong, nguLao]);
      final [me, other] = b.aliveOn(Side.player).toList();
      me.energy = Unit.maxEnergy;
      final ev = until(
        b,
        (e) => e.any((x) => x is ActionUsed && x.skill == binhTrong.ultimate),
      );
      final moved = ev.whereType<TimelineMoved>();
      expect(moved.map((m) => m.unit), contains(other));
      expect(moved.every((m) => m.forward), isTrue);
    });

    test('Dã Tượng takes a share of what is aimed at Trần Hưng Đạo', () {
      final b = fight([data.unit(Battle.hungDaoId)!, daTuong]);
      final [lord, guard] = b.aliveOn(Side.player).toList();
      final ev = until(
        b,
        (e) =>
            e.any((x) => x is Damaged && x.target == lord && x.source != null),
      );
      final dealt = ev.whereType<Damaged>().toList();
      final aimed = dealt.firstWhere((d) => d.target == lord);
      final share = dealt.firstWhere(
        (d) => d.target == guard && d.source == aimed.source,
      );
      expect(share.amount / (share.amount + aimed.amount), closeTo(0.2, 0.01));
    });
  });
}
