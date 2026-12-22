import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/features/medications/presentation/medications_notifier.dart';

void main() {
  const sample = Medication.sample();
  final first = sample.copyWith(
    name: 'Ácido fólico',
    quantity: 2,
    refillThreshold: 2,
  );
  final last = sample.copyWith(name: 'Zinc', quantity: 0, refillThreshold: 1);
  final other = sample.copyWith(name: 'Calcio', clearQuantity: true);

  test('search matches accents and case without changing the source order', () {
    final state = MedicationsState(items: [last, first, other]);
    final matches = state.cabinet('  ACIDO  ', descending: false);
    expect(matches.low, [first]);
    expect(matches.other, isEmpty);
    expect(state.cabinet('', descending: false).low, [first, last]);
    expect(state.cabinet('', descending: true).low, [last, first]);
    expect(state.cabinet('', descending: true).other, [other]);
    expect(state.items, [last, first, other]);
  });

  test('no refill status is claimed when stock tracking is off', () {
    final state = MedicationsState(items: [other]);
    expect(state.hasRefillAlerts, isFalse);
    expect(state.cabinet('', descending: false).low, isEmpty);
  });

  test(
    'cabinet tie-breaks matching normalized names deterministically by id',
    () {
      const a = Medication(
        id: 'a',
        name: 'Ácido',
        dosage: '5 mg',
        notes: '',
        shape: PillShape.capsule,
        color: PillColor.sage,
        timesMinutes: [480],
        daysOfWeek: [],
      );
      const b = Medication(
        id: 'b',
        name: 'Acido',
        dosage: '10 mg',
        notes: '',
        shape: PillShape.capsule,
        color: PillColor.sage,
        timesMinutes: [480],
        daysOfWeek: [],
      );
      const state = MedicationsState(items: [b, a]);
      expect(state.cabinet('', descending: false).other, [a, b]);
      expect(state.cabinet('', descending: true).other, [a, b]);
    },
  );

  test('copyWith clears actionFailure when omitted', () {
    final withFailure = MedicationsState(
      items: [other],
      actionFailure: const StorageUnavailable(),
    );
    expect(withFailure.actionFailure, isA<StorageUnavailable>());
    expect(withFailure.copyWith().actionFailure, isNull);
    expect(withFailure.copyWith().items, [other]);
  });
}
