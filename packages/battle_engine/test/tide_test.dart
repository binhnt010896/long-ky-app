import 'package:battle_engine/battle_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Gear so tough that the player's side never falls.
const _wall = GearDef(
  id: 'test-wall',
  name: 'Wall',
  slot: GearSlot.armour,
  base: GearStats(hp: 1e7),
);

Battle _battle({
  int seed = 1,
  FieldKind field = FieldKind.river,
  double power = 1,
  bool wall = false,
}) => Battle(
  player: buildSide(
    defaultLineup,
    Side.player,
    gear: wall
        ? {
            for (final l in defaultLineup)
              l.def.id: const Loadout(armour: Gear(_wall)),
          }
        : defaultGear,
  ),
  enemy: buildSide(stageBachDang.enemies, Side.enemy, power: power),
  seed: seed,
  field: field,
);

List<BattleEvent> _play(Battle b, {int? untilRound}) {
  const ai = BattleAi();
  final out = [...b.openingEvents];
  while (!b.isOver && (untilRound == null || b.round < untilRound)) {
    out.addAll(ai.play(b, ai.choose(b)));
  }
  return out;
}

void main() {
  test('the tide rises for 3 rounds, falls for 3 and repeats', () {
    expect(
      [for (var r = 1; r <= 12; r++) Tide.at(r).level],
      [1, 2, 3, 2, 1, 0, 1, 2, 3, 2, 1, 0],
    );
    expect(
      [
        for (var r = 1; r <= 20; r++)
          if (Tide.at(r).turning) r,
      ],
      [4, 10, 16],
    );
    expect(
      [
        for (var r = 1; r <= 7; r++)
          if (Tide.at(r).low) r,
      ],
      [5, 6],
    );
    expect(
      [
        for (var r = 1; r <= 7; r++)
          if (Tide.at(r).high) r,
      ],
      [3],
    );
  });

  test('the meter counts down to the stakes', () {
    expect(
      [for (var r = 1; r <= 6; r++) Tide.at(r).roundsToStakes],
      [3, 2, 1, 0, 5, 4],
    );
  });

  test('a plain has no tide', () {
    final b = _battle(field: FieldKind.plain);
    expect(b.tide, isNull);
    final events = _play(b);
    expect(events.whereType<TideChanged>(), isEmpty);
    expect(events.whereType<StakesStruck>(), isEmpty);
  });

  test('stakes hit only the fleet, for a share of max HP', () {
    // Both sides are tough enough to live to round 4.
    final events = _play(_battle(power: 6, wall: true), untilRound: 4);
    final at = events.indexWhere((e) => e is StakesStruck);
    expect(at, greaterThan(0));
    final struck = events[at] as StakesStruck;
    expect(struck.targets, isNotEmpty);
    expect(struck.targets.every((u) => u.side == Side.enemy), isTrue);
    final hits = events
        .skip(at + 1)
        .whereType<Damaged>()
        .where((d) => d.source == null && d.type == DamageType.physical)
        .toList();
    expect(hits.map((h) => h.target), struck.targets);
    for (final h in hits) {
      expect(
        h.amount + h.absorbed,
        (h.target.maxHp * Tide.stakesShare).round(),
      );
    }
  });

  test('the fleet is slower at low tide, the player never is', () {
    final b = _battle(power: 6, wall: true);
    final foe = b.aliveOn(Side.enemy).first;
    final friend = b.aliveOn(Side.player).first;
    final before = b.speedOf(foe);
    final own = b.speedOf(friend);
    _play(b, untilRound: 5);
    expect(b.tide!.low, isTrue);
    expect(b.speedOf(foe), closeTo(before * Tide.lowTideSpeed, 1e-9));
    expect(b.speedOf(friend), own);
  });

  test('stakes can fell units without them acting afterwards', () {
    for (var seed = 0; seed < 400; seed++) {
      final b = _battle(seed: seed, power: 1.3);
      final events = _play(b);
      expect(b.isOver, isTrue);
      expect(events.whereType<BattleEnded>(), hasLength(1));
      // Nobody acts once defeated.
      final fallen = <Unit>{};
      for (final e in events) {
        if (e is Defeated) fallen.add(e.unit);
        if (e is TurnStarted) expect(fallen, isNot(contains(e.unit)));
      }
    }
  });

  test('only a special field is written to the stage file', () {
    final json = stageToJson(
      StageDef(
        id: 'x',
        chapter: 1,
        number: 1,
        name: 'X',
        intro: '',
        enemies: stageBachDang.enemies,
        field: FieldKind.river,
      ),
    );
    expect(json['field'], 'river');
    expect(stageToJson(stageBachDang).containsKey('field'), isFalse);
  });
}
