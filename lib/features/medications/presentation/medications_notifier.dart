import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/services/app_providers.dart';

@immutable
final class CabinetGroups {
  const CabinetGroups({required this.low, required this.other});

  final List<Medication> low;
  final List<Medication> other;
}

@immutable
final class MedicationsState {
  const MedicationsState({
    required this.items,
    this.failure,
    this.actionFailure,
  });

  final List<Medication> items;
  final StorageFailure? failure;
  final StorageFailure? actionFailure;

  bool get hasRefillAlerts =>
      items.any((item) => item.tracksPills && item.refillThreshold != null);

  /// Search and ordering apply to the cabinet only. The editor always looks up
  /// an ID in the complete, unfiltered list.
  CabinetGroups cabinet(String query, {required bool descending}) {
    final term = _searchKey(query.trim());
    final matches =
        [
          for (final item in items)
            if (_searchKey(item.name).contains(term)) item,
        ]..sort((a, b) {
          final order = _searchKey(a.name).compareTo(_searchKey(b.name));
          if (order != 0) return descending ? -order : order;
          return a.id.compareTo(b.id);
        });
    return CabinetGroups(
      low: List.unmodifiable([
        for (final item in matches)
          if (item.needsRefill) item,
      ]),
      other: List.unmodifiable([
        for (final item in matches)
          if (!item.needsRefill) item,
      ]),
    );
  }

  static String _searchKey(String name) => name
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u');

  Medication? medicationById(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  MedicationsState copyWith({StorageFailure? actionFailure}) {
    return MedicationsState(
      items: items,
      failure: failure,
      actionFailure: actionFailure,
    );
  }
}

@immutable
final class MedicationsFeedback {
  const MedicationsFeedback({this.shouldPop = false, this.failure});

  final bool shouldPop;
  final StorageFailure? failure;
}

final class MedicationsFeedbackNotifier extends Notifier<MedicationsFeedback> {
  @override
  MedicationsFeedback build() => const MedicationsFeedback();

  void pop() => state = const MedicationsFeedback(shouldPop: true);

  void fail(StorageFailure failure) =>
      state = MedicationsFeedback(failure: failure);

  void clear() => state = const MedicationsFeedback();
}

final medicationsFeedbackProvider =
    NotifierProvider<MedicationsFeedbackNotifier, MedicationsFeedback>(
      MedicationsFeedbackNotifier.new,
    );

final class MedicationsNotifier extends Notifier<AsyncValue<MedicationsState>> {
  bool _writing = false;

  @override
  AsyncValue<MedicationsState> build() {
    return ref.watch(medicationsProvider).whenData((result) {
      return switch (result) {
        Ok(:final value) => MedicationsState(items: value),
        Err(:final failure) => MedicationsState(
          items: const [],
          failure: failure,
        ),
      };
    });
  }

  String createId() => ref.read(idGeneratorProvider)();

  void clearActionFailure() {
    final current = state.value;
    if (current == null || current.actionFailure == null) return;
    state = AsyncData(current.copyWith());
  }

  void restock(String id, int count) {
    if (count <= 0) return;
    unawaited(
      _restock(id, count).catchError(
        unexpectedLogger('mamiro.medications', 'medications.restock'),
      ),
    );
  }

  Future<void> _restock(String id, int count) async {
    final result = await ref
        .read(mamiroRepositoryProvider)
        .addPills(
          medicationId: id,
          count: count,
          now: ref.read(clockProvider).now(),
        );
    if (!ref.mounted) return;
    final current = state.value;
    if (current == null) return;
    if (result case Err(:final failure)) {
      logFailure('mamiro.medications', failure);
      state = AsyncData(current.copyWith(actionFailure: failure));
    }
  }

  void save(Medication medication, {bool preserveQuantity = false}) {
    _submit(
      () => ref
          .read(mamiroRepositoryProvider)
          .upsertMedication(
            medication,
            ref.read(clockProvider).now(),
            preserveQuantity: preserveQuantity,
          ),
    );
  }

  void delete(String id) {
    _submit(
      () => ref
          .read(mamiroRepositoryProvider)
          .softDeleteMedication(id, ref.read(clockProvider).now()),
    );
  }

  void _submit(Future<Result<void, StorageFailure>> Function() write) {
    if (_writing) return;
    _writing = true;
    ref.read(medicationsFeedbackProvider.notifier).clear();
    unawaited(
      _runWrite(write).catchError(
        unexpectedLogger('mamiro.medications', 'medications.intent'),
      ),
    );
  }

  Future<void> _runWrite(
    Future<Result<void, StorageFailure>> Function() write,
  ) async {
    try {
      final result = await write();
      if (ref.mounted) _applyWrite(result);
    } finally {
      _writing = false;
    }
  }

  void _applyWrite(Result<void, StorageFailure> result) {
    switch (result) {
      case Ok():
        ref.read(medicationsFeedbackProvider.notifier).pop();
      case Err(:final failure):
        logFailure('mamiro.medications', failure);
        ref.read(medicationsFeedbackProvider.notifier).fail(failure);
    }
  }
}

final medicationsNotifierProvider =
    NotifierProvider<MedicationsNotifier, AsyncValue<MedicationsState>>(
      MedicationsNotifier.new,
    );
