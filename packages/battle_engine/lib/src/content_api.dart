/// The Long Chiến admin's content calls: read, check, save and simulate,
/// all with the game's own rules. The admin (a Next.js app) runs these
/// through bin/content_cli.dart, so the rules exist only here in Dart.
library;

import 'dart:io';

import 'codec.dart';
import 'gear.dart';
import 'simulate.dart';
import 'status.dart';
import 'types.dart';
import 'drops.dart' show stagesPerChapter;
import 'content_io.dart';

/// An answer: an HTTP-style status and a JSON body.
typedef ApiResult = ({int status, Object body});

class ContentApi {
  ContentApi(this.dir);

  /// The `content/long_chien` folder.
  final Directory dir;

  /// Runs [command] with [body] (decoded JSON, may be null).
  ///
  /// - `load`: every file, its issues and the option lists (`meta`).
  /// - `check` {name: json, …}: issues if these unsaved files replaced the
  ///   saved ones.
  /// - `save` {name, file}: replaces one file. 422 with issues if the
  ///   result has errors; otherwise it is written in the canonical layout.
  /// - `simulate` {stage, runs?, gearLevel?, files?}: starters' win rate.
  ApiResult run(String command, Object? body) {
    final files = readContentFiles(dir);
    final b = (body as Map<String, Object?>?) ?? const {};
    switch (command) {
      case 'load':
        return (
          status: 200,
          body: {
            'files': files,
            'issues': _issues(GameData.readContent(files).issues),
            'meta': meta,
          },
        );

      case 'check':
        final draft = {...files, ..._only(b)};
        return (
          status: 200,
          body: {'issues': _issues(GameData.readContent(draft).issues)},
        );

      case 'save':
        final name = b['name'];
        if (name is! String || !contentFiles.contains(name)) {
          return (status: 404, body: {'error': 'no such file: $name'});
        }
        final r = GameData.readContent({...files, name: b['file']});
        if (r.data == null) {
          return (status: 422, body: {'issues': _issues(r.issues)});
        }
        final canonical = r.data!.toJson()[name];
        File('${dir.path}/$name.json')
            .writeAsStringSync(encodeContent(canonical));
        return (
          status: 200,
          body: {'file': canonical, 'issues': _issues(r.issues)},
        );

      case 'simulate':
        final draft = {
          ...files,
          ..._only((b['files'] as Map<String, Object?>?) ?? const {}),
        };
        final r = GameData.readContent(draft);
        if (r.data == null) {
          return (status: 422, body: {'issues': _issues(r.issues)});
        }
        final stage = r.data!.stage('${b['stage']}');
        if (stage == null) {
          return (status: 404, body: {'error': 'no stage ${b['stage']}'});
        }
        final sim = simulateStage(
          r.data!,
          stage,
          runs: ((b['runs'] as num?) ?? 300).toInt().clamp(10, 2000),
          gearLevel: (b['gearLevel'] as num?)?.toInt(),
        );
        return (status: 200, body: sim.toJson());
    }
    return (status: 404, body: {'error': 'unknown command: $command'});
  }

  /// Option lists for the admin's forms, from the engine's enums, so the
  /// admin never has its own copy of them.
  static Map<String, Object?> get meta => {
    'tiers': [for (final t in Tier.values) t.label],
    'classes': _opts(HeroClass.values, (c) => c.label),
    'binhChung': _opts(BinhChung.values, (b) => b.label),
    'gearSlots': _opts(GearSlot.values, (s) => s.label),
    'damageTypes': _opts(DamageType.values, (d) => d.label),
    'statuses': [
      for (final s in StatusKind.values)
        {'value': s.name, 'label': s.label, 'buff': s.isBuff},
    ],
    'stagesPerChapter': stagesPerChapter,
  };

  static List<Map<String, String>> _opts<T extends Enum>(
    List<T> values,
    String Function(T) label,
  ) => [
    for (final v in values) {'value': v.name, 'label': label(v)},
  ];

  /// Keeps only real content file names, so a draft cannot add others.
  static Map<String, Object?> _only(Map<String, Object?> m) => {
    for (final e in m.entries)
      if (contentFiles.contains(e.key)) e.key: e.value,
  };

  static List<Map<String, Object?>> _issues(List<ContentIssue> issues) => [
    for (final i in issues) i.toJson(),
  ];
}
