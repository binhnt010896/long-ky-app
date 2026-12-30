// Checks the real game content in content/long_chien.
import 'dart:convert';
import 'dart:math';

import 'package:battle_engine/battle_engine.dart';
import 'package:battle_engine/content_io.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  final files = readContentFiles(findContentDir());

  test('content loads with no errors', () {
    final r = GameData.readContent(files);
    expect(r.issues.where((i) => i.error), isEmpty);
    expect(r.data, isNotNull);
  });

  test('writing the content back gives the same files', () {
    final data = GameData.fromJson(files);
    final out = data.toJson();
    for (final name in contentFiles) {
      expect(
        encodeContent(out[name]),
        encodeContent(files[name]),
        reason: name,
      );
    }
  });

  test('fixtures survive a JSON round trip', () {
    final json = jsonDecode(jsonEncode(fixtureData.toJson()));
    final back = GameData.fromJson(json as Map<String, Object?>);
    expect(back.toJson(), fixtureData.toJson());
  });

  test('exactly five starters, all in the line-up, below S tier', () {
    final data = GameData.fromJson(files);
    expect(data.starters, hasLength(5));
    expect(
      data.lineup.map((l) => l.def.id).toSet(),
      data.starters.map((h) => h.id).toSet(),
    );
    for (final h in data.starters) {
      expect(h.tier.index, lessThan(Tier.s.index), reason: h.name);
    }
  });

  test('skill notes are in Vietnamese', () {
    final vietnamese = RegExp(
      '[ăâđêôơưạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ]',
    );
    for (final file in ['heroes', 'enemies']) {
      for (final u in (files[file]! as List).cast<Map<String, Object?>>()) {
        for (final key in ['basic', 'skill', 'ultimate']) {
          final note = (u[key] as Map?)?['note'] as String?;
          if (note == null) continue;
          expect(note, contains(vietnamese), reason: '${u['id']} $key');
        }
      }
    }
  });

  test('every stage is beatable at its level, and a boss is no walkover', () {
    final data = GameData.fromJson(files);
    for (final stage in data.stages) {
      final r = simulateStage(data, stage, runs: 200);
      expect(
        r.winRate,
        stage.isBossStage
            ? inInclusiveRange(0.55, 0.9)
            : greaterThanOrEqualTo(0.75),
        reason: stage.name,
      );
      expect(r.outOfRoundsRate, lessThan(0.05), reason: stage.name);
    }
  });

  test('a new player who spends what they win gets through every stage', () {
    final data = GameData.fromJson(files);
    const ai = BattleAi();
    for (var seed = 0; seed < 20; seed++) {
      final army = PlayerArmy(data);
      final progress = CampaignProgress();
      final rng = Random(seed);
      StageDef? before;
      for (final stage in data.stagesInOrder) {
        for (var tries = 1; !progress.won(stage); tries++) {
          expect(tries, lessThan(15), reason: 'stuck on ${stage.name}');
          final b = Battle(
            player: army.muster(),
            enemy: buildSide(
              stage.enemies,
              Side.enemy,
              power: stage.enemyPower,
            ),
            seed: rng.nextInt(1 << 30),
            field: stage.field,
          );
          while (!b.isOver) {
            ai.play(b, ai.choose(b));
          }
          if (b.winner == Side.player) {
            army.collect(stage, progress.record(stage, starsFor(b)));
          } else if (before != null) {
            army.collect(before, const {}); // wins an earlier stage again
          }
          while (army.upgradeTeamGear()) {}
          while (army.heroes
              .where((h) => army.upgradeSkills(h.id))
              .toList() // everyone, not only the first who can
              .isNotEmpty) {
            // Trains everyone until the Binh thư runs out.
          }
          for (final h in army.heroes) {
            army.promote(h.id);
          }
        }
        before = stage;
      }
    }
  });

  group('content checks', () {
    Map<String, Object?> edit(void Function(Map<String, Object?> f) change) {
      final copy = jsonDecode(jsonEncode(files)) as Map<String, Object?>;
      change(copy);
      return copy;
    }

    List<String> errors(Map<String, Object?> f) => [
      for (final i in GameData.readContent(f).issues)
        if (i.error) '${i.where}: ${i.message}',
    ];

    test('a stage using a deleted unit is an error', () {
      final f = edit((f) {
        (f['enemies']! as List).removeWhere(
          (e) => (e as Map)['id'] == 'o-ma-nhi',
        );
      });
      expect(errors(f), contains(contains('no unit has the id "o-ma-nhi"')));
    });

    test('drop chances above 100% are an error', () {
      final f = edit((f) {
        final stage = (f['stages']! as List).last as Map;
        for (final d in stage['drops'] as List) {
          (d as Map)['chance'] = 0.5;
        }
      });
      expect(errors(f), contains(contains('more than 100%')));
    });

    test('two stages with the same chapter and number are an error', () {
      final f = edit((f) {
        final stages = f['stages']! as List;
        final copy = jsonDecode(jsonEncode(stages.first)) as Map;
        copy['id'] = 'copy';
        stages.add(copy);
      });
      expect(errors(f), contains(contains('already has a stage 1')));
    });

    test('more promoted heroes than a team holds is an error', () {
      final f = edit((f) {
        ((f['stages']! as List).first as Map)['promoted'] = 6;
      });
      expect(errors(f), contains(contains('promoted heroes must be 0–5')));
    });

    test('a history card without a source is an error', () {
      final f = edit((f) {
        final stage = (f['stages']! as List).first as Map;
        (stage['history'] as Map)['source'] = ' ';
      });
      expect(errors(f), contains(contains('history card has no source')));
    });

    test('a stage without a history card is only a warning', () {
      final f = edit((f) {
        ((f['stages']! as List).first as Map).remove('history');
      });
      final r = GameData.readContent(f);
      expect(r.data, isNotNull);
      expect(
        r.issues.where((i) => !i.error).map((i) => i.message),
        contains('no history card'),
      );
    });

    test('a sixth starter is only a warning', () {
      final f = edit((f) {
        final hd = (f['heroes']! as List).firstWhere(
          (h) => (h as Map)['id'] == 'tran-hung-dao',
        ) as Map;
        hd
          ..['starter'] = true
          ..remove('joins');
      });
      final r = GameData.readContent(f);
      expect(r.data, isNotNull);
      expect(
        r.issues.where((i) => !i.error).map((i) => i.message),
        contains(contains('exactly 5 starter heroes')),
      );
    });
  });
}
