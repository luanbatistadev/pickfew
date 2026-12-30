import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> _keys(String path) {
  final json = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return json.keys.where((key) => !key.startsWith('@')).toSet();
}

void main() {
  test('todos os idiomas tem as mesmas chaves do pt', () {
    final template = _keys('lib/l10n/app_pt.arb');
    for (final locale in ['en', 'es']) {
      expect(_keys('lib/l10n/app_$locale.arb'), template, reason: 'faltando em $locale');
    }
  });
}
