import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/id_generator.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/schedule.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/services/alarm_gateway.dart';

final clockProvider = Provider<Clock>(
  (ref) => throw UnimplementedError('Override clockProvider in bootstrap'),
);

final idGeneratorProvider = Provider<IdGenerator>(
  (ref) =>
      throw UnimplementedError('Override idGeneratorProvider in bootstrap'),
);

final currentMinuteProvider = StreamProvider<DateTime>((ref) {
  final appClock = ref.watch(clockProvider);
  return Stream<DateTime>.multi((controller) {
    Timer? timer;

    void emitAndSchedule() {
      final now = appClock.now();
      controller.add(now);
      final nextMinute = DateTime(
        now.year,
        now.month,
        now.day,
        now.hour,
        now.minute + 1,
      );
      timer = Timer(nextMinute.difference(now), emitAndSchedule);
    }

    controller.onCancel = () => timer?.cancel();
    emitAndSchedule();
  });
});

final doseEventsProvider =
    StreamProvider<Result<List<DoseEvent>, StorageFailure>>((ref) {
      final now = ref.watch(clockProvider).now();
      final from = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(doseEventLookback);
      return ref.watch(mamiroRepositoryProvider).watchDoseEventsSince(from);
    });

final class TestAlarmNotifier extends Notifier<bool> {
  Timer? _expiry;

  @override
  bool build() {
    final opens = ref
        .watch(alarmGatewayProvider)
        .testAlarmOpens
        .listen((_) => start());
    ref.onDispose(() {
      unawaited(opens.cancel());
      _expiry?.cancel();
    });
    return false;
  }

  void start() {
    _expiry?.cancel();
    _expiry = Timer(testAlarmDuration, stop);
    state = true;
  }

  void stop() {
    _expiry?.cancel();
    state = false;
  }
}

final testAlarmProvider = NotifierProvider<TestAlarmNotifier, bool>(
  TestAlarmNotifier.new,
);
