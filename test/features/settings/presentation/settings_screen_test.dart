import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/data/demo_cabinet.dart';
import 'package:mamiro/features/alarm/presentation/alarm_overlay.dart';
import 'package:mamiro/services/alarm_gateway.dart';

import '../../../support/pump_mamiro.dart';
import '../../../support/fake_alarm_gateway.dart';

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).hitTestable());
  await pumpAppFrames(tester);
}

Future<void> _settings(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Settings'));
  await pumpAppFrames(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadMamiroFonts);

  testWidgets('rapid changes to independent preferences survive restart', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpMamiro(tester, database: db);
    await _settings(tester);
    // Do not pump between gestures. Drift has not emitted the first write yet.
    await tester.tap(find.text('Sound'));
    await tester.tap(find.text('Vibration'));
    await tester.tap(find.text('15 min'));
    await pumpAppFrames(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpMamiro(tester, database: db);
    await _settings(tester);
    expect(tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value), [
      false,
      false,
      true,
    ]);
    expect(
      find.ancestor(
        of: find.text('15 min'),
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.selected == true,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('alarm switches and snooze duration persist after restart', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpMamiro(tester, database: db);
    await _settings(tester);
    for (final label in ['Sound', 'Vibration', 'Pending doses', '15 min']) {
      await _tap(tester, label);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpMamiro(tester, database: db);
    await _settings(tester);
    expect(tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value), [
      false,
      false,
      false,
    ]);
    final selection = find.ancestor(
      of: find.text('15 min'),
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.selected == true,
      ),
    );
    expect(selection, findsOneWidget);
  });

  testWidgets('test sheet starts an in-app alarm only after choosing now', (
    tester,
  ) async {
    await pumpMamiro(tester);
    await _settings(tester);
    await _tap(tester, 'Test');
    expect(find.byType(BottomSheet), findsOneWidget);
    await _tap(tester, 'Test alarm now');
    expect(find.byType(BottomSheet), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AlarmOverlay),
        matching: find.text('Test alarm'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'opening a scheduled test interrupts Settings and can be stopped',
    (tester) async {
      final opens = StreamController<void>();
      addTearDown(opens.close);
      final gateway = FakeAlarmGateway()..testAlarmOpens = opens.stream;
      await pumpMamiro(tester, alarmGateway: gateway);
      await _settings(tester);
      opens.add(null);
      await pumpAppFrames(tester);
      expect(find.text('Stop test'), findsOneWidget);
      await _tap(tester, 'Stop test');
      expect(find.text('Stop test'), findsNothing);
      expect(gateway.visibility, [true, false]);
      opens.add(null);
      await pumpAppFrames(tester);
      await tester.pump(testAlarmDuration);
      await pumpAppFrames(tester);
      expect(find.text('Stop test'), findsNothing);
    },
  );

  testWidgets('a real dose arriving during a test takes priority', (
    tester,
  ) async {
    var now = DateTime(2026, 8, 26, 7, 59, 55);
    final gateway = FakeAlarmGateway()..testAlarmOpens = Stream.value(null);
    await pumpMamiro(
      tester,
      at: now,
      clock: Clock(() => now),
      alarmGateway: gateway,
    );
    expect(find.text('Stop test'), findsOneWidget);
    now = DateTime(2026, 8, 26, 8);
    await tester.pump(const Duration(seconds: 5));
    await pumpAppFrames(tester);
    expect(find.text('Stop test'), findsNothing);
    expect(find.text('Log all 3 doses'), findsOneWidget);
  });

  testWidgets('the closed-app test schedules one OS alarm ten seconds later', (
    tester,
  ) async {
    final gateway = FakeAlarmGateway();
    await pumpMamiro(tester, alarmGateway: gateway);
    await _settings(tester);
    await _tap(tester, 'Test');
    expect(gateway.scheduledTests, isEmpty);
    await _tap(tester, 'Test with the app closed');
    expect(find.byType(BottomSheet), findsNothing);
    expect(gateway.scheduledTests, [DateTime(2026, 8, 26, 7, 0, 10)]);
  });

  testWidgets('notification-only devices open the system settings directly', (
    tester,
  ) async {
    final gateway = FakeAlarmGateway(grantedAccess: AlarmAccess.unknown);
    await pumpMamiro(tester, alarmGateway: gateway);
    await _tap(tester, 'Not now');
    await _settings(tester);
    expect(find.text('Enable notifications'), findsOneWidget);
    await _tap(tester, 'Allow');
    expect(gateway.settingsOpened, 1);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('Android shows exact timing and full-screen access separately', (
    tester,
  ) async {
    final gateway = FakeAlarmGateway(
      grantedAccess: const AlarmAccess(
        notifications: true,
        exactTiming: false,
        fullScreen: true,
      ),
    );
    await pumpMamiro(tester, alarmGateway: gateway);
    await _settings(tester);
    expect(find.text('Alarms may ring late'), findsOneWidget);
    await _tap(tester, 'Review');
    expect(find.text('Full-screen alarms'), findsOneWidget);
    await _tap(tester, 'Allow');
    expect(gateway.exactTimingRequests, 1);
    gateway.grantedAccess = const AlarmAccess(
      notifications: true,
      exactTiming: true,
      fullScreen: false,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpAppFrames(tester);
    expect(find.text('Alarms won’t open in full screen'), findsWidgets);
    await _tap(tester, 'Review');
    await _tap(tester, 'Allow');
    expect(gateway.fullScreenRequests, 1);
    expect(gateway.settingsOpened, 0);
  });

  testWidgets(
    'restoring the demo needs explicit confirmation and can be cancelled',
    (tester) async {
      await pumpMamiro(
        tester,
        demo: [demoCabinet().first.copyWith(name: 'Personal')],
      );
      await _settings(tester);
      await _tap(tester, 'Advanced');
      await _tap(tester, 'Restore demo cabinet');
      expect(
        find.text('Replace your medications and history?'),
        findsOneWidget,
      );
      await _tap(tester, 'Cancel');
      await tester.tap(find.byTooltip('Meds'));
      await pumpAppFrames(tester);
      expect(find.text('Personal'), findsOneWidget);
      await _settings(tester);
      await _tap(tester, 'Advanced');
      await _tap(tester, 'Restore demo cabinet');
      await _tap(tester, 'Replace');
      await tester.tap(find.byTooltip('Meds'));
      await pumpAppFrames(tester);
      expect(find.text('Personal'), findsNothing);
      expect(find.text('4 medications'), findsOneWidget);
    },
  );

  testWidgets('advanced actions stay separate and clearing can be cancelled', (
    tester,
  ) async {
    await pumpMamiro(tester);
    await _settings(tester);
    expect(find.text('Clear all data'), findsNothing);
    await _tap(tester, 'Advanced');
    expect(find.text('Restore demo cabinet'), findsOneWidget);
    await _tap(tester, 'Clear all data');
    expect(find.text('Delete Mamiro data?'), findsOneWidget);
    await _tap(tester, 'Cancel');
    await tester.tap(find.byTooltip('Meds'));
    await pumpAppFrames(tester);
    expect(find.text('4 medications'), findsOneWidget);
  });

  testWidgets(
    'Spanish test alarm uses a localized sample in an empty cabinet',
    (tester) async {
      await pumpMamiro(tester, demo: const [], locale: const Locale('es'));
      await tester.tap(find.byTooltip('Ajustes'));
      await pumpAppFrames(tester);
      await _tap(tester, 'Probar');
      await _tap(tester, 'Probar alarma ahora');
      expect(find.text('Dosis de ejemplo'), findsOneWidget);
      expect(find.text('Test alarm'), findsNothing);
      await _tap(tester, 'Finalizar prueba');
    },
  );

  testWidgets('Spanish deletion dialog names Mamiro and can be cancelled', (
    tester,
  ) async {
    await pumpMamiro(tester, locale: const Locale('es'));
    await tester.tap(find.byTooltip('Ajustes'));
    await pumpAppFrames(tester);
    await _tap(tester, 'Avanzado');
    await _tap(tester, 'Borrar todos los datos');
    expect(find.text('¿Borrar los datos de Mamiro?'), findsOneWidget);
    await _tap(tester, 'Cancelar');
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('Spanish compact layout keeps advanced settings above the nav', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 24);
    addTearDown(tester.view.resetPadding);
    await pumpMamiro(
      tester,
      size: const Size(393, 852),
      locale: const Locale('es'),
    );
    await tester.tap(find.byTooltip('Ajustes'));
    await pumpAppFrames(tester);
    expect(find.text('Avanzado').hitTestable(), findsOneWidget);
    await _tap(tester, 'Tema');
    expect(find.text('Tema de Mamiro'), findsOneWidget);
    await _tap(tester, 'Petróleo y coral');
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Petróleo y coral'), findsOneWidget);
  });

  testWidgets(
    'large text on a small phone keeps settings and sheets scrollable',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpMamiro(
        tester,
        size: const Size(320, 568),
        locale: const Locale('es'),
      );
      await tester.tap(find.byTooltip('Ajustes'));
      await pumpAppFrames(tester);
      await _tap(tester, 'Probar');
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await pumpAppFrames(tester);
      await tester.scrollUntilVisible(find.text('15 min').hitTestable(), 200);
      await pumpAppFrames(tester);
      await _tap(tester, '15 min');
      await tester.scrollUntilVisible(find.text('Avanzado').hitTestable(), 180);
      await pumpAppFrames(tester);
      await _tap(tester, 'Avanzado');
      expect(find.text('Borrar todos los datos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
