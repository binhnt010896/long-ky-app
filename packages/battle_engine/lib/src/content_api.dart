/// The content calls on the files in a folder (dart:io), for the
/// command-line tool. See [ContentCalls] for what each call does.
library;

import 'dart:io';

import 'content_calls.dart';
import 'content_io.dart';

class ContentApi {
  ContentApi(this.dir);

  /// The `content/long_chien` folder.
  final Directory dir;

  /// Runs [command] (`load`, `check`, `save` {name, file} or `simulate`)
  /// with [body] (decoded JSON, may be null). A successful save writes the
  /// file in the canonical layout.
  ApiResult run(String command, Object? body) {
    final files = readContentFiles(dir);
    final b = (body as Map<String, Object?>?) ?? const {};
    switch (command) {
      case 'load':
        return ContentCalls.load(files);
      case 'check':
        return ContentCalls.check(files, b);
      case 'simulate':
        return ContentCalls.simulate(files, b);
      case 'save':
        final r = ContentCalls.save(files, b['name'], b['file']);
        if (r.status != 200) return r;
        final out = r.body as Map<String, Object?>;
        File('${dir.path}/${b['name']}.json')
            .writeAsStringSync(out['text']! as String);
        return (
          status: 200,
          body: {'file': out['file'], 'issues': out['issues']},
        );
    }
    return (status: 404, body: {'error': 'unknown command: $command'});
  }
}
