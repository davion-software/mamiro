import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/onboarding_stage.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/features/onboarding/presentation/onboarding_notifier.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/features/alarm/presentation/alarm_overlay.dart';
import 'package:mamiro/features/alarm/presentation/alarm_notifier.dart';
import 'package:mamiro/features/splash/presentation/mimo_splash.dart';
import 'package:mamiro/features/splash/presentation/splash_scene.dart';
import 'package:mamiro/features/undo/undo_snack_bar_host.dart';
import 'package:mamiro/features/onboarding/presentation/permission_primer.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/routing/app_router.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/services/alarm_sync.dart';
import 'package:mamiro/services/app_providers.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/mamiro_theme.dart';
import 'package:mamiro/theme/theme_choice_provider.dart';
import 'package:mamiro/theme/widgets/sky_background.dart';

final class MamiroApp extends ConsumerStatefulWidget {
  const MamiroApp({this.firstLaunch = false, super.key});

  final bool firstLaunch;

  @override
  ConsumerState<MamiroApp> createState() => _MamiroAppState();
}

final class _MamiroAppState extends ConsumerState<MamiroApp>
    with WidgetsBindingObserver {
  SplashScene? _splash;

  void _finishSplash() {
    if (_splash != null) setState(() => _splash = null);
  }

  // Subscribed once in initState and closed in dispose.
  late final ProviderSubscription<AsyncValue<AlarmSchedule?>>
  _scheduleSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _splash = SplashScene.forLaunch(
      now: ref.read(clockProvider).now(),
      firstLaunch: widget.firstLaunch,
    );
    ref.listenManual(alarmNotifierProvider, (_, next) {
      if (next.value != null) _finishSplash();
    }, fireImmediately: true);
    _scheduleSubscription = ref.listenManual(
      alarmScheduleProvider,
      (previous, next) => _applySchedule(next.value),
      fireImmediately: true,
    );
    ref.listenManual(setupProgressProvider, (_, progress) {
      if (progress case (added: true, notifications: true, tested: true)) {
        ref.read(onboardingProvider.notifier).finish();
      }
    });
    ref.listenManual(medicationsProvider, (_, next) {
      if (next.value case Ok(value: final medications)
          when medications.isNotEmpty) {
        if (_checkedPrimer) return;
        _checkedPrimer = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(
            _explainPermissions(medications.first)
                .catchError(unexpectedLogger('mamiro.alarms', 'alarms.primer')),
          );
        });
      }
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _scheduleSubscription.close();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _applySchedule(AlarmSchedule? schedule) {
    if (schedule == null) return;
    unawaited(
      ref
          .read(alarmGatewayProvider)
          .apply(schedule.plan, schedule.settings)
          .catchError(unexpectedLogger('mamiro.alarms', 'alarms.apply')),
    );
  }

  bool _checkedPrimer = false;

  /// Explains why Mamiro needs alarm access before the system dialog, once,
  /// and only if access is missing. Settings handles any later change.
  Future<void> _explainPermissions(Medication first) async {
    final stage = await ref.read(onboardingProvider.future);
    if (!mounted) return;
    final needed = await ref.read(permissionPrimerNeededProvider.future);
    if (!needed || !mounted) return;
    final navigatorContext = ref
        .read(routerProvider)
        .routerDelegate
        .navigatorKey
        .currentContext;
    if (navigatorContext == null || !navigatorContext.mounted) return;
    final repository = ref.read(mamiroRepositoryProvider);
    final marked = await repository.markPermissionPrimerShown();
    if (marked case Err(:final failure)) {
      logFailure('mamiro.alarms', failure);
    }
    if (!navigatorContext.mounted) return;
    final allow = await showPermissionPrimer(
      navigatorContext,
      medication: stage == OnboardingStage.complete ? null : first,
    );
    if (!allow || !mounted) return;
    await ref.read(onboardingProvider.notifier).enableNotifications();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      theme: mamiroTheme(MamiroColors.of(ref.watch(themeChoiceProvider))),
      routerConfig: router,
      builder: (context, child) {
        return SkyBackground(
          child: Stack(
            children: [
              child ?? const SizedBox.shrink(),
              if (_splash case final scene?)
                Positioned.fill(
                  child: MimoSplash(scene: scene, onFinished: _finishSplash),
                ),
              const AlarmOverlay(),
              const UndoSnackBarHost(),
            ],
          ),
        );
      },
    );
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    ref.invalidate(alarmScheduleProvider);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        ref.read(mamiroRepositoryProvider).refreshWatchers();
        ref.invalidate(currentMinuteProvider);
        ref.invalidate(alarmNotifierProvider);
        ref.invalidate(alarmScheduleProvider);
        ref.invalidate(alarmAccessProvider);
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        _finishSplash();
        unawaited(
          _flush().catchError(
            unexpectedLogger('mamiro.lifecycle', 'lifecycle.flush'),
          ),
        );
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        break;
    }
  }

  Future<void> _flush() async {
    final result = await ref.read(mamiroRepositoryProvider).flush();
    switch (result) {
      case Ok():
        return;
      case Err(:final failure):
        logFailure('mamiro.lifecycle', failure);
    }
  }
}
