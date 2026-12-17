import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/features/alarm/presentation/alarm_notifier.dart';
import 'package:mamiro/features/alarm/presentation/widgets/alarm_actions.dart';
import 'package:mamiro/features/alarm/presentation/widgets/alarm_group_strip.dart';
import 'package:mamiro/features/alarm/presentation/widgets/alarm_spotlight.dart';
import 'package:mamiro/routing/app_router.dart';
import 'package:mamiro/features/undo/undo_notice.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/services/foreground_alarm_feedback.dart';
import 'package:mamiro/theme/widgets/coral_chip.dart';
import 'package:mamiro/theme/widgets/sky_background.dart';

final class AlarmOverlay extends ConsumerStatefulWidget {
  const AlarmOverlay({super.key});

  @override
  ConsumerState<AlarmOverlay> createState() => _AlarmOverlayState();
}

final class _AlarmOverlayState extends ConsumerState<AlarmOverlay>
    with WidgetsBindingObserver {
  final _feedback = ForegroundAlarmFeedback();
  Timer? _pulse;
  String? _activeAlarmId;
  // Subscribed once in initState and closed in dispose.
  late final ProviderSubscription<AsyncValue<AlarmState?>> _alarmSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _alarmSubscription = ref.listenManual(
      alarmNotifierProvider,
      (previous, next) => _syncFeedback(next.value),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _alarmSubscription.close();
    _stopFeedback();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startFeedback();
    } else {
      _stopFeedback();
    }
  }

  /// While this overlay rings on screen it replaces the OS alarms, including
  /// ones the OS delivers a moment after the overlay appeared. In the
  /// background the OS alarms must keep ringing.
  void _takeOverSystemAlarms() {
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    unawaited(
      ref
          .read(alarmGatewayProvider)
          .dismissDelivered()
          .catchError(unexpectedLogger('mamiro.alarm', 'alarm.dismiss')),
    );
  }

  void _syncFeedback(AlarmState? alarm) {
    final alarmId = alarm?.sessionId;
    if (alarmId == _activeAlarmId) return;
    if ((alarmId == null) != (_activeAlarmId == null)) {
      unawaited(
        ref
            .read(alarmGatewayProvider)
            .setAlarmVisible(alarmId != null)
            .catchError(unexpectedLogger('mamiro.alarm', 'alarm.visibility')),
      );
    }
    _stopFeedback();
    _activeAlarmId = alarmId;
    _startFeedback();
  }

  void _startFeedback() {
    final alarmId = _activeAlarmId;
    if (alarmId == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pulse == null) _pingAndSchedule(alarmId);
    });
  }

  void _pingAndSchedule(String alarmId) {
    if (!mounted ||
        _activeAlarmId != alarmId ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final alarm = ref.read(alarmNotifierProvider).value;
    if (alarm == null || alarm.sessionId != alarmId) {
      _stopFeedback();
      return;
    }
    if (!alarm.slot.isTest) _takeOverSystemAlarms();
    _feedback.pulse(alarm.settings);
    _pulse = Timer(const Duration(seconds: 2), () => _pingAndSchedule(alarmId));
  }

  void _stopFeedback() {
    _pulse?.cancel();
    _pulse = null;
    _feedback.stop();
  }

  @override
  Widget build(BuildContext context) {
    final alarm = ref.watch(alarmNotifierProvider).value;
    if (alarm == null) return const SizedBox.shrink();
    // The alarm covers the app router. Host its sheets here so they also
    // cover dialogs or editors that were open when the alarm started.
    return BlockSemantics(
      child: HeroControllerScope.none(
        child: Navigator(
          key: ValueKey(alarm.sessionId),
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const _AlarmPage(),
          ),
        ),
      ),
    );
  }
}

final class _AlarmPage extends ConsumerStatefulWidget {
  const _AlarmPage();

  @override
  ConsumerState<_AlarmPage> createState() => _AlarmPageState();
}

final class _AlarmPageState extends ConsumerState<_AlarmPage> {
  late final ChildBackButtonDispatcher _back;

  @override
  void initState() {
    super.initState();
    _back =
        ref
            .read(routerProvider)
            .backButtonDispatcher
            .createChildBackButtonDispatcher()
          ..addCallback(_closeSheet)
          ..takePriority();
  }

  Future<bool> _closeSheet() async {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
    return true;
  }

  @override
  void dispose() {
    _back.removeCallback(_closeSheet);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alarm = ref.watch(alarmNotifierProvider).value;
    if (alarm == null) return const SizedBox.shrink();
    final actions = ref.read(alarmNotifierProvider.notifier);
    final undoVisible = ref.watch(undoNoticeProvider)?.inline == false;
    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          child: _AlarmContent(
            alarm: alarm,
            actions: actions,
            undoVisible: undoVisible,
          ),
        ),
      ),
    );
  }
}

final class _AlarmContent extends StatelessWidget {
  const _AlarmContent({
    required this.alarm,
    required this.actions,
    required this.undoVisible,
  });

  final AlarmState alarm;
  final AlarmNotifier actions;
  final bool undoVisible;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final reserve = undoVisible ? 52 + scaler.scale(16) : 0.0;
    final largeText = scaler.scale(14) > 18;
    return LayoutBuilder(
      builder: (context, box) {
        final available = box.maxHeight - reserve;
        final compact = available < 700 || largeText;
        final controls = AlarmActions(
          alarm: alarm,
          actions: actions,
          compact: compact,
        );
        // Keep Stop in reach even when the sample has long instructions.
        // On very short windows let the entire page scroll instead.
        final pinStop = alarm.slot.isTest && available >= 6 * scaler.scale(16);
        final content = Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _AlarmLabel(alarm: alarm),
            AlarmSpotlight(
              alarm: alarm,
              compact: compact,
              reduceArt: undoVisible,
              largeText: largeText,
            ),
            // A third child centers the spotlight between the label and Stop.
            if (pinStop)
              const SizedBox.shrink()
            else
              Column(
                children: [
                  if (alarm.grouped)
                    AlarmGroupStrip(
                      alarm: alarm,
                      actions: actions,
                      compact: compact,
                    ),
                  controls,
                ],
              ),
          ],
        );
        return Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            20,
            compact ? 6 : 16,
            20,
            reserve + (compact ? 6 : 12),
          ),
          child: Column(
            children: [
              Expanded(
                child: _AlarmViewport(
                  key: ValueKey(alarm.slot.id),
                  child: content,
                ),
              ),
              if (pinStop) controls,
            ],
          ),
        );
      },
    );
  }
}

final class _AlarmViewport extends StatelessWidget {
  const _AlarmViewport({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, viewport) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: viewport.maxHeight),
          child: child,
        ),
      ),
    );
  }
}

final class _AlarmLabel extends StatelessWidget {
  const _AlarmLabel({required this.alarm});
  final AlarmState alarm;

  @override
  Widget build(BuildContext context) {
    final reminder = alarm.slot.snoozeUntil != null;
    final l10n = context.l10n;
    return CoralChip(
      multiline: true,
      icon: reminder
          ? Icons.snooze_rounded
          : Icons.notifications_active_outlined,
      label: alarm.slot.isTest
          ? l10n.alarmTestLabel
          : reminder
          ? l10n.alarmReminder
          : l10n.alarmDoseDue,
    );
  }
}
