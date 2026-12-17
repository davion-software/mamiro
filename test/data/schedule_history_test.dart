import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mamiro/core/alarm_plan.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/schedule.dart';
import 'package:mamiro/core/snapshot.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/data/repository.dart';
import 'package:mamiro/features/history/presentation/history_notifier.dart';

T _ok<T>(Result<T, StorageFailure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => fail(failure.code),
};

Future<Snapshot> _read(MamiroRepository repo) =>
    repo.readSnapshot().then(_ok<Snapshot>);

Future<HistoryState> _history(MamiroRepository repo, DateTime now) async {
  final meds = _ok(
    await repo
        .watchMedications(historySince: now.subtract(doseEventLookback))
        .first,
  );
  return HistoryState.fromCabinet(
    medications: meds,
    events: (await _read(repo)).events,
    now: now,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final monday = DateTime(2026, 8, 24);
  const med = Medication.sample();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<MamiroRepository> cabinet(AppDatabase db) async {
    final repo = MamiroRepository(db);
    _ok(await repo.initialize(demo: [med], now: monday));
    return repo;
  }

  test(
    'reset removes private test text from the database and its idle WAL',
    () async {
      final dir = await Directory.systemTemp.createTemp('mamiro-reset-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/mamiro.sqlite');
      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      const sentinel = 'private-test-marker-0456';
      final repo = await cabinet(db);
      _ok(await repo.upsertMedication(med.copyWith(notes: sentinel), monday));
      final exists = await db.customSelect('PRAGMA secure_delete').getSingle();
      expect(exists.read<int>('secure_delete'), 1);
      _ok(await repo.flush());
      expect(latin1.decode(await file.readAsBytes()), contains(sentinel));
      _ok(await repo.clearAll());
      for (final suffix in ['', '-wal', '-shm']) {
        final part = File('${file.path}$suffix');
        if (!part.existsSync()) continue;
        expect(
          latin1.decode(await part.readAsBytes()),
          isNot(contains(sentinel)),
          reason: suffix,
        );
      }
      expect(
        (await db.customSelect('PRAGMA integrity_check').getSingle())
            .data
            .values
            .single,
        'ok',
      );
    },
  );

  test(
    'weekdays, times, adherence and recorded names survive multiple edits',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = await cabinet(db);
      final first = DateTime(2026, 8, 24, 8);
      _ok(
        await repo.recordSlot(
          slot: _slot(med, first),
          action: DoseAction.taken,
          eventId: 'taken',
          now: first,
          snoozeMinutes: 10,
        ),
      );
      final wed = DateTime(2026, 8, 26, 12);
      final edit = med.copyWith(
        name: 'New name',
        timesMinutes: [420, 1200],
        daysOfWeek: [DateTime.wednesday, DateTime.thursday],
      );
      _ok(await repo.upsertMedication(edit, wed));
      final day = (await _history(repo, wed)).days.last;
      expect(day.slots.map((s) => s.scheduledAt.hour), [8, 20]);
      expect(day.slots.map((s) => s.status), [
        SlotStatus.missed,
        SlotStatus.later,
      ]);
      final next = planAlarms(
        medications: (await _read(repo)).medications,
        events: const [],
        now: wed,
      );
      expect(next.upcoming.first.fireAt, DateTime(2026, 8, 26, 20));
      final evening = DateTime(2026, 8, 26, 20);
      _ok(
        await repo.recordSlot(
          slot: _slot(edit, evening),
          action: DoseAction.skipped,
          eventId: 'skipped',
          now: evening,
          snoozeMinutes: 10,
        ),
      );
      _ok(
        await repo.upsertMedication(
          med.copyWith(name: 'Final'),
          DateTime(2026, 8, 27, 15),
        ),
      );
      final result = await _history(repo, DateTime(2026, 8, 28, 12));
      final rows = result.days.expand((d) => d.slots).toList();
      expect(rows.map((s) => (s.scheduledAt.day, s.scheduledAt.hour)), [
        (24, 8),
        (25, 8),
        (26, 8),
        (26, 20),
        (27, 7),
        (28, 8),
      ]);
      expect(rows.first.medication.name, med.name);
      expect(rows[3].medication.name, 'New name');
      expect(result.adherence.taken, 1);
      expect(result.adherence.skipped, 1);
      expect(result.adherence.missed, 4);
    },
  );

  test('an edit cancels open doses, preserves closed ones and leaves unchanged doses due', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = await cabinet(db);
    _ok(
      await repo.upsertMedication(
        med.copyWith(timesMinutes: [480, 540, 570]),
        monday,
      ),
    );
    final now = DateTime(2026, 8, 24, 10);
    _ok(
      await repo.upsertMedication(med.copyWith(timesMinutes: [570, 720]), now),
    );
    final snap = await _read(repo);
    expect(
      slotsForDay(
        medications: snap.medications,
        events: const [],
        day: now,
        now: now,
      ).map((s) => s.status),
      [SlotStatus.missed, SlotStatus.due, SlotStatus.later],
    );
    final later = await _history(repo, DateTime(2026, 8, 24, 15));
    expect(
      later.days.last.slots.map(
        (s) => s.scheduledAt.minute + s.scheduledAt.hour * 60,
      ),
      [480, 570, 720],
    );
    _ok(await repo.softDeleteMedication(med.id, DateTime(2026, 8, 24, 16)));
    expect((await _read(repo)).medications, isEmpty);
    expect(
      (await _history(repo, DateTime(2026, 8, 25, 17))).adherence.missed,
      3,
    );
  });

  test('a weekday-only edit does not rewrite the previous streak', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = await cabinet(db);
    for (final day in [24, 25]) {
      final at = DateTime(2026, 8, day, 8);
      _ok(
        await repo.recordSlot(
          slot: _slot(med, at),
          action: DoseAction.taken,
          now: at,
          eventId: 'dose-$day',
          snoozeMinutes: 10,
        ),
      );
    }
    _ok(
      await repo.upsertMedication(
        med.copyWith(daysOfWeek: [DateTime.friday]),
        DateTime(2026, 8, 26, 7),
      ),
    );
    final history = await _history(repo, DateTime(2026, 8, 27, 11));
    expect(history.streak, 2);
    expect(history.adherence.missed, 0);
    expect(history.days.last.slots, isEmpty);
  });

  test('metadata edits do not create revisions, failed edits roll back and a reset wipes them', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = await cabinet(db);
    final now = DateTime(2026, 8, 26, 12);
    _ok(
      await repo.upsertMedication(
        med.copyWith(notes: 'Test', daysOfWeek: [1, 2, 3, 4, 5, 6, 7]),
        now,
      ),
    );
    expect(await db.select(db.scheduleChanges).get(), isEmpty);
    expect(
      await repo.upsertMedication(med.copyWith(timesMinutes: [500, 500]), now),
      isA<Err<void, StorageFailure>>(),
    );
    expect(await db.select(db.scheduleChanges).get(), isEmpty);
    expect((await _read(repo)).medications.single.timesMinutes, [480]);
    _ok(await repo.upsertMedication(med.copyWith(timesMinutes: [600]), now));
    expect(await db.select(db.scheduleChanges).get(), hasLength(2));
    _ok(await repo.clearAll());
    expect(await db.select(db.scheduleChanges).get(), isEmpty);
    expect((await _read(repo)).medications, isEmpty);
  });

  test('v3 upgrade preserves logged times missing from the current schedule across reopen', () async {
    final dir = await Directory.systemTemp.createTemp('mamiro-v3-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/mamiro.sqlite');
    final db = AppDatabase(NativeDatabase(file));
    final repo = await cabinet(db);
    final at = DateTime(2026, 8, 24, 11);
    _ok(
      await repo.recordSlot(
        slot: _slot(med, at),
        action: DoseAction.taken,
        now: at,
        eventId: 'old',
        snoozeMinutes: 10,
      ),
    );
    await db.customStatement('DROP TABLE schedule_changes');
    await db.customStatement('PRAGMA user_version = 3');
    await db.close();

    final upgraded = AppDatabase(NativeDatabase(file));
    final after = MamiroRepository(upgraded);
    expect((await _read(after)).events.single.id, 'old');
    _ok(
      await after.upsertMedication(
        med.copyWith(timesMinutes: [1200]),
        DateTime(2026, 8, 25, 15),
      ),
    );
    await upgraded.close();

    final reopened = AppDatabase(NativeDatabase(file));
    addTearDown(reopened.close);
    final history = await _history(
      MamiroRepository(reopened),
      DateTime(2026, 8, 25, 21),
    );
    expect(
      history.days
          .expand((d) => d.slots)
          .map((s) => (s.scheduledAt.hour, s.status)),
      [
        (8, SlotStatus.missed),
        (11, SlotStatus.taken),
        (8, SlotStatus.missed),
        (20, SlotStatus.due),
      ],
    );
    expect(
      await reopened.customSelect('PRAGMA foreign_key_check').get(),
      isEmpty,
    );
  });

  test(
    'reopening after interrupted import removes only the obsolete preference',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = await cabinet(db);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        MamiroRepository.legacySnapshotKey,
        jsonEncode({'notes': 'private'}),
      );
      await prefs.setString('unrelated', 'keep');
      expect(_ok(await repo.initialize()), isFalse);
      expect(prefs.containsKey(MamiroRepository.legacySnapshotKey), isFalse);
      expect(prefs.getString('unrelated'), 'keep');
      expect((await _read(repo)).medications.single.id, med.id);
    },
  );
}

DoseSlot _slot(Medication med, DateTime at) =>
    DoseSlot(medication: med, scheduledAt: at, status: SlotStatus.due);
