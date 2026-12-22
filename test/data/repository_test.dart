import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/onboarding_stage.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/snapshot.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/data/demo_cabinet.dart';
import 'package:mamiro/data/legacy_snapshot_codec.dart';
import 'package:mamiro/data/repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(SharedPreferences.resetStatic);

  test(
    'history recovers logged deletions but not old cabinet resets',
    () async {
      SharedPreferences.setMockInitialValues({});
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = MamiroRepository(db);
      final day = DateTime(2026, 8, 26);
      final meds = demoCabinet();
      expect(
        await repo.initialize(demo: meds, now: day),
        isA<Ok<bool, StorageFailure>>(),
      );
      final at = day.add(const Duration(hours: 8));
      expect(
        await repo.recordDose(
          DoseEvent(
            id: 'old',
            medicationId: meds.first.id,
            medicationName: meds.first.name,
            scheduledAt: at,
            at: at,
            action: DoseAction.taken,
          ),
          decrementQuantity: false,
        ),
        isA<Ok<void, StorageFailure>>(),
      );
      // Reproduce the previous database shape, without an archive boundary.
      await db.customStatement(
        'UPDATE medications SET is_deleted = 1, deleted_at_utc_ms = ?',
        [at.add(const Duration(hours: 4)).millisecondsSinceEpoch],
      );
      Future<List<String>> history() async {
        final result = await repo.watchMedications(historySince: day).first;
        return switch (result) {
          Ok(:final value) => value.map((m) => m.id).toList(),
          Err(:final failure) => fail(failure.code),
        };
      }

      expect(await history(), [meds.first.id]);
      final tomorrow = day.add(const Duration(days: 1));
      expect(
        await repo.upsertMedication(meds.last, tomorrow),
        isA<Ok<void, StorageFailure>>(),
      );
      expect(
        await repo.softDeleteMedication(
          meds.last.id,
          tomorrow.add(const Duration(hours: 23)),
        ),
        isA<Ok<void, StorageFailure>>(),
      );
      expect(await history(), unorderedEquals([meds.first.id, meds.last.id]));
      expect(
        await repo.watchMedications().first,
        isA<Ok<List<Medication>, StorageFailure>>().having(
          (r) => r.value,
          'active cabinet',
          isEmpty,
        ),
      );
      expect(await repo.clearAll(), isA<Ok<void, StorageFailure>>());
      expect(await history(), isEmpty);
    },
  );

  group('retirement and reset', () {
    late AppDatabase db;
    late MamiroRepository repo;
    final medication = demoCabinet().first;
    final at = DateTime(2026, 8, 26, 8);

    final slot = DoseSlot(
      medication: medication,
      scheduledAt: at,
      status: SlotStatus.due,
    );

    DoseEvent event(String id, {DoseAction action = DoseAction.taken}) {
      return DoseEvent(
        id: id,
        medicationId: medication.id,
        medicationName: medication.name,
        scheduledAt: at,
        at: at,
        action: action,
      );
    }

    Future<int> count(String table) async {
      final row = await db
          .customSelect('SELECT COUNT(*) AS n FROM $table')
          .getSingle();
      return row.read<int>('n');
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = AppDatabase(NativeDatabase.memory());
      repo = MamiroRepository(db);
      expect(
        await repo.initialize(demo: [medication], now: DateTime(2026, 8, 25)),
        isA<Ok<bool, StorageFailure>>(),
      );
    });

    tearDown(() => db.close());

    test(
      'a deleted medication keeps its log but accepts no new doses',
      () async {
        expect(
          await repo.recordDose(event('before'), decrementQuantity: true),
          isA<Ok<void, StorageFailure>>(),
        );
        final deletedAt = DateTime(2026, 8, 26, 12);
        expect(
          await repo.softDeleteMedication(medication.id, deletedAt),
          isA<Ok<void, StorageFailure>>(),
        );
        // A repeated delete must not move the frozen boundary.
        expect(
          await repo.softDeleteMedication(
            medication.id,
            deletedAt.add(const Duration(days: 1)),
          ),
          isA<Ok<void, StorageFailure>>(),
        );
        // A stale alarm action arrives after the deletion.
        expect(
          await repo.recordDose(
            event('after').copyWithScheduled(at.add(const Duration(hours: 12))),
            decrementQuantity: true,
          ),
          isA<Ok<void, StorageFailure>>(),
        );

        expect(
          await repo.undoSlots(slots: [slot], now: deletedAt),
          isA<Ok<void, StorageFailure>>(),
        );
        final snapshot = switch (await repo.readSnapshot()) {
          Ok(:final value) => value,
          Err(:final failure) => throw TestFailure(failure.code),
        };
        expect(snapshot.medications, isEmpty);
        expect(snapshot.events.map((e) => e.id), ['before']);
        final history = switch (await repo
            .watchMedications(historySince: DateTime(2026, 8))
            .first) {
          Ok(:final value) => value,
          Err(:final failure) => throw TestFailure(failure.code),
        };
        expect(history.single.retiredAt, deletedAt);
        expect(history.single.quantity, (medication.quantity ?? 0) - 1);
      },
    );

    for (final stock in [0, 4]) {
      test(
        'undo restores only a pill actually deducted (stock $stock)',
        () async {
          expect(
            await repo.upsertMedication(
              medication.copyWith(quantity: stock),
              at,
            ),
            isA<Ok<void, StorageFailure>>(),
          );
          expect(
            await repo.recordDose(
              event('taken'),
              decrementQuantity: stock == 0,
            ),
            isA<Ok<void, StorageFailure>>(),
          );
          expect(
            await repo.undoSlots(slots: [slot], now: at),
            isA<Ok<void, StorageFailure>>(),
          );
          expect((await db.select(db.medications).getSingle()).quantity, stock);
          expect(await count('dose_events'), 0);
        },
      );
    }

    test(
      'a stale editor cannot recreate a deleted or wiped medication',
      () async {
        final original = switch (await repo.readSnapshot()) {
          Ok(:final value) => value.medications.single,
          Err(:final failure) => fail(failure.code),
        };
        final edit = original.copyWith(name: 'Old form');
        expect(
          await repo.softDeleteMedication(original.id, at),
          isA<Ok<void, StorageFailure>>(),
        );
        expect(
          await repo.upsertMedication(edit, at),
          isA<Err<void, StorageFailure>>(),
        );
        expect(await repo.clearAll(), isA<Ok<void, StorageFailure>>());
        expect(
          await repo.upsertMedication(edit, at),
          isA<Err<void, StorageFailure>>(),
        );
        expect(await count('medications'), 0);
      },
    );

    test('an error on the second undo rolls back the whole group', () async {
      final secondTime = at.add(const Duration(hours: 2));
      final second = DoseSlot(
        medication: medication,
        scheduledAt: secondTime,
        status: SlotStatus.due,
      );
      expect(
        await repo.recordTakenGroup([
          event('first'),
          event('second').copyWithScheduled(secondTime),
        ]),
        isA<Ok<void, StorageFailure>>(),
      );
      await db.customStatement(
        "CREATE TRIGGER reject_second BEFORE DELETE ON dose_events WHEN OLD.id = 'second' "
        "BEGIN SELECT RAISE(ABORT, 'cannot undo'); END",
      );
      expect(
        await repo.undoSlots(slots: [slot, second], now: secondTime),
        isA<Err<void, StorageFailure>>(),
      );
      expect(await count('dose_events'), 2);
      expect(
        (await db.select(db.medications).getSingle()).quantity,
        medication.quantity! - 2,
      );
    });

    test('clear all removes every medication row for good', () async {
      expect(
        await repo.recordDose(event('before'), decrementQuantity: false),
        isA<Ok<void, StorageFailure>>(),
      );
      expect(
        await repo.softDeleteMedication(medication.id, DateTime(2026, 8, 26)),
        isA<Ok<void, StorageFailure>>(),
      );
      expect(await repo.clearAll(), isA<Ok<void, StorageFailure>>());
      // A write still in flight from an alarm cannot revive the cabinet.
      expect(
        await repo.recordDose(event('late'), decrementQuantity: true),
        isA<Ok<void, StorageFailure>>(),
      );

      for (final table in [
        'medications',
        'medication_times',
        'medication_days',
        'dose_events',
      ]) {
        expect(await count(table), 0, reason: table);
      }
      expect(
        await repo.watchMedications(historySince: DateTime(2026)).first,
        isA<Ok<List<Medication>, StorageFailure>>().having(
          (r) => r.value,
          'history',
          isEmpty,
        ),
      );
    });

    test('group records only decrement stock for taken doses', () async {
      final skipped = event('skip', action: DoseAction.skipped);
      final taken = event('take')
          .copyWithScheduled(at.add(const Duration(hours: 1)));
      expect(
        await repo.recordTakenGroup([skipped, taken]),
        isA<Ok<void, StorageFailure>>(),
      );
      final snapshot = switch (await repo.readSnapshot()) {
        Ok(:final value) => value,
        Err(:final failure) => throw TestFailure(failure.code),
      };
      expect(snapshot.events, hasLength(2));
      expect(
        snapshot.medications.single.quantity,
        (medication.quantity ?? 0) - 1,
      );
    });

    test('duplicate imported resolutions do not break recording', () async {
      for (final id in ['a', 'b']) {
        await db.customStatement(
          'INSERT INTO dose_events (id, medication_id, medication_name, '
          'scheduled_at_utc_ms, occurred_at_utc_ms, action) '
          "VALUES (?, ?, ?, ?, ?, 'taken')",
          [
            id,
            medication.id,
            medication.name,
            at.toUtc().millisecondsSinceEpoch,
            at.toUtc().millisecondsSinceEpoch,
          ],
        );
      }
      expect(
        await repo.recordDose(event('again'), decrementQuantity: true),
        isA<Ok<void, StorageFailure>>(),
      );
      expect(await count('dose_events'), 2);
    });
  });

  test('fresh database starts empty and offers onboarding', () async {
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = MamiroRepository(database);

    expect(await repository.initialize(), isA<Ok<bool, StorageFailure>>());
    final result = await repository.readSnapshot();

    switch (result) {
      case Ok(:final value):
        expect(value.medications, isEmpty);
        expect(
          await repository.watchOnboarding().first,
          isA<Ok<OnboardingStage, StorageFailure>>().having(
            (r) => r.value,
            'stage',
            OnboardingStage.welcome,
          ),
        );
      case Err(:final failure):
        fail('Unexpected storage failure: ${failure.code}');
    }
  });

  test(
    'recording a taken dose decrements quantity and persists history',
    () async {
      SharedPreferences.setMockInitialValues({});
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = MamiroRepository(database);
      expect(
        await repository.initialize(demo: demoCabinet()),
        isA<Ok<bool, StorageFailure>>(),
      );
      final initial = await repository.readSnapshot();
      final snapshot = switch (initial) {
        Ok(:final value) => value,
        Err(:final failure) => throw TestFailure(failure.code),
      };
      final medication = snapshot.medications.first;
      final scheduledAt = DateTime(2026, 8, 26, 8);

      final result = await repository.recordDose(
        DoseEvent(
          id: 'event-1',
          medicationId: medication.id,
          medicationName: medication.name,
          scheduledAt: scheduledAt,
          at: scheduledAt.add(const Duration(minutes: 5)),
          action: DoseAction.taken,
        ),
        decrementQuantity: true,
      );

      expect(result, isA<Ok<void, StorageFailure>>());
      final updated = await repository.readSnapshot();
      switch (updated) {
        case Ok(:final value):
          expect(value.events.single.action, DoseAction.taken);
          expect(value.medications.first.quantity, 7);
        case Err(:final failure):
          fail('Unexpected storage failure: ${failure.code}');
      }
    },
  );

  test(
    'legacy snapshot migrates once and clears its key after commit',
    () async {
      final legacy = Snapshot.empty.copyWith(medications: [demoMedication]);
      SharedPreferences.setMockInitialValues({
        MamiroRepository.legacySnapshotKey: jsonEncode(
          encodeLegacySnapshot(legacy),
        ),
      });
      final preferences = await SharedPreferences.getInstance();
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = MamiroRepository(
        database,
        legacyPreferences: preferences,
      );

      expect(
        await repository.initialize(),
        isA<Ok<bool, StorageFailure>>().having(
          (r) => r.value,
          'first launch',
          false,
        ),
      );
      final migrated = await repository.readSnapshot();
      expect(
        await repository.watchOnboarding().first,
        isA<Ok<OnboardingStage, StorageFailure>>().having(
          (r) => r.value,
          'stage',
          OnboardingStage.complete,
        ),
      );

      switch (migrated) {
        case Ok(:final value):
          expect(value.medications.single.name, 'Migrated medicine');
        case Err(:final failure):
          fail('Unexpected storage failure: ${failure.code}');
      }
      expect(preferences.getString(MamiroRepository.legacySnapshotKey), isNull);
    },
  );

  test('database enforces medication time range', () async {
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = MamiroRepository(database);
    expect(
      await repository.initialize(demo: demoCabinet()),
      isA<Ok<bool, StorageFailure>>(),
    );

    expect(
      () => database.customStatement(
        'INSERT INTO medication_times (medication_id, minutes) '
        "VALUES ('demo-vitamin-d3', 1440)",
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('updateSettings persists the singleton settings row', () async {
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = MamiroRepository(database);
    expect(await repository.initialize(), isA<Ok<bool, StorageFailure>>());

    expect(
      await repository.updateSettings(
        (settings) => settings.copyWith(sound: false),
      ),
      isA<Ok<void, StorageFailure>>(),
    );
    switch (await repository.readSnapshot()) {
      case Ok(:final value):
        expect(value.settings.sound, isFalse);
      case Err(:final failure):
        fail('Unexpected storage failure: ${failure.code}');
    }
  });

  test('dose event watch ignores events older than the window', () async {
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = MamiroRepository(database);
    expect(
      await repository.initialize(demo: demoCabinet()),
      isA<Ok<bool, StorageFailure>>(),
    );
    final snapshot = switch (await repository.readSnapshot()) {
      Ok(:final value) => value,
      Err(:final failure) => throw TestFailure(failure.code),
    };
    final medication = snapshot.medications.first;
    expect(
      await repository.recordDose(
        DoseEvent(
          id: 'old-event',
          medicationId: medication.id,
          medicationName: medication.name,
          scheduledAt: DateTime(2024, 1, 1, 8),
          at: DateTime(2024, 1, 1, 8, 5),
          action: DoseAction.taken,
        ),
        decrementQuantity: false,
      ),
      isA<Ok<void, StorageFailure>>(),
    );
    expect(
      await repository.recordDose(
        DoseEvent(
          id: 'recent-event',
          medicationId: medication.id,
          medicationName: medication.name,
          scheduledAt: DateTime(2026, 8, 26, 8),
          at: DateTime(2026, 8, 26, 8, 5),
          action: DoseAction.skipped,
        ),
        decrementQuantity: false,
      ),
      isA<Ok<void, StorageFailure>>(),
    );

    final result = await repository.watchDoseEventsSince(DateTime(2026)).first;
    switch (result) {
      case Ok(:final value):
        expect(value.map((event) => event.id), ['recent-event']);
      case Err(:final failure):
        fail('Unexpected storage failure: ${failure.code}');
    }
  });
}

const demoMedication = Medication(
  id: 'legacy-medication',
  name: 'Migrated medicine',
  dosage: '5 mg',
  notes: '',
  shape: PillShape.tablet,
  color: PillColor.sage,
  timesMinutes: [480],
  daysOfWeek: [],
);

extension on DoseEvent {
  DoseEvent copyWithScheduled(DateTime scheduledAt) {
    return DoseEvent(
      id: id,
      medicationId: medicationId,
      medicationName: medicationName,
      scheduledAt: scheduledAt,
      at: scheduledAt,
      action: action,
      snoozeUntil: snoozeUntil,
    );
  }
}
