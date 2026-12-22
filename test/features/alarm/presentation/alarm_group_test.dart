import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/features/alarm/presentation/alarm_overlay.dart';
import 'package:mamiro/features/alarm/presentation/widgets/alarm_group_strip.dart';

import '../../../support/fake_alarm_gateway.dart';
import '../../../support/pump_mamiro.dart';

Medication _med(String name, {int minute = 480}) => Medication(
  id: name,
  name: name,
  dosage: '25 mg',
  notes: 'Con el desayuno',
  shape: PillShape.tablet,
  color: PillColor.sage,
  timesMinutes: [minute],
  daysOfWeek: const [],
  quantity: 7,
  refillThreshold: 2,
);

final _morning = DateTime(2026, 8, 26, 8);
Finder _alarm(String label) =>
    find.descendant(of: find.byType(AlarmOverlay), matching: find.text(label));

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(_alarm(label).hitTestable().first);
  await pumpAppFrames(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadMamiroFonts);

  testWidgets('Large Spanish test alarms show the full title and stop action', (
    tester,
  ) async {
    final opens = StreamController<void>();
    addTearDown(opens.close);
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    await pumpMamiro(
      tester,
      locale: const Locale('es'),
      size: const Size(390, 844),
      demo: [_med('Muestra A con un nombre muy largo')],
      alarmGateway: FakeAlarmGateway()..testAlarmOpens = opens.stream,
    );
    opens.add(null);
    await pumpAppFrames(tester);
    final title = tester.renderObject<RenderParagraph>(
      _alarm('Alarma de prueba'),
    );
    expect(title.didExceedMaxLines, isFalse);
    final stop = _alarm('Finalizar prueba');
    expect(stop.hitTestable(), findsOneWidget);
    final initial = tester.getRect(stop);
    expect(initial.bottom, lessThanOrEqualTo(844 - 34));
    await tester.drag(_alarm('Alarma de prueba'), const Offset(0, -400));
    await pumpAppFrames(tester);
    expect(tester.getRect(stop), initial);
    await _tap(tester, 'Finalizar prueba');
    expect(stop, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'A returning snooze never gets added to a confirmation already open',
    (tester) async {
      var now = _morning;
      await pumpMamiro(
        tester,
        at: now,
        clock: Clock(() => now),
        demo: [_med('Alfa'), _med('Beta'), _med('Gamma')],
      );
      await _tap(tester, 'Snooze 10 min');
      await _tap(tester, 'Log all 2 doses');
      expect(_alarm('Confirm 2 doses'), findsOneWidget);
      now = _morning.add(const Duration(minutes: 10));
      await tester.pump(const Duration(minutes: 10));
      await pumpAppFrames(tester);
      expect(find.byType(BottomSheet), findsNothing);
      expect(_alarm('3 pending'), findsOneWidget);
      expect(_alarm('Log all 3 doses'), findsOneWidget);
      expect(_alarm('Taken'), findsNothing);
    },
  );

  testWidgets(
    'Selecting and snoozing one dose leaves only the other due doses in the review',
    (tester) async {
      var now = _morning;
      await pumpMamiro(
        tester,
        at: now,
        clock: Clock(() => now),
        size: const Size(393, 852),
        locale: const Locale('es'),
        demo: [_med('Alfa'), _med('Beta'), _med('Gamma')],
      );
      await _tap(tester, 'Beta');
      expect(_alarm('Ya tomé Beta'), findsOneWidget);
      await _tap(tester, 'Posponer 10 min');
      expect(_alarm('Ya tomé Alfa'), findsOneWidget);
      await _tap(tester, 'Registrar las 2 juntas');
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Beta'),
        ),
        findsNothing,
      );
      await _tap(tester, 'Confirmar las 2 tomas');
      expect(_alarm('Hora de tu toma'), findsNothing);
      final snoozed = find.text('Pospuesta hasta las 8:10');
      expect(snoozed, findsOneWidget);
      expect(
        tester.widget<Text>(snoozed).overflow,
        isNot(TextOverflow.ellipsis),
      );
      now = _morning.add(const Duration(minutes: 10));
      await tester.pump(const Duration(minutes: 10));
      await pumpAppFrames(tester);
      expect(_alarm('Toma pospuesta'), findsOneWidget);
      expect(_alarm('Programada a las 8:00'), findsOneWidget);
      expect(_alarm('Ya tomé Beta'), findsOneWidget);
      expect(_alarm('Tomada'), findsNWidgets(2));
      expect(_alarm('Registrar las 3 juntas'), findsNothing);
      await _tap(tester, 'Omitir');
      expect(find.byType(AlarmGroupStrip), findsNothing);
    },
  );

  testWidgets(
    'The confirmation is cancellable and cannot log a different time',
    (tester) async {
      await pumpMamiro(
        tester,
        at: _morning.add(const Duration(minutes: 5)),
        demo: [_med('Alfa'), _med('Beta'), _med('Gamma', minute: 485)],
      );
      await _tap(tester, 'Log all 2 doses');
      expect(_alarm('Gamma'), findsNothing);
      await tester.binding.handlePopRoute();
      await pumpAppFrames(tester);
      expect(find.byType(BottomSheet), findsNothing);
      expect(_alarm('2 pending'), findsOneWidget);
      await _tap(tester, 'Log all 2 doses');
      await _tap(tester, 'Confirm 2 doses');
      expect(_alarm('Gamma'), findsOneWidget);
      expect(find.byType(AlarmGroupStrip), findsNothing);
      await _tap(tester, 'Take now');
      expect(_alarm('Dose due'), findsNothing);
    },
  );

  testWidgets(
    'The active group crosses midnight until the last due dose is handled',
    (tester) async {
      await pumpMamiro(
        tester,
        at: DateTime(2026, 8, 27, 0, 5),
        demo: [
          _med('Alfa', minute: 1430),
          _med('Beta', minute: 1430),
          _med('Gamma', minute: 1),
        ],
      );
      expect(_alarm('2 pending'), findsOneWidget);
      expect(_alarm('Scheduled 15 min ago'), findsOneWidget);
      await _tap(tester, 'Skip');
      expect(_alarm('Skipped'), findsOneWidget);
      await _tap(tester, 'I took Beta');
      expect(_alarm('Gamma'), findsOneWidget);
    },
  );

  testWidgets(
    'Large groups support list selection and keep the group action above Undo',
    (tester) async {
      await pumpMamiro(
        tester,
        at: _morning,
        size: const Size(393, 852),
        demo: [
          for (final letter in ['A', 'B', 'C', 'D', 'E']) _med(letter),
        ],
      );
      await _tap(tester, 'See all 5');
      await _tap(tester, 'E');
      expect(_alarm('I took E'), findsOneWidget);
      await _tap(tester, 'I took E');
      expect(_alarm('Undo'), findsOneWidget);
      await _tap(tester, 'Log all 4 doses');
      expect(_alarm('Confirm 4 doses'), findsOneWidget);
    },
  );

  testWidgets(
    'Text at 200 percent and long names are scrollable on a short phone',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpMamiro(
        tester,
        at: _morning,
        size: const Size(320, 568),
        locale: const Locale('es'),
        demo: [
          for (var i = 1; i <= 5; i++)
            _med('Medicina con un nombre extenso $i'),
        ],
      );
      await tester.ensureVisible(_alarm('Ver las 5'));
      await pumpAppFrames(tester);
      await _tap(tester, 'Ver las 5');
      expect(_alarm('Elige una medicina'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await pumpAppFrames(tester);
      await tester.ensureVisible(_alarm('Registrar las 5 juntas'));
      await pumpAppFrames(tester);
      await _tap(tester, 'Registrar las 5 juntas');
      expect(_alarm('¿Ya tomaste las 5?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'A failed group cannot leave partial events or inventory changes',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await pumpMamiro(
        tester,
        at: _morning,
        database: db,
        demo: [_med('Alfa'), _med('Beta')],
      );
      await db.customStatement("""
      CREATE TRIGGER fail_second BEFORE INSERT ON dose_events
      WHEN NEW.medication_id = 'Beta'
      BEGIN SELECT RAISE(ABORT, 'fail second dose'); END;
    """);
      await _tap(tester, 'Log all 2 doses');
      await _tap(tester, 'Confirm 2 doses');
      await pumpAppFrames(tester);
      expect(_alarm('2 pending'), findsOneWidget);
      expect(await db.select(db.doseEvents).get(), isEmpty);
      final meds = await db.select(db.medications).get();
      expect(meds.map((m) => m.quantity), [7, 7]);
      expect(_alarm('That change could not be saved.'), findsOneWidget);
    },
  );
}
