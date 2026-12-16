// The Long Chiến content calls for the browser. Compiled to JavaScript by the
// admin (apps/long_chien_admin, `npm run engine`):
//
//   dart compile js -O2 web/long_chien_engine.dart -o long-chien-engine.js
//
// It sets `globalThis.longChienEngine` with one function per call. Every
// argument and result is a JSON string, so the boundary stays simple:
//
//   load(files)                → {status, body: {files, issues, meta}}
//   check(files, drafts)       → {status, body: {issues}}
//   save(files, name, file)    → {status, body: {file, text, issues} | {issues}}
//   simulate(files, request)   → {status, body: SimResult | {issues}}
//
// `files` maps a content file name (heroes, enemies, gear, stages, game) to
// its decoded JSON.
import 'dart:convert';
import 'dart:js_interop';

import 'package:battle_engine/battle_engine.dart';

@JS('longChienEngine')
external set _engine(JSObject value);

Map<String, Object?> _map(String json) =>
    (jsonDecode(json) as Map).cast<String, Object?>();

String _answer(ApiResult r) => jsonEncode({'status': r.status, 'body': r.body});

String _guard(ApiResult Function() call) {
  try {
    return _answer(call());
  } catch (e) {
    return jsonEncode({
      'status': 500,
      'body': {'error': '$e'},
    });
  }
}

extension type _Engine._(JSObject _) implements JSObject {
  external factory _Engine({
    JSFunction load,
    JSFunction check,
    JSFunction save,
    JSFunction simulate,
  });
}

void main() {
  _engine = _Engine(
    load: ((String files) => _guard(() => ContentCalls.load(_map(files)))).toJS,
    check: ((String files, String drafts) => _guard(
      () => ContentCalls.check(_map(files), _map(drafts)),
    )).toJS,
    save: ((String files, String name, String file) => _guard(
      () => ContentCalls.save(_map(files), name, jsonDecode(file)),
    )).toJS,
    simulate: ((String files, String request) => _guard(
      () => ContentCalls.simulate(_map(files), _map(request)),
    )).toJS,
  );
}
