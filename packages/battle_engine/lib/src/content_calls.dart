/// The Long Chiến admin's content calls (load, check, save, simulate) on
/// files held in memory. Pure Dart, so the same code runs in the command-line
/// tool (ContentApi, dart:io) and in the browser (web/long_chien_engine.dart,
/// compiled to JavaScript). The admin never re-implements a rule.
library;

import 'codec.dart';
import 'drops.dart' show stagesPerChapter;
import 'field.dart';
import 'gear.dart';
import 'simulate.dart';
import 'status.dart';
import 'types.dart';

/// An answer: an HTTP-style status and a JSON body.
typedef ApiResult = ({int status, Object body});

abstract final class ContentCalls {
  /// Every file, its issues and the option lists ([meta]).
  static ApiResult load(Map<String, Object?> files) => (
    status: 200,
    body: {
      'files': files,
      'issues': _issues(GameData.readContent(files).issues),
      'meta': meta,
    },
  );

  /// Issues if [drafts] ({name: json}) replaced the saved [files].
  static ApiResult check(
    Map<String, Object?> files,
    Map<String, Object?> drafts,
  ) => (
    status: 200,
    body: {
      'issues': _issues(
        GameData.readContent({...files, ..._only(drafts)}).issues,
      ),
    },
  );

  /// Checks [file] as the new content of [name]. 422 with the issues if the
  /// result has errors; otherwise the canonical JSON (`file`) and its text in
  /// the canonical layout (`text`), ready to write or commit.
  static ApiResult save(
    Map<String, Object?> files,
    Object? name,
    Object? file,
  ) {
    if (name is! String || !contentFiles.contains(name)) {
      return (status: 404, body: {'error': 'no such file: $name'});
    }
    final r = GameData.readContent({...files, name: file});
    if (r.data == null) {
      return (status: 422, body: {'issues': _issues(r.issues)});
    }
    final canonical = normalizeJson(r.data!.toJson()[name]);
    return (
      status: 200,
      body: {
        'file': canonical,
        'text': encodeContent(canonical),
        'issues': _issues(r.issues),
      },
    );
  }

  /// Auto battles on a stage. [body]: {stage, runs?, gearLevel?, files?}
  /// where files holds unsaved drafts.
  static ApiResult simulate(
    Map<String, Object?> files,
    Map<String, Object?> body,
  ) {
    final draft = {
      ...files,
      ..._only((body['files'] as Map<String, Object?>?) ?? const {}),
    };
    final r = GameData.readContent(draft);
    if (r.data == null) {
      return (status: 422, body: {'issues': _issues(r.issues)});
    }
    final stage = r.data!.stage('${body['stage']}');
    if (stage == null) {
      return (status: 404, body: {'error': 'no stage ${body['stage']}'});
    }
    final sim = simulateStage(
      r.data!,
      stage,
      runs: ((body['runs'] as num?) ?? 300).toInt().clamp(10, 2000),
      gearLevel: (body['gearLevel'] as num?)?.toInt(),
    );
    return (status: 200, body: sim.toJson());
  }

  /// Option lists for the admin's forms, from the engine's enums, so the
  /// admin never has its own copy of them.
  static Map<String, Object?> get meta => {
    'tiers': [for (final t in Tier.values) t.label],
    'classes': _opts(HeroClass.values, (c) => c.label),
    'binhChung': _opts(BinhChung.values, (b) => b.label),
    'gearSlots': _opts(GearSlot.values, (s) => s.label),
    'fields': _opts(FieldKind.values, (f) => f.label),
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
