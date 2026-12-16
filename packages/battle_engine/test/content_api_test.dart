// The admin's content calls, run against a copy of the real content.
import 'dart:convert';
import 'dart:io';

import 'package:battle_engine/content_io.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late ContentApi api;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('long_chien_');
    for (final f in findContentDir().listSync().whereType<File>()) {
      f.copySync('${dir.path}/${f.uri.pathSegments.last}');
    }
    api = ContentApi(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Map<String, Object?> body(ApiResult r) => r.body as Map<String, Object?>;
  List<Object?> errors(ApiResult r) => [
    for (final i in body(r)['issues']! as List)
      if ((i as Map)['error'] == true) i,
  ];

  test('load returns files, issues and option lists', () {
    final r = api.run('load', null);
    expect(r.status, 200);
    expect((body(r)['files']! as Map).keys, containsAll(['heroes', 'stages']));
    expect(errors(r), isEmpty);
    final meta = body(r)['meta']! as Map;
    expect(meta['tiers'], ['D', 'C', 'B', 'A', 'S', 'SS']);
    expect(meta['stagesPerChapter'], 20);
  });

  test('check reports a stage that uses a deleted enemy', () {
    final files = body(api.run('load', null))['files']! as Map;
    final enemies = [
      for (final e in files['enemies']! as List)
        if ((e as Map)['id'] != 'o-ma-nhi') e,
    ];
    final r = api.run('check', {'enemies': enemies});
    expect(errors(r), isNotEmpty);
  });

  test('save refuses errors and writes nothing', () {
    final before = File('${dir.path}/stages.json').readAsStringSync();
    final r = api.run('save', {
      'name': 'stages',
      'file': [
        {'id': 'X'},
      ],
    });
    expect(r.status, 422);
    expect(File('${dir.path}/stages.json').readAsStringSync(), before);
  });

  test('save writes the canonical layout', () {
    final path = '${dir.path}/gear.json';
    final gear = jsonDecode(File(path).readAsStringSync()) as List;
    (gear.first as Map)['note'] = 'Ghi chú mới';
    final r = api.run('save', {'name': 'gear', 'file': gear});
    expect(r.status, 200);
    final saved = File(path).readAsStringSync();
    expect(saved, endsWith('}\n]\n'));
    expect(saved, contains('Ghi chú mới'));
  });

  test('save rejects unknown files', () {
    expect(api.run('save', {'name': 'secrets', 'file': {}}).status, 404);
  });

  test('simulate runs a stage', () {
    final r = api.run('simulate', {'stage': 'tran-nguyen-05', 'runs': 20});
    expect(r.status, 200);
    expect(body(r)['runs'], 20);
    expect(body(r)['winRate'], isA<num>());
  });
}
