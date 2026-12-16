// Runs one Long Chiến admin call (see ContentApi) and exits:
//
//   dart run battle_engine:content_cli <load|check|save|simulate> [--content DIR]
//
// The request body is JSON on stdin (may be empty). The answer is one line of
// JSON on stdout: {"status": 200, "body": {...}}. The admin compiles this to a
// native executable so each call takes milliseconds.
import 'dart:convert';
import 'dart:io';

import 'package:battle_engine/content_io.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln(
      'usage: content_cli <load|check|save|simulate> [--content DIR]',
    );
    exitCode = 64;
    return;
  }
  final i = args.indexOf('--content');
  final dir = i >= 0 ? Directory(args[i + 1]) : findContentDir();
  final input = await utf8.decoder.bind(stdin).join();
  Object? body;
  try {
    body = input.trim().isEmpty ? null : jsonDecode(input);
  } on FormatException catch (e) {
    stdout.writeln(
      jsonEncode({
        'status': 400,
        'body': {'error': '$e'},
      }),
    );
    return;
  }
  final r = ContentApi(dir).run(args.first, body);
  stdout.writeln(jsonEncode({'status': r.status, 'body': r.body}));
}
