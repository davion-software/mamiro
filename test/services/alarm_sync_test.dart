import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mamiro/core/app_settings.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/snapshot.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/data/demo_cabinet.dart';
import 'package:mamiro/data/repository.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/services/alarm_sync.dart';

import '../support/fake_alarm_gateway.dart';

Future<MamiroRepository> _demoRepository() async {
  SharedPreferences.setMockInitialValues({});
  final database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final repository = MamiroRepository(database);
  expect(
    await repository.initialize(demo: demoCabinet()),
    isA<Ok<bool, StorageFailure>>(),
  );
  return repository;
}

Future<Snapshot> _read(MamiroRepository repository) async {
  return switch (await repository.readSnapshot()) {
    Ok(:final value) => value,
    Err(:final failure) => fail('Unexpected storage failure: ${failure.code}'),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(SharedPreferences.resetStatic);

  const slotKey = 'demo-lisinopril@2026-08-26T08:00';
  final now = DateTime(2026, 8, 26, 8, 3);

  test(
    'a recurring action weeks later updates only the current dose once',
    () async {
      final repository = await _demoRepository();
      final at = DateTime(2026, 10, 21, 20, 5);
      for (final actionAt in [
        at,
        at,
        DateTime(2026, 10, 22, 7),
        DateTime(2026, 10, 22, 22),
      ]) {
        await recordAlarmResponse(
          repository: repository,
          response: const AlarmResponse(
            slotKey: 'repeat:0:1200:demo-lisinopril',
            action: DoseAction.taken,
          ),
          now: actionAt,
          eventId: 'action-$actionAt',
        );
      }
      final snapshot = await _read(repository);
      expect(snapshot.events.single.scheduledAt, DateTime(2026, 10, 21, 20));
      expect(
        snapshot.medications
            .firstWhere((m) => m.id == 'demo-lisinopril')
            .quantity,
        19,
      );
    },
  );

  test('Take on an OS alarm logs the dose and counts the pill', () async {
    final repository = await _demoRepository();
    final before = (await _read(repository)).medications
        .firstWhere((medication) => medication.id == 'demo-lisinopril')
        .quantity;

    final result = await recordAlarmResponse(
      repository: repository,
      response: const AlarmResponse(slotKey: slotKey, action: DoseAction.taken),
      now: now,
      eventId: 'from-alarm',
    );

    expect(result, isA<Ok<void, StorageFailure>>());
    final snapshot = await _read(repository);
    final event = snapshot.events.single;
    expect(event.id, 'from-alarm');
    expect(event.action, DoseAction.taken);
    expect(event.scheduledAt, DateTime(2026, 8, 26, 8));
    final after = snapshot.medications
        .firstWhere((medication) => medication.id == 'demo-lisinopril')
        .quantity;
    expect(after, before == null ? null : before - 1);
  });

  test('Snooze on an OS alarm uses the configured snooze length', () async {
    final repository = await _demoRepository();
    expect(
      await repository.updateSettings(
        (settings) => settings.copyWith(snoozeMinutes: 15),
      ),
      isA<Ok<void, StorageFailure>>(),
    );

    await recordAlarmResponse(
      repository: repository,
      response: const AlarmResponse(
        slotKey: slotKey,
        action: DoseAction.snoozed,
      ),
      now: now,
      eventId: 'snooze',
    );

    final event = (await _read(repository)).events.single;
    expect(event.snoozeUntil, now.add(const Duration(minutes: 15)));
  });

  test('a repeated snooze is ignored until the next ring', () async {
    final repo = await _demoRepository();
    Future<void> snooze(String id, DateTime at) async {
      final result = await recordAlarmResponse(
        repository: repo,
        response: const AlarmResponse(
          slotKey: slotKey,
          action: DoseAction.snoozed,
        ),
        now: at,
        eventId: id,
      );
      expect(result, isA<Ok<void, StorageFailure>>());
    }

    await snooze('first', now);
    await snooze('duplicate', now.add(const Duration(milliseconds: 250)));
    final first = (await _read(repo)).events.single;
    expect(first.id, 'first');
    await snooze('next', first.snoozeUntil!);
    expect((await _read(repo)).events.map((event) => event.id), [
      'next',
      'first',
    ]);
  });

  test('body taps and unknown slots record nothing', () async {
    final repository = await _demoRepository();

    await recordAlarmResponse(
      repository: repository,
      response: const AlarmResponse(slotKey: slotKey),
      now: now,
      eventId: 'tap',
    );
    await recordAlarmResponse(
      repository: repository,
      response: const AlarmResponse(
        slotKey: 'deleted@2026-08-26T08:00',
        action: DoseAction.taken,
      ),
      now: now,
      eventId: 'ghost',
    );
    await recordAlarmResponse(
      repository: repository,
      response: const AlarmResponse(
        slotKey: 'test-alarm',
        action: DoseAction.taken,
      ),
      now: now,
      eventId: 'test',
    );

    expect((await _read(repository)).events, isEmpty);
  });

  test('syncing from storage hands the gateway the current plan', () async {
    final repository = await _demoRepository();
    await recordAlarmResponse(
      repository: repository,
      response: const AlarmResponse(
        slotKey: slotKey,
        action: DoseAction.snoozed,
      ),
      now: now,
      eventId: 'snooze',
    );
    final gateway = FakeAlarmGateway();

    final result = await syncAlarmsFromStorage(
      repository: repository,
      gateway: gateway,
      now: now,
    );

    expect(result, isA<Ok<void, StorageFailure>>());
    final (plan, settings) = gateway.applied.single;
    expect(settings.snoozeMinutes, AppSettings.defaults.snoozeMinutes);
    expect(plan.upcoming.first.slotKey, slotKey);
    expect(plan.upcoming.first.fireAt, DateTime(2026, 8, 26, 8, 13));
    expect(plan.ringingSlotKeys, {
      'demo-vitamin-d3@2026-08-26T08:00',
      'demo-omega-3@2026-08-26T08:00',
    });
  });
}
