import 'dart:convert';

import 'package:battle_engine/battle_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

StageDef _stage(int chapter, int number) => StageDef(
  id: 'c$chapter-s$number',
  name: 'Màn $number',
  intro: '',
  chapter: chapter,
  number: number,
  enemies: stageBachDang.enemies,
);

GameData _data(List<StageDef> stages) => GameData(
  heroes: fixtureData.heroes,
  enemies: fixtureData.enemies,
  gear: fixtureData.gear,
  stages: stages,
  lineup: fixtureData.lineup,
  starterSet: fixtureData.starterSet,
  starterGearLevel: fixtureData.starterGearLevel,
);

Battle _fight(int seed, {double power = 1}) {
  const ai = BattleAi();
  final b = Battle(
    player: buildSide(defaultLineup, Side.player, gear: defaultGear),
    enemy: buildSide(stageBachDang.enemies, Side.enemy, power: power),
    seed: seed,
  );
  while (!b.isOver) {
    ai.play(b, ai.choose(b));
  }
  return b;
}

void main() {
  test('stars match the battle, and a lost one earns none', () {
    var wins = 0, losses = 0;
    for (var seed = 0; seed < 60; seed++) {
      final b = _fight(seed, power: seed.isEven ? 1.4 : 2.2);
      final stars = starsFor(b);
      if (b.winner != Side.player) {
        losses++;
        expect(stars, isEmpty);
        continue;
      }
      wins++;
      final fallen = 5 - b.aliveOn(Side.player).length;
      expect(stars.contains(StarGoal.win), isTrue);
      expect(stars.contains(StarGoal.fast), b.round <= 7);
      expect(stars.contains(StarGoal.fewLosses), fallen <= 1);
    }
    expect(wins, greaterThan(0));
    expect(losses, greaterThan(0));
  });

  test('a stage opens once every earlier stage that exists is won', () {
    final s1 = _stage(1, 1), s3 = _stage(1, 3), next = _stage(2, 1);
    final data = _data([next, s3, s1]); // in any order; stage 2 isn't made yet
    final p = CampaignProgress();
    expect([s1, s3, next].map((s) => p.isOpen(data, s)), [true, false, false]);
    expect(p.next(data), s1);

    p.record(s1, {StarGoal.win});
    expect([s1, s3, next].map((s) => p.isOpen(data, s)), [true, true, false]);
    expect(p.next(data), s3);

    p.record(s3, {StarGoal.win, StarGoal.fast});
    expect(p.next(data), next);
    expect(p.stagesWon(data, 1), 2);
    expect(p.starsIn(data, 1), 3);
    expect(p.starsIn(data, 2), 0);

    p.record(next, {StarGoal.win});
    expect(p.next(data), isNull);
  });

  test('a won stage stays open when a new stage is added before it', () {
    final s1 = _stage(1, 1), s5 = _stage(1, 5);
    final p = CampaignProgress()..record(s5, {StarGoal.win});
    final data = _data([s1, s5]);
    expect(p.isOpen(data, s5), isTrue);
    expect(p.next(data), s1);
  });

  test('stars add up over several wins and are never taken away', () {
    final s = _stage(1, 1);
    final p = CampaignProgress();
    expect(p.record(s, {StarGoal.win, StarGoal.fast}), {
      StarGoal.win,
      StarGoal.fast,
    });
    expect(p.record(s, {StarGoal.win, StarGoal.fewLosses}), {
      StarGoal.fewLosses,
    });
    expect(p.record(s, const {}), isEmpty);
    expect(p.stars(s), StarGoal.values.toSet());
  });

  test('progress survives saving, and a damaged save is not fatal', () {
    final s = _stage(1, 1);
    final p = CampaignProgress()..record(s, {StarGoal.win, StarGoal.fast});
    final back = CampaignProgress.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(back.stars(s), {StarGoal.win, StarGoal.fast});

    expect(CampaignProgress.fromJson(null).won(s), isFalse);
    expect(CampaignProgress.fromJson('x').won(s), isFalse);
    final odd = CampaignProgress.fromJson({
      s.id: ['win', 'no-such-star', 3],
      'other': 5,
    });
    expect(odd.stars(s), {StarGoal.win});
  });
}
