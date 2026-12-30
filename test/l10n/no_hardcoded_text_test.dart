import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _roots = [
  'lib/screens',
  'lib/widgets',
  'lib/models',
  'lib/services',
];

const _allowedVisibleLiterals = {'iPhone', 'iPad', 'Google Play', 'App Store', 'PRO', 'Live Photo', 'LIVE', 'asset_id = ?'};

final _accent = RegExp(r'[À-ÿ]');
final _literal = RegExp(r"'((?:[^'\\\n]|\\.)*)'");
final _visibleContext = RegExp(
  r'(?:Text\(|SnackBar\(|label:|title:|subtitle:|body:|content:|tooltip:|hintText:|semanticLabel:|semanticsLabel:|itemLabel:|[?:])\s*(?:const\s+)?$',
);
final _interpolation = RegExp(r'\$\{[^}]*\}|\$\w+');
final _escape = RegExp(r'\\.');
final _letter = RegExp(r'[A-Za-zÀ-ÿ]');

String _withoutComments(String source) => source
    .split('\n')
    .map((line) {
      final index = line.indexOf('//');
      return index < 0 ? line : line.substring(0, index);
    })
    .join('\n');

Iterable<File> _files() sync* {
  for (final root in _roots) {
    if (FileSystemEntity.isDirectorySync(root)) {
      yield* Directory(root)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
    } else {
      yield File(root);
    }
  }
}

List<String> _violations() {
  final found = <String>[];
  for (final file in _files()) {
    final source = _withoutComments(
      file.readAsStringSync(),
    ).replaceAll(_interpolation, r'$x');
    for (final match in _literal.allMatches(source)) {
      final text = match.group(1)!;
      if (_allowedVisibleLiterals.contains(text)) continue;
      final before = source.substring(0, match.start);
      final context = before.length > 60
          ? before.substring(before.length - 60)
          : before;
      final hasLetters = text
          .replaceAll(_interpolation, '')
          .replaceAll(_escape, '')
          .contains(_letter);
      final visible = hasLetters && _visibleContext.hasMatch(context);
      if (!_accent.hasMatch(text) && !visible) continue;
      final line = '\n'.allMatches(before).length + 1;
      found.add('${file.path}:$line  $text');
    }
  }
  return found;
}

void main() {
  test('no visible Portuguese literals left', () {
    expect(_violations(), isEmpty);
  });
}
