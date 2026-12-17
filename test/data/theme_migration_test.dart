import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/onboarding_stage.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/data/demo_cabinet.dart';
import 'package:mamiro/core/snapshot.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/core/theme_choice.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/data/repository.dart';

Future<Snapshot> _read(MamiroRepository repository) async {
  return switch (await repository.readSnapshot()) {
    Ok(:final value) => value,
    Err(:final failure) => fail('Unexpected storage failure: ${failure.code}'),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a version 1 database gains the theme with the default', () async {
    final directory = await Directory.systemTemp.createTemp('mamiro-v1');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/mamiro.sqlite');

    // Build today's schema, then turn it back into version 1.
    final current = AppDatabase(NativeDatabase(file));
    expect(
      await MamiroRepository(current).initialize(demo: demoCabinet()),
      isA<Ok<bool, StorageFailure>>(),
    );
    await current.customStatement(
      'ALTER TABLE dose_events DROP COLUMN inventory_debited',
    );
    await current.customStatement('ALTER TABLE settings DROP COLUMN theme');
    await current.customStatement('DROP TABLE schedule_changes');
    await current.customStatement('PRAGMA user_version = 1');
    await current.close();

    final upgraded = AppDatabase(NativeDatabase(file));
    addTearDown(upgraded.close);
    final repository = MamiroRepository(upgraded);

    expect((await _read(repository)).settings.theme, ThemeChoice.nightApricot);
    final snapshot = await _read(repository);
    expect(snapshot.medications, isNotEmpty);
    expect(
      await repository.watchOnboarding().first,
      isA<Ok<OnboardingStage, StorageFailure>>().having(
        (r) => r.value,
        'stage',
        OnboardingStage.complete,
      ),
    );
  });

  test(
    'v2 keeps existing events, counts and preferences during upgrade',
    () async {
      final directory = await Directory.systemTemp.createTemp('mamiro-v2');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/mamiro.sqlite');
      final db = AppDatabase(NativeDatabase(file));
      final repo = MamiroRepository(db);
      final med = demoCabinet().first;
      final at = DateTime(2026, 8, 26, 8);
      expect(
        await repo.initialize(demo: [med], now: at),
        isA<Ok<bool, StorageFailure>>(),
      );
      expect(
        await repo.updateSettings(
          (prefs) => prefs.copyWith(theme: ThemeChoice.tealCoral),
        ),
        isA<Ok<void, StorageFailure>>(),
      );
      expect(
        await repo.recordDose(
          DoseEvent(
            id: 'v2-event',
            medicationId: med.id,
            medicationName: med.name,
            scheduledAt: at,
            at: at,
            action: DoseAction.taken,
          ),
          decrementQuantity: true,
        ),
        isA<Ok<void, StorageFailure>>(),
      );
      await db.customStatement(
        'ALTER TABLE dose_events DROP COLUMN inventory_debited',
      );
      await db.customStatement('DROP TABLE schedule_changes');
      await db.customStatement('PRAGMA user_version = 2');
      await db.close();

      final upgraded = AppDatabase(NativeDatabase(file));
      addTearDown(upgraded.close);
      final snapshot = await _read(MamiroRepository(upgraded));
      expect(snapshot.settings.theme, ThemeChoice.tealCoral);
      expect(snapshot.medications.single.quantity, med.quantity! - 1);
      expect(snapshot.events.single.id, 'v2-event');
      expect(
        (await upgraded.select(upgraded.doseEvents).getSingle())
            .inventoryDebited,
        isNull,
      );
    },
  );

  test('the chosen theme is saved and read back', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = MamiroRepository(database);
    expect(await repository.initialize(), isA<Ok<bool, StorageFailure>>());

    expect(
      await repository.updateSettings(
        (settings) => settings.copyWith(theme: ThemeChoice.tealCoral),
      ),
      isA<Ok<void, StorageFailure>>(),
    );

    expect((await _read(repository)).settings.theme, ThemeChoice.tealCoral);
  });

  test('unknown theme names fall back to the default', () {
    expect(ThemeChoice.byName('from-the-future'), ThemeChoice.nightApricot);
    for (final choice in ThemeChoice.values) {
      expect(ThemeChoice.byName(choice.name), choice);
    }
  });
}
