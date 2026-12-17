import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:meta/meta.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/app_settings.dart';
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
import 'package:mamiro/data/row_mapping.dart';

final class MamiroRepository {
  MamiroRepository(this._database, {SharedPreferences? legacyPreferences}) {
    _legacyPreferences = legacyPreferences;
  }

  static const legacySnapshotKey = 'mamiro.snapshot.v1';
  static const _archiveStartKey = 'history.archive_from_utc_ms';
  static const _initializedKey = 'database.initialized';
  static const _onboardingKey = 'onboarding.stage';
  static const _permissionPrimerKey = 'onboarding.permission_primer_shown';

  final AppDatabase _database;
  SharedPreferences? _legacyPreferences;

  Stream<Result<List<Medication>, StorageFailure>> watchMedications({
    DateTime? historySince,
  }) {
    return _watch(
      readsFrom: {
        _database.medications,
        _database.medicationTimes,
        _database.medicationDays,
        _database.scheduleChanges,
        if (historySince != null) _database.doseEvents,
      },
      load: () => _loadMedications(historySince: historySince),
      triggerSql: 'SELECT 1 AS medications_watch',
      sqliteOp: 'medications.watch.sqlite',
      formatOp: 'medications.watch.format',
    );
  }

  Stream<Result<List<DoseEvent>, StorageFailure>> watchDoseEventsSince(
    DateTime from,
  ) async* {
    final fromUtcMs = utcMs(DateTime(from.year, from.month, from.day));
    try {
      final query = _database.select(_database.doseEvents)
        ..where(
          (row) =>
              row.scheduledAtUtcMs.isBiggerOrEqualValue(fromUtcMs) |
              row.occurredAtUtcMs.isBiggerOrEqualValue(fromUtcMs),
        )
        ..orderBy([(row) => OrderingTerm.desc(row.occurredAtUtcMs)]);
      await for (final rows in query.watch()) {
        yield Ok([for (final row in rows) doseEventFromRow(row)]);
      }
    } on SqliteException catch (error, stack) {
      logUnexpected('mamiro.storage', 'events.watch.sqlite', error, stack);
      yield const Err(StorageUnavailable());
    } on FormatException catch (error, stack) {
      logUnexpected('mamiro.storage', 'events.watch.format', error, stack);
      yield const Err(StorageCorrupt());
    }
  }

  Stream<Result<AppSettings, StorageFailure>> watchSettings() {
    return _watch(
      readsFrom: {_database.settings},
      load: _loadSettings,
      triggerSql: 'SELECT 1 AS settings_watch',
      sqliteOp: 'settings.watch.sqlite',
      formatOp: 'settings.watch.format',
    );
  }

  @useResult
  Future<Result<Snapshot, StorageFailure>> readSnapshot() async {
    try {
      return Ok(
        Snapshot(
          initialized: true,
          medications: await _loadMedications(),
          events: await _loadEvents(),
          settings: await _loadSettings(),
        ),
      );
    } on SqliteException catch (error, stack) {
      logUnexpected('mamiro.storage', 'snapshot.read.sqlite', error, stack);
      return const Err(StorageUnavailable());
    } on FormatException catch (error, stack) {
      logUnexpected('mamiro.storage', 'snapshot.read.format', error, stack);
      return const Err(StorageCorrupt());
    }
  }

  /// Start empty unless importing a cabinet or explicitly seeding fixtures.
  /// Returns true only when this call created a brand-new user cabinet.
  @useResult
  Future<Result<bool, StorageFailure>> initialize({
    DateTime? now,
    List<Medication>? demo,
  }) async {
    final initialized = await _isInitialized();
    switch (initialized) {
      case Err(:final failure):
        return Err(failure);
      case Ok(value: true):
        // An interruption between the import commit and cleanup must not
        // leave an extra copy of the cabinet in preferences indefinitely.
        final cleanup = await _removeLegacySnapshot();
        if (cleanup case Err(:final failure)) return Err(failure);
        return const Ok(false);
      case Ok(value: false):
        break;
    }
    final legacy = await _readLegacySnapshot();
    switch (legacy) {
      case Err(:final failure):
        return Err(failure);
      case Ok(:final value):
        final firstLaunch = value == null && demo == null;
        final result = await _write('initialize', () async {
          final snapshot =
              value ??
              Snapshot(
                initialized: true,
                medications: demo ?? const [],
                events: const [],
                settings: AppSettings.defaults,
              );
          await _database.transaction(() async {
            if (firstLaunch) {
              await _database
                  .into(_database.metadata)
                  .insert(
                    MetadataCompanion.insert(
                      key: _onboardingKey,
                      value: OnboardingStage.welcome.name,
                    ),
                  );
            }
            await _importSnapshot(
              snapshot,
              seededAt: value == null ? now : null,
            );
            await _database
                .into(_database.metadata)
                .insert(
                  MetadataCompanion.insert(key: _initializedKey, value: '1'),
                );
          });
        });
        if (result case Err(:final failure)) return Err(failure);
        if (value != null) {
          final cleanup = await _removeLegacySnapshot();
          if (cleanup case Err(:final failure)) return Err(failure);
        }
        return Ok(firstLaunch);
    }
  }

  @useResult
  Future<Result<void, StorageFailure>> upsertMedication(
    Medication medication,
    DateTime now, {
    bool preserveQuantity = false,
  }) async {
    // An editor opened before a deletion or reset must never recreate its row.
    var stale = false;
    final result = await _write('medication.upsert', () {
      return _database.transaction(() async {
        final existing = await _medicationById(medication.id);
        final start = medication.startsOn;
        if (start != null &&
            (existing == null ||
                existing.isDeleted ||
                existing.createdAtUtcMs != utcMs(start))) {
          stale = true;
          return;
        }
        // A restock or a dose may have changed the count during editing.
        final saved = preserveQuantity && existing?.quantity != null
            ? medication.copyWith(quantity: existing?.quantity)
            : medication;
        await _writeMedication(saved, now, existing: existing);
      });
    });
    return stale ? Err(StorageNotFound(medication.id)) : result;
  }

  @useResult
  Future<Result<void, StorageFailure>> softDeleteMedication(
    String id,
    DateTime now,
  ) {
    return _write('medication.delete', () {
      return _database.transaction(() async {
        // Earlier versions also soft-deleted the cabinet on a full reset.
        // Only infer unlogged misses from archives known to survive a reset.
        await _database
            .into(_database.metadata)
            .insert(
              MetadataCompanion.insert(
                key: _archiveStartKey,
                value: utcMs(now).toString(),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        // A repeated delete must not move the boundary history freezes at.
        await (_database.update(_database.medications)
              ..where((row) => row.id.equals(id) & row.isDeleted.equals(false)))
            .write(
              MedicationsCompanion(
                isDeleted: const Value(true),
                deletedAtUtcMs: Value(utcMs(now)),
                updatedAtUtcMs: Value(utcMs(now)),
              ),
            );
      });
    });
  }

  @useResult
  Future<Result<void, StorageFailure>> recordSlot({
    required DoseSlot slot,
    required DoseAction action,
    required DateTime now,
    required String eventId,
    int snoozeMinutes = 0,
  }) {
    return recordDose(
      slot.toEvent(
        id: eventId,
        at: now,
        action: action,
        snoozeMinutes: snoozeMinutes,
      ),
      decrementQuantity: action == DoseAction.taken,
    );
  }

  @useResult
  Future<Result<void, StorageFailure>> recordDose(
    DoseEvent event, {
    required bool decrementQuantity,
  }) {
    return _write(
      'dose.record',
      () => _database.transaction(
        () => _recordDose(event, decrementQuantity: decrementQuantity),
      ),
    );
  }

  /// The reviewed alarm group and its stock changes commit together.
  @useResult
  Future<Result<void, StorageFailure>> recordTakenGroup(
    List<DoseEvent> events,
  ) {
    return _write(
      'dose.group',
      () => _database.transaction(() async {
        for (final event in events) {
          await _recordDose(
            event,
            decrementQuantity: event.action == DoseAction.taken,
          );
        }
      }),
    );
  }

  Future<void> _recordDose(
    DoseEvent event, {
    required bool decrementQuantity,
  }) async {
    final medication = await _medicationById(event.medicationId);
    // A stale alarm or screen must not log doses for a deleted or wiped
    // medication: its history stays frozen at the moment it was removed.
    if (medication == null || medication.isDeleted) return;
    final blocked =
        await (_database.select(_database.doseEvents)
              ..where((row) {
                var conflict = row.action.isIn(const ['taken', 'skipped']);
                // Launch and background callbacks can carry the same snooze.
                if (event.action == DoseAction.snoozed) {
                  conflict =
                      conflict |
                      row.snoozeUntilUtcMs.isBiggerThanValue(utcMs(event.at));
                }
                return row.medicationId.equals(event.medicationId) &
                    row.scheduledAtUtcMs.equals(utcMs(event.scheduledAt)) &
                    conflict;
              })
              // Imported logs may hold more than one resolution per slot.
              ..limit(1))
            .getSingleOrNull();
    if (blocked != null) return;
    final quantity = medication.quantity;
    final debit =
        decrementQuantity &&
        event.action == DoseAction.taken &&
        quantity != null &&
        quantity > 0;
    await _insertEvent(event, inventoryDebited: debit);
    if (debit) await _adjustQuantity(medication, -1, event.at);
  }

  /// A group and its stock adjustments must also be undone atomically.
  @useResult
  Future<Result<void, StorageFailure>> undoSlots({
    required List<DoseSlot> slots,
    required DateTime now,
  }) {
    return _write(
      'dose.undo',
      () => _database.transaction(() async {
        for (final slot in slots) {
          final id = slot.medication.id;
          final medication = await _medicationById(id);
          if (medication == null || medication.isDeleted) continue;
          final rows =
              await (_database.delete(_database.doseEvents)..where(
                    (row) =>
                        row.medicationId.equals(id) &
                        row.scheduledAtUtcMs.equals(utcMs(slot.scheduledAt)) &
                        row.action.isIn(const ['taken', 'skipped']),
                  ))
                  .goAndReturn();
          // Older databases did not track debits. Preserve their undo policy.
          if (rows.any(
            (row) =>
                row.action == DoseAction.taken.name &&
                (row.inventoryDebited ?? true),
          )) {
            await _adjustQuantity(medication, 1, now);
          }
        }
      }),
    );
  }

  Future<MedicationRow?> _medicationById(String id) => (_database.select(
    _database.medications,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  @useResult
  Future<Result<void, StorageFailure>> addPills({
    required String medicationId,
    required int count,
    required DateTime now,
  }) {
    return _write('medication.restock', () {
      return _database.transaction(() async {
        final medication = await _medicationById(medicationId);
        if (medication == null || medication.isDeleted) return;
        await _adjustQuantity(medication, count, now);
      });
    });
  }

  Future<void> _adjustQuantity(
    MedicationRow medication,
    int delta,
    DateTime now,
  ) async {
    final quantity = medication.quantity;
    if (quantity == null) return;
    await (_database.update(
      _database.medications,
    )..where((row) => row.id.equals(medication.id))).write(
      MedicationsCompanion(
        quantity: Value(quantity + delta < 0 ? 0 : quantity + delta),
        updatedAtUtcMs: Value(utcMs(now)),
      ),
    );
  }

  /// Apply each change to the last committed preferences. Several gestures
  /// can arrive before the settings stream emits its next snapshot.
  @useResult
  Future<Result<void, StorageFailure>> updateSettings(
    AppSettings Function(AppSettings current) change,
  ) {
    return _write('settings.update', () {
      return _database.transaction(() async {
        await _writeSettings(change(await _loadSettings()));
      });
    });
  }

  @useResult
  Future<Result<void, StorageFailure>> restoreDemo(DateTime now) {
    return _reset('cabinet.restore_demo', () async {
      await _wipeCabinet();
      await (_database.delete(
        _database.metadata,
      )..where((row) => row.key.equals(_onboardingKey))).go();
      for (final medication in demoCabinet()) {
        await _writeMedication(medication, now);
      }
    });
  }

  @useResult
  Future<Result<void, StorageFailure>> clearAll() {
    return _reset('cabinet.clear', () async {
      await _wipeCabinet();
      await _writeSettings(AppSettings.defaults);
    });
  }

  Future<Result<void, StorageFailure>> _reset(
    String operation,
    Future<void> Function() replace,
  ) async {
    final cleanup = await _removeLegacySnapshot();
    if (cleanup is Err<void, StorageFailure>) return cleanup;
    return await _write(operation, () async {
      await _database.transaction(replace);
      // secure_delete clears deleted records. After commit, also ask SQLite
      // to discard old WAL frames when there is no outstanding reader.
      await _database.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
    });
  }

  /// Re-runs every watch query. Writes made by another isolate, such as an
  /// alarm action handled while the app was closed, are invisible otherwise.
  void refreshWatchers() {
    _database.notifyUpdates({
      for (final table in _database.allTables) TableUpdate.onTable(table),
    });
  }

  @useResult
  Future<Result<void, StorageFailure>> flush() {
    return _write('database.flush', () async {
      await _database.customStatement('PRAGMA wal_checkpoint(PASSIVE)');
    });
  }

  Stream<Result<T, StorageFailure>> _watch<T>({
    required Set<ResultSetImplementation<dynamic, dynamic>> readsFrom,
    required Future<T> Function() load,
    required String triggerSql,
    required String sqliteOp,
    required String formatOp,
  }) async* {
    try {
      final trigger = _database.customSelect(triggerSql, readsFrom: readsFrom);
      await for (final _ in trigger.watch()) {
        yield Ok(await load());
      }
    } on SqliteException catch (error, stack) {
      logUnexpected('mamiro.storage', sqliteOp, error, stack);
      yield const Err(StorageUnavailable());
    } on FormatException catch (error, stack) {
      logUnexpected('mamiro.storage', formatOp, error, stack);
      yield const Err(StorageCorrupt());
    }
  }

  Future<List<Medication>> _loadMedications({DateTime? historySince}) async {
    final archiveStart = historySince == null
        ? null
        : await (_database.select(_database.metadata)
                ..where((row) => row.key.equals(_archiveStartKey)))
              .getSingleOrNull();
    final query = _database.select(_database.medications);
    query.where((row) {
      final active = row.isDeleted.equals(false);
      if (historySince == null) return active;
      // An old full reset left schedules behind, but removed every event.
      // Never turn those forgotten schedules back into missed doses.
      final logged = row.id.isInQuery(
        _database.selectOnly(_database.doseEvents)
          ..addColumns([_database.doseEvents.medicationId]),
      );
      final archived = archiveStart == null
          ? logged
          : logged |
                row.deletedAtUtcMs.isBiggerOrEqualValue(
                  int.parse(archiveStart.value),
                );
      return active |
          (archived &
              row.deletedAtUtcMs.isBiggerOrEqualValue(utcMs(historySince)));
    });
    final medicationRows = await query.get();
    final changes = await _loadScheduleChanges(historySince);
    final timeRows = await _database.select(_database.medicationTimes).get();
    final dayRows = await _database.select(_database.medicationDays).get();
    final timesByMedication = <String, List<int>>{};
    for (final row in timeRows) {
      (timesByMedication[row.medicationId] ??= []).add(row.minutes);
    }
    final daysByMedication = <String, List<int>>{};
    for (final row in dayRows) {
      (daysByMedication[row.medicationId] ??= []).add(row.weekday);
    }
    return [
      for (final row in medicationRows)
        if (!row.isDeleted || timesByMedication.containsKey(row.id))
          medicationFromRow(
            row,
            scheduleChanges: changes[row.id] ?? const {},
            timesMinutes: [...?timesByMedication[row.id]]..sort(),
            daysOfWeek: [...?daysByMedication[row.id]]..sort(),
          ),
    ];
  }

  Future<Map<String, Map<int, List<ScheduleChange>>>> _loadScheduleChanges(
    DateTime? since,
  ) async {
    final query = _database.select(_database.scheduleChanges)
      ..orderBy([(row) => OrderingTerm.desc(row.changedAtUtcMs)]);
    if (since != null) {
      query.where(
        (row) => row.changedAtUtcMs.isBiggerOrEqualValue(utcMs(since)),
      );
    }
    final changes = <String, Map<int, List<ScheduleChange>>>{};
    for (final row in await query.get()) {
      final minutes = changes[row.medicationId] ??= {};
      (minutes[row.minutes] ??= []).add(
        ScheduleChange(
          at: localDateTime(row.changedAtUtcMs),
          previousWeekdays: row.previousWeekdays,
        ),
      );
    }
    return {
      for (final entry in changes.entries)
        entry.key: Map.unmodifiable({
          for (final time in entry.value.entries)
            time.key: List<ScheduleChange>.unmodifiable(time.value),
        }),
    };
  }

  Future<List<DoseEvent>> _loadEvents() async {
    final eventRows = await (_database.select(
      _database.doseEvents,
    )..orderBy([(row) => OrderingTerm.desc(row.occurredAtUtcMs)])).get();
    return [for (final row in eventRows) doseEventFromRow(row)];
  }

  Future<AppSettings> _loadSettings() async {
    return settingsFromRow(
      await _database.select(_database.settings).getSingle(),
    );
  }

  /// A full reset forgets every medication, including archived ones and
  /// rows older versions only soft-deleted, so nothing can resurface in
  /// history or be revived by a stale write.
  Future<void> _wipeCabinet() async {
    await _database.delete(_database.doseEvents).go();
    await _database.delete(_database.scheduleChanges).go();
    await _database.delete(_database.medicationTimes).go();
    await _database.delete(_database.medicationDays).go();
    await _database.delete(_database.medications).go();
    await (_database.delete(
      _database.metadata,
    )..where((row) => row.key.equals(_archiveStartKey))).go();
  }

  Future<void> _importSnapshot(Snapshot snapshot, {DateTime? seededAt}) async {
    final importedAt =
        seededAt ??
        (snapshot.events.isEmpty
            ? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)
            : snapshot.events.last.at);
    for (final medication in snapshot.medications) {
      await _writeMedication(medication, importedAt);
    }
    for (final event in snapshot.events) {
      await _insertEvent(event);
    }
    await _writeSettings(snapshot.settings);
  }

  /// Called in the same transaction as the replacement of the current rules.
  /// A quantity, note or label edit never creates a new schedule.
  Future<void> _archiveChanges(Medication next, int stamp) async {
    final times = await (_database.select(
      _database.medicationTimes,
    )..where((row) => row.medicationId.equals(next.id))).get();
    final days = await (_database.select(
      _database.medicationDays,
    )..where((row) => row.medicationId.equals(next.id))).get();
    final oldTimes = times.map((row) => row.minutes).toSet();
    final newTimes = next.timesMinutes.toSet();
    final before = weekdayMask(days.map((row) => row.weekday));
    final after = weekdayMask(next.daysOfWeek);
    for (final minute in oldTimes.union(newTimes)) {
      final previous = oldTimes.contains(minute) ? before : 0;
      if (previous == (newTimes.contains(minute) ? after : 0)) continue;
      // Multiple saves at the same instant keep the original baseline.
      await _database
          .into(_database.scheduleChanges)
          .insert(
            ScheduleChangesCompanion.insert(
              medicationId: next.id,
              changedAtUtcMs: stamp,
              minutes: minute,
              previousWeekdays: previous,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
  }

  Future<void> _writeMedication(
    Medication medication,
    DateTime now, {
    MedicationRow? existing,
  }) async {
    final stamp = utcMs(now);
    if (existing != null) {
      if (existing.isDeleted) {
        await (_database.delete(
          _database.scheduleChanges,
        )..where((row) => row.medicationId.equals(medication.id))).go();
      } else {
        await _archiveChanges(medication, stamp);
      }
    }
    await _database
        .into(_database.medications)
        .insertOnConflictUpdate(
          MedicationsCompanion.insert(
            id: medication.id,
            name: medication.name,
            dosage: medication.dosage,
            notes: Value(medication.notes),
            shape: medication.shape.name,
            color: medication.color.name,
            quantity: Value(medication.quantity),
            refillThreshold: Value(medication.refillThreshold),
            isDeleted: const Value(false),
            // A restored medication starts over; its old history is gone.
            createdAtUtcMs: existing == null || existing.isDeleted
                ? stamp
                : existing.createdAtUtcMs,
            updatedAtUtcMs: stamp,
            deletedAtUtcMs: const Value(null),
          ),
        );
    await (_database.delete(
      _database.medicationTimes,
    )..where((row) => row.medicationId.equals(medication.id))).go();
    await (_database.delete(
      _database.medicationDays,
    )..where((row) => row.medicationId.equals(medication.id))).go();
    for (final minutes in medication.timesMinutes) {
      await _database
          .into(_database.medicationTimes)
          .insert(
            MedicationTimesCompanion.insert(
              medicationId: medication.id,
              minutes: minutes,
            ),
          );
    }
    for (final weekday in medication.daysOfWeek) {
      await _database
          .into(_database.medicationDays)
          .insert(
            MedicationDaysCompanion.insert(
              medicationId: medication.id,
              weekday: weekday,
            ),
          );
    }
  }

  Future<void> _insertEvent(DoseEvent event, {bool? inventoryDebited}) {
    return _database
        .into(_database.doseEvents)
        .insert(
          DoseEventsCompanion.insert(
            id: event.id,
            medicationId: event.medicationId,
            medicationName: event.medicationName,
            scheduledAtUtcMs: utcMs(event.scheduledAt),
            occurredAtUtcMs: utcMs(event.at),
            action: event.action.name,
            inventoryDebited: Value(inventoryDebited),
            snoozeUntilUtcMs: Value(
              event.snoozeUntil?.toUtc().millisecondsSinceEpoch,
            ),
          ),
        );
  }

  Future<void> _writeSettings(AppSettings settings) {
    return _database
        .into(_database.settings)
        .insertOnConflictUpdate(
          SettingsCompanion.insert(
            id: const Value(1),
            sound: settings.sound,
            vibration: settings.vibration,
            banners: settings.banners,
            snoozeMinutes: settings.snoozeMinutes,
            theme: Value(settings.theme.name),
          ),
        );
  }

  Future<Result<Snapshot?, StorageFailure>> _readLegacySnapshot() async {
    try {
      final preferences = _legacyPreferences ??=
          await SharedPreferences.getInstance();
      final raw = preferences.getString(legacySnapshotKey);
      if (raw == null) return const Ok(null);
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) {
        return const Err(StorageCorrupt());
      }
      return Ok(decodeLegacySnapshot(decoded));
    } on FormatException catch (error, stack) {
      logUnexpected('mamiro.storage', 'legacy.decode', error, stack);
      return const Err(StorageCorrupt());
    } on PlatformException catch (error, stack) {
      logUnexpected('mamiro.storage', 'legacy.read.plugin', error, stack);
      return const Err(StorageUnavailable());
    } on MissingPluginException catch (error, stack) {
      logUnexpected(
        'mamiro.storage',
        'legacy.read.missing_plugin',
        error,
        stack,
      );
      return const Err(StorageUnavailable());
    }
  }

  Stream<Result<OnboardingStage, StorageFailure>> watchOnboarding() {
    return _watch(
      readsFrom: {_database.metadata},
      triggerSql: 'SELECT 1 AS onboarding_watch',
      sqliteOp: 'onboarding.watch.sqlite',
      formatOp: 'onboarding.watch.format',
      load: () async {
        final row = await (_database.select(
          _database.metadata,
        )..where((item) => item.key.equals(_onboardingKey))).getSingleOrNull();
        // Existing installations and imported snapshots have no stage.
        return OnboardingStage.values.firstWhere(
          (stage) => stage.name == row?.value,
          orElse: () => OnboardingStage.complete,
        );
      },
    );
  }

  @useResult
  Future<Result<void, StorageFailure>> setOnboardingStage(
    OnboardingStage stage,
  ) {
    return _write('onboarding.update', () async {
      await (_database.update(_database.metadata)
            ..where((row) => row.key.equals(_onboardingKey)))
          .write(MetadataCompanion(value: Value(stage.name)));
    });
  }

  /// Whether the alarm permission explanation has already been shown.
  @useResult
  Future<Result<bool, StorageFailure>> permissionPrimerShown() async {
    try {
      final row =
          await (_database.select(_database.metadata)
                ..where((item) => item.key.equals(_permissionPrimerKey)))
              .getSingleOrNull();
      return Ok(row != null);
    } on SqliteException catch (error, stack) {
      logUnexpected('mamiro.storage', 'primer.read', error, stack);
      return const Err(StorageUnavailable());
    }
  }

  /// Records that the explanation was shown, whatever the answer, so it
  /// never appears again. Settings can still grant access later.
  @useResult
  Future<Result<void, StorageFailure>> markPermissionPrimerShown() {
    return _write('primer.mark', () async {
      await _database
          .into(_database.metadata)
          .insertOnConflictUpdate(
            MetadataCompanion.insert(key: _permissionPrimerKey, value: '1'),
          );
    });
  }

  Future<Result<bool, StorageFailure>> _isInitialized() async {
    try {
      final row = await (_database.select(
        _database.metadata,
      )..where((item) => item.key.equals(_initializedKey))).getSingleOrNull();
      return Ok(row != null);
    } on SqliteException catch (error, stack) {
      logUnexpected('mamiro.storage', 'initialize.read', error, stack);
      return const Err(StorageUnavailable());
    }
  }

  Future<Result<void, StorageFailure>> _removeLegacySnapshot() async {
    try {
      final preferences = _legacyPreferences ??=
          await SharedPreferences.getInstance();
      if (preferences.containsKey(legacySnapshotKey) &&
          !await preferences.remove(legacySnapshotKey)) {
        return const Err(StorageUnavailable());
      }
      return const Ok(null);
    } on PlatformException catch (error, stack) {
      logUnexpected('mamiro.storage', 'legacy.remove.plugin', error, stack);
      return const Err(StorageUnavailable());
    } on MissingPluginException catch (error, stack) {
      logUnexpected(
        'mamiro.storage',
        'legacy.remove.missing_plugin',
        error,
        stack,
      );
      return const Err(StorageUnavailable());
    }
  }

  Future<Result<void, StorageFailure>> _write(
    String operation,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      return const Ok(null);
    } on SqliteException catch (error, stack) {
      logUnexpected('mamiro.storage', operation, error, stack);
      return Err(StorageConstraintViolation(operation));
    }
  }
}
