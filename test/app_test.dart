import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mamiro/core/dose_slot.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/features/today/presentation/widgets/late_take_dialog.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/core/theme_choice.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/features/alarm/presentation/alarm_overlay.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/services/alarm_gateway.dart';

import 'support/fake_alarm_gateway.dart';
import 'support/pump_mamiro.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('demo cabinet renders Today', (tester) async {
    await pumpMamiro(tester);

    expect(find.text('Good morning'), findsOneWidget);
    expect(find.text('Next dose'), findsOneWidget);
    expect(find.text('8:00\u202fAM'), findsOneWidget);
    expect(find.text('In 1 h'), findsOneWidget);
    expect(find.textContaining('Vitamin D3'), findsWidgets);
    expect(find.text('0/5'), findsOneWidget);
    expect(find.text('Take all (3)'), findsOneWidget);
    expect(find.text('Restock'), findsOneWidget);
  });

  testWidgets('Today stays visible when the clock changes', (tester) async {
    final now = DateTime(2026, 8, 26, 7);
    final ticks = StreamController<DateTime>();
    addTearDown(ticks.close);
    await pumpMamiro(tester, at: now, timeStream: ticks.stream);
    expect(find.text('Good morning'), findsOneWidget);

    ticks.add(now.add(const Duration(minutes: 1)));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    await pumpAppFrames(tester);
    expect(find.text('In 59 min'), findsOneWidget);
    expect(find.text('Good morning'), findsOneWidget);
    expect(find.textContaining('Vitamin D3'), findsWidgets);
  });

  testWidgets('the group action tracks the remaining doses at that time', (
    tester,
  ) async {
    await pumpMamiro(
      tester,
      locale: const Locale('es'),
      at: DateTime(2026, 8, 26, 7, 30),
    );
    expect(find.text('En 30 min'), findsOneWidget);
    expect(find.text('Tomar'), findsNWidgets(3));
    expect(find.text('20:00'), findsOneWidget);
    expect(find.text('21:00'), findsOneWidget);
    await tester.tap(find.text('Tomar').first);
    await pumpAppFrames(tester);
    expect(find.text('Tomar las 2'), findsOneWidget);
    expect(find.text('1/5'), findsOneWidget);
    await tester.tap(find.text('Tomar las 2'));
    await pumpAppFrames(tester);
    expect(find.text('3/5'), findsOneWidget);
    expect(find.text('Tomadas'), findsOneWidget);
    expect(find.text('En 12 h 30 min'), findsOneWidget);
    expect(find.text('Tomar'), findsOneWidget);
    expect(find.textContaining('Tomar las'), findsNothing);
  });

  testWidgets('restocking from the compact strip clears the reminder', (
    tester,
  ) async {
    await pumpMamiro(tester);
    await tester.tap(find.text('Restock'));
    await pumpAppFrames(tester);
    await tester.enterText(find.byType(TextField), '12');
    await tester.pump();
    await tester.tap(find.text('Add 12 pills'));
    await pumpAppFrames(tester);
    expect(find.text('Restock'), findsNothing);
  });

  testWidgets('Today fits a small screen at large text sizes', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpMamiro(
      tester,
      size: const Size(320, 568),
      locale: const Locale('es'),
      at: DateTime(2026, 8, 26, 7, 59, 59),
    );
    expect(find.text('En 1 min'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Reponer'), 250);
    expect(tester.takeException(), isNull);
  });

  testWidgets('four state-preserving shell branches open', (tester) async {
    await pumpMamiro(tester);

    await tester.tap(find.byTooltip('Meds'));
    await pumpAppFrames(tester);
    expect(find.text('Cabinet'), findsOneWidget);

    await tester.tap(find.byTooltip('History'));
    await pumpAppFrames(tester);
    expect(find.text('Last 7 days'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await pumpAppFrames(tester);
    expect(find.text('Notifications enabled'), findsOneWidget);
    expect(find.text('Snooze alarm'), findsOneWidget);
  });

  testWidgets('launch schedules OS alarms and asks for notifications', (
    tester,
  ) async {
    final gateway = FakeAlarmGateway();
    await pumpMamiro(tester, alarmGateway: gateway);

    // Access is already granted, so no explanation and no system dialog.
    expect(gateway.notificationRequests, 0);
    expect(find.text('So Mamiro rings on time'), findsNothing);
    final (plan, _) = gateway.applied.last;
    expect(plan.upcoming.first.fireAt, DateTime(2026, 8, 26, 8));
    expect(plan.upcoming.first.slotKey, startsWith('demo-'));
  });

  testWidgets('a foreground alarm silences OS alarms only while on screen', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final gateway = FakeAlarmGateway();
    await pumpMamiro(
      tester,
      at: DateTime(2026, 8, 26, 8, 5),
      alarmGateway: gateway,
    );

    expect(find.text('3 pending'), findsOneWidget);
    expect(gateway.dismissals, 1);

    await tester.pump(const Duration(seconds: 2));
    expect(gateway.dismissals, 2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 2));
    expect(gateway.dismissals, 2);
  });

  testWidgets('adding a medication returns to the cabinet', (tester) async {
    await pumpMamiro(tester);
    await tester.tap(find.byTooltip('Meds'));
    await pumpAppFrames(tester);
    await tester.tap(find.byIcon(Icons.add));
    await pumpAppFrames(tester);

    await tester.enterText(find.byType(TextFormField).at(0), 'Aspirin');
    await tester.enterText(find.byType(TextFormField).at(1), '81 mg');
    await tester.tap(find.text('Save medication'));
    await pumpAppFrames(tester);

    expect(find.text('Aspirin'), findsOneWidget);
  });

  testWidgets('a due dose opens an alarm that fits a short phone', (
    tester,
  ) async {
    await pumpMamiro(
      tester,
      at: DateTime(2026, 8, 26, 8, 5),
      size: const Size(320, 568),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('3 pending'), findsOneWidget);
    expect(find.text('I took Lisinopril'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlarmOverlay),
        matching: find.text('Log all 3 doses'),
      ),
      findsOneWidget,
    );
    expect(find.text('Snooze 10 min'), findsOneWidget);
  });

  testWidgets('a fresh install shows no missed days before it started', (
    tester,
  ) async {
    await pumpMamiro(tester, startedOn: DateTime(2026, 8, 26, 6));
    await tester.tap(find.byTooltip('History'));
    await pumpAppFrames(tester);

    expect(find.text('—'), findsOneWidget);
    expect(find.text('No doses to count yet.'), findsOneWidget);
    expect(find.text('No streak yet'), findsOneWidget);
  });

  testWidgets('Spanish devices get Spanish copy and 24-hour times', (
    tester,
  ) async {
    await pumpMamiro(tester, locale: const Locale('es', 'ES'));

    expect(find.text('Buenos días'), findsOneWidget);
    expect(find.text('Próxima toma'), findsOneWidget);
    expect(find.text('8:00'), findsOneWidget);
    expect(find.text('Tomar las 3'), findsOneWidget);
    expect(find.text('En 1 h'), findsOneWidget);
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Reponer'), findsOneWidget);
  });

  testWidgets('unknown routes hide technical details', (tester) async {
    await pumpMamiro(tester);
    final context = tester.element(find.byType(Scaffold).first);
    GoRouter.of(context).go('/not-a-route');
    await pumpAppFrames(tester);

    expect(find.text("We couldn't find that screen."), findsOneWidget);
    expect(find.textContaining('GoException'), findsNothing);
  });

  testWidgets('choosing specific days requires at least one', (tester) async {
    await pumpMamiro(tester);
    await tester.tap(find.byTooltip('Meds'));
    await pumpAppFrames(tester);
    await tester.tap(find.byIcon(Icons.add).first);
    await pumpAppFrames(tester);

    await tester.enterText(find.byType(TextFormField).at(0), 'Aspirin');
    await tester.enterText(find.byType(TextFormField).at(1), '81 mg');
    await tester.tap(find.text('Specific days'));
    await pumpAppFrames(tester);
    await tester.tap(find.text('Save medication'));
    await pumpAppFrames(tester);

    expect(find.text('Pick at least one day'), findsOneWidget);
    expect(find.text('Add medication'), findsOneWidget);
  });

  testWidgets('the default theme is night blue and apricot', (tester) async {
    await pumpMamiro(tester);

    final context = tester.element(find.text('Good morning'));
    expect(context.colors, MamiroColors.nightApricot);
  });

  testWidgets('picking a theme in Settings restyles the app', (tester) async {
    await pumpMamiro(tester);
    await tester.tap(find.byTooltip('Settings'));
    await pumpAppFrames(tester);

    await tester.tap(find.text('Theme'));
    await pumpAppFrames(tester);
    expect(find.text('Default'), findsOneWidget);
    final option = find.text('Teal & coral');

    await tester.tap(option);
    await pumpAppFrames(tester);

    final context = tester.element(find.text('Teal & coral'));
    expect(context.colors, MamiroColors.of(ThemeChoice.tealCoral));
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('a late take asks when it was really taken', (tester) async {
    await pumpMamiro(tester, at: DateTime(2026, 8, 26, 10, 30));

    await tester.tap(find.text('Take').first);
    await pumpAppFrames(tester);
    expect(find.text('When did you take Lisinopril?'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('10:30\u202fAM'), findsOneWidget);

    await tester.tap(find.text('On time'));
    await pumpAppFrames(tester);

    expect(find.text('When did you take Lisinopril?'), findsNothing);
    expect(find.text('Taken at 8:00\u202fAM'), findsOneWidget);
  });

  testWidgets('cancelling the late-take question records nothing', (
    tester,
  ) async {
    await pumpMamiro(tester, at: DateTime(2026, 8, 26, 10, 30));

    await tester.tap(find.text('Take all (3)'));
    await pumpAppFrames(tester);
    expect(find.text('When did you take these 3 doses?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await pumpAppFrames(tester);
    expect(find.text('Take all (3)'), findsOneWidget);
    expect(find.textContaining('Taken at'), findsNothing);
  });

  testWidgets('a late group uses one answer for every dose', (tester) async {
    await pumpMamiro(tester, at: DateTime(2026, 8, 26, 10, 30));

    await tester.tap(find.text('Take all (3)'));
    await pumpAppFrames(tester);
    expect(find.text('When did you take these 3 doses?'), findsOneWidget);

    await tester.tap(find.text('On time'));
    await pumpAppFrames(tester);

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Taken at 8:00\u202fAM'), findsNWidgets(3));
    expect(find.text('3/5'), findsOneWidget);
  });

  testWidgets('a late take can be recorded now', (tester) async {
    await pumpMamiro(tester, at: DateTime(2026, 8, 26, 10, 30));

    await tester.tap(find.text('Take').first);
    await pumpAppFrames(tester);
    await tester.tap(find.text('Now'));
    await pumpAppFrames(tester);

    expect(find.text('Taken at 10:30\u202fAM'), findsOneWidget);
  });

  testWidgets('the late-take question uses Spanish times', (tester) async {
    await pumpMamiro(
      tester,
      at: DateTime(2026, 8, 26, 10, 30),
      locale: const Locale('es', 'ES'),
    );

    await tester.tap(find.text('Tomar').first);
    await pumpAppFrames(tester);
    expect(find.text('¿Cuándo tomaste Lisinopril?'), findsOneWidget);
    expect(find.text('Ahora'), findsOneWidget);
    expect(find.text('10:30'), findsOneWidget);

    await tester.tap(find.text('A su hora'));
    await pumpAppFrames(tester);
    expect(find.text('Tomada a las 8:00'), findsOneWidget);
  });

  for (final (hour, minute, expected, adjusted) in [
    ('9', '15', '9:15\u202fAM', false),
    ('7', '00', '8:00\u202fAM', true),
    ('11', '00', '10:30\u202fAM', true),
  ]) {
    testWidgets('another time $hour:$minute records $expected', (tester) async {
      await pumpMamiro(tester, at: DateTime(2026, 8, 26, 10, 30));
      await tester.tap(find.text('Take').first);
      await pumpAppFrames(tester);
      await tester.tap(find.text('Another time…'));
      await pumpAppFrames(tester);
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await pumpAppFrames(tester);
      await tester.enterText(find.byType(TextFormField).at(0), hour);
      await tester.enterText(find.byType(TextFormField).at(1), minute);
      await tester.tap(find.text('OK'));
      await pumpAppFrames(tester);

      expect(find.text('Taken at $expected'), findsOneWidget);
      if (adjusted) {
        expect(
          find.text(
            'Set to $expected: it must be between the scheduled time and now.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(TextButton, 'Undo'));
        await pumpAppFrames(tester);
        expect(find.text('Taken at $expected'), findsNothing);
        expect(find.text('0/5'), findsOneWidget);
      }
    });
  }

  testWidgets('doses within the threshold are taken without asking', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (built) {
            context = built;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final slot = DoseSlot(
      medication: const Medication.sample(),
      scheduledAt: DateTime(2026, 8, 26, 8),
      status: SlotStatus.due,
    );

    final answer = await askTakenAt(
      context,
      slots: [slot],
      now: DateTime(2026, 8, 26, 8, 20),
    );
    await tester.pump();

    expect(answer?.at, isNull);
    expect(answer, isNotNull);
    expect(find.byType(BottomSheet), findsNothing);
  });

  group('alarm permission explanation', () {
    const denied = AlarmAccess(notifications: false, exactTiming: false);

    testWidgets('appears first and Allow asks the system', (tester) async {
      final gateway = FakeAlarmGateway(grantedAccess: denied);
      await pumpMamiro(tester, alarmGateway: gateway);

      expect(find.text('So Mamiro rings on time'), findsOneWidget);
      expect(gateway.notificationRequests, 0);

      gateway.grantedAccess = const AlarmAccess(
        notifications: true,
        exactTiming: false,
      );
      await tester.tap(find.text('Allow alarms'));
      await pumpAppFrames(tester);

      expect(find.text('So Mamiro rings on time'), findsNothing);
      expect(gateway.notificationRequests, 1);
      expect(gateway.exactTimingRequests, 1);
    });

    testWidgets('Not now asks nothing and does not return', (tester) async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final gateway = FakeAlarmGateway(grantedAccess: denied);
      await pumpMamiro(tester, alarmGateway: gateway, database: database);

      await tester.tap(find.text('Not now'));
      await pumpAppFrames(tester);
      expect(find.text('So Mamiro rings on time'), findsNothing);
      expect(gateway.notificationRequests, 0);

      // Restart on the same storage.
      await tester.pumpWidget(const SizedBox.shrink());
      final restarted = FakeAlarmGateway(grantedAccess: denied);
      await pumpMamiro(tester, alarmGateway: restarted, database: database);

      expect(find.text('So Mamiro rings on time'), findsNothing);
      expect(restarted.notificationRequests, 0);
    });

    testWidgets('stays hidden when alarms are already allowed', (tester) async {
      final gateway = FakeAlarmGateway(
        grantedAccess: const AlarmAccess(
          notifications: true,
          exactTiming: false,
        ),
      );
      await pumpMamiro(tester, alarmGateway: gateway);

      expect(find.text('So Mamiro rings on time'), findsNothing);
      expect(gateway.notificationRequests, 0);
      expect(gateway.exactTimingRequests, 0);
    });

    testWidgets('reads in Spanish', (tester) async {
      await pumpMamiro(
        tester,
        alarmGateway: FakeAlarmGateway(grantedAccess: denied),
        locale: const Locale('es', 'ES'),
      );

      expect(find.text('Para que Mamiro suene a tiempo'), findsOneWidget);
      expect(find.text('Permitir alarmas'), findsOneWidget);
      expect(find.text('Ahora no'), findsOneWidget);
    });
  });

  testWidgets('taking the 20:00 dose at 7:00 asks first', (tester) async {
    await pumpMamiro(tester);
    expect(find.text('0/5'), findsOneWidget);

    // The fourth dose on screen is Lisinopril at 20:00, under Later today.
    await tester.tap(find.byTooltip('More actions').at(3));
    await pumpAppFrames(tester);
    await tester.tap(find.text('Take now'));
    await pumpAppFrames(tester);

    expect(find.text('Take Lisinopril now?'), findsOneWidget);
    expect(find.text("It's scheduled for 8:00\u202fPM."), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await pumpAppFrames(tester);

    expect(find.text('Take Lisinopril now?'), findsNothing);
    expect(find.text('0/5'), findsOneWidget);

    await tester.tap(find.byTooltip('More actions').at(3));
    await pumpAppFrames(tester);
    await tester.tap(find.text('Take now'));
    await pumpAppFrames(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Take now'));
    await pumpAppFrames(tester);

    expect(find.text('1/5'), findsOneWidget);
  });

  testWidgets('taking all 8:00 doses at 7:30 needs no confirmation', (
    tester,
  ) async {
    await pumpMamiro(tester, at: DateTime(2026, 8, 26, 7, 30));

    await tester.tap(find.text('Take all (3)'));
    await pumpAppFrames(tester);

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('3/5'), findsOneWidget);
  });
}
