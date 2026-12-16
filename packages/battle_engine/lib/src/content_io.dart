/// Reads and writes the content files on disk (command-line tools and the
/// admin server only; the game loads them as assets).
library;

import 'dart:convert';
import 'dart:io';

import 'codec.dart';

/// Finds `content/long_chien` by walking up from the current directory.
Directory findContentDir() {
  var dir = Directory.current.absolute;
  while (true) {
    final c = Directory('${dir.path}/content/long_chien');
    if (c.existsSync()) return c;
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError(
        'content/long_chien not found above ${Directory.current.path}',
      );
    }
    dir = parent;
  }
}

/// The decoded content files in [dir].
Map<String, Object?> readContentFiles(Directory dir) => {
  for (final name in contentFiles)
    if (File('${dir.path}/$name.json').existsSync())
      name: jsonDecode(File('${dir.path}/$name.json').readAsStringSync()),
};

GameData loadContent([Directory? dir]) =>
    GameData.fromJson(readContentFiles(dir ?? findContentDir()));
