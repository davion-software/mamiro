import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/onboarding_stage.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/services/alarm_sync.dart';
import 'package:mamiro/services/app_providers.dart';

final onboardingProvider =
    StreamNotifierProvider<OnboardingNotifier, OnboardingStage>(
      OnboardingNotifier.new,
    );

final class OnboardingNotifier extends StreamNotifier<OnboardingStage> {
  @override
  Stream<OnboardingStage> build() {
    ref.listen(testAlarmProvider, (before, after) {
      if (before == true && !after && state.value == OnboardingStage.steps) {
        unawaited(_save(OnboardingStage.tested));
      }
    });
    return ref.watch(mamiroRepositoryProvider).watchOnboarding().map((result) {
      switch (result) {
        case Ok(:final value):
          return value;
        case Err(:final failure):
          logFailure('mamiro.onboarding', failure);
          return OnboardingStage.complete;
      }
    }).distinct();
  }

  Future<StorageFailure?> _save(OnboardingStage stage) async {
    final result = await ref
        .read(mamiroRepositoryProvider)
        .setOnboardingStage(stage);
    if (result case Err(:final failure)) {
      logFailure('mamiro.onboarding', failure);
      return failure;
    }
    return null;
  }

  Future<StorageFailure?> enter() => _save(OnboardingStage.steps);
  void finish() => unawaited(_save(OnboardingStage.complete));

  void testAlarm() => ref.read(testAlarmProvider.notifier).start();

  bool _requesting = false;
  Future<void> enableNotifications({bool retry = false}) async {
    if (_requesting) return;
    _requesting = true;
    try {
      final gateway = ref.read(alarmGatewayProvider);
      await gateway.requestNotifications();
      final access = await gateway.access();
      if (!ref.mounted) return;
      if (!access.notifications && retry) {
        await gateway.openNotificationSettings();
      } else if (access.notifications && access.exactTiming == false) {
        await gateway.requestExactTiming();
      }
      if (!ref.mounted) return;
      ref.invalidate(alarmAccessProvider);
      ref.invalidate(alarmScheduleProvider);
    } finally {
      _requesting = false;
    }
  }
}

typedef SetupProgress = ({bool added, bool notifications, bool tested});

final setupProgressProvider = Provider<SetupProgress?>((ref) {
  final stage = ref.watch(onboardingProvider).value;
  if (stage != OnboardingStage.steps && stage != OnboardingStage.tested) {
    return null;
  }
  final medications = ref.watch(medicationsProvider).value;
  if (medications case Ok(value: final items)) {
    return (
      added: items.isNotEmpty,
      notifications:
          ref.watch(alarmAccessProvider).value?.notifications ?? false,
      tested: stage == OnboardingStage.tested,
    );
  }
  return null;
});
