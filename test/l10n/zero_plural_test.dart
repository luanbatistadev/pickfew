import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pickfew/l10n/app_localizations_pt.dart';

void main() {
  test('pt zero counts never read as one', () {
    final pt = AppLocalizationsPt();
    final zeros = [
      pt.videosSelectionLabel(0, '0 B'),
      pt.selectedPhotosTitle(0),
      pt.deletedSnack(0),
      pt.printsDeleteButton(0, '0 B'),
      pt.groupSelectedCount(0),
      pt.keptFiles(0),
    ];
    for (final text in zeros) {
      expect(text.startsWith('1'), isFalse, reason: text);
      expect(text, isNot(contains(' 1 ')), reason: text);
    }
  });

  test('every =1 plural also has a =0 case', () {
    for (final locale in ['pt', 'en', 'es']) {
      final arb = File('lib/l10n/app_$locale.arb').readAsStringSync();
      expect(
        ', plural, =1{'.allMatches(arb),
        isEmpty,
        reason: 'plural sem =0 em $locale',
      );
    }
  });
}
