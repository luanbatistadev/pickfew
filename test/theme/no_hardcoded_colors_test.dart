import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no screen or widget uses raw colors', () {
    final raw = RegExp(r'Color\(0x|0xFF6C5CE7|0xFF0f0f1a');
    final offenders = <String>[];
    for (final dir in ['lib/screens', 'lib/widgets']) {
      for (final file in Directory(dir).listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        if (raw.hasMatch(file.readAsStringSync())) offenders.add(file.path);
      }
    }
    expect(offenders, isEmpty);
  });
}
