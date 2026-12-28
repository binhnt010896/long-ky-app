// Checks the real game content in content/long_chien.
import 'dart:convert';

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

  test('first boss stage is beatable but not trivial with starter gear', () {
    final data = GameData.fromJson(files);
    final stage = data.stagesInOrder.firstWhere((s) => s.isBossStage);
    final r = simulateStage(data, stage, runs: 300);
    expect(r.winRate, inInclusiveRange(0.55, 0.9));
    expect(r.outOfRoundsRate, lessThan(0.05));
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
        final stage = (f['stages']! as List).first as Map;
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
      expect(errors(f), contains(contains('already has a stage 5')));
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
        hd['starter'] = true;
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
