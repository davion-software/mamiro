import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/l10n/l10n.dart';

void main() {
  test('relative labels use local dates across clock changes', () {
    final formats = Formats(
      lookupAppLocalizations(const Locale('en')),
      use24h: false,
    );
    for (final today in [DateTime(2026, 3, 9), DateTime(2026, 11, 2)]) {
      final yesterday = DateTime(today.year, today.month, today.day - 1, 23);
      expect(formats.relativeDay(yesterday, today), formats.l10n.yesterday);
      expect(formats.relativeDay(today, today), formats.l10n.today);
    }
  });
}
