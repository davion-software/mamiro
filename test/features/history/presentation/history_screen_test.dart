import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/core/dose_event.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/data/demo_cabinet.dart';
import 'package:mamiro/data/repository.dart';
import 'package:mamiro/features/history/presentation/widgets/week_summary.dart';

import '../../../support/pump_mamiro.dart';

Future<void> _openHistory(WidgetTester tester, {bool spanish = false}) async {
  await tester.tap(find.byTooltip(spanish ? 'Historial' : 'History'));
  await pumpAppFrames(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Use the app's text metrics when checking how many doses fit on screen.
  setUpAll(loadMamiroFonts);

  testWidgets('Spanish date and headings fit at maximum iOS text size', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpMamiro(
      tester,
      demo: const [],
      locale: const Locale('es'),
      size: const Size(390, 844),
      at: DateTime(2026, 12, 16, 15),
    );
    await _openHistory(tester, spanish: true);
    final range = tester.renderObject<RenderParagraph>(
      find.text('10 – 16 de diciembre'),
    );
    expect(range.didExceedMaxLines, isFalse);
    final title = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(WeekSummary),
        matching: find.text('Historial'),
      ),
    );
    final boxes = title.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: 'Historial'.length),
    );
    expect(boxes.map((box) => box.top).toSet(), hasLength(1));
    await tester.tap(find.byTooltip('Ajustes'));
    await pumpAppFrames(tester);
    expect(find.text('Avisos activos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'selecting a day shows all five doses grouped by scheduled time',
    (tester) async {
      await pumpMamiro(
        tester,
        locale: const Locale('es'),
        size: const Size(393, 852),
      );
      await _openHistory(tester, spanish: true);
      expect(find.text('20 – 26 de agosto'), findsOneWidget);
      expect(find.text('Hoy, 26 de agosto'), findsOneWidget);
      expect(find.text('Pendiente'), findsNWidgets(5));
      expect(find.text('8:00'), findsOneWidget);
      expect(find.text('Lisinopril'), findsNWidgets(2));

      await tester.tap(find.text('23'));
      await pumpAppFrames(tester);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Domingo, 23 de agosto'), findsOneWidget);
      expect(find.text('Sin tomar'), findsNWidgets(5));
      expect(find.text('21:00').hitTestable(), findsOneWidget);
      expect(find.text('Pendiente'), findsNothing);
      await tester.tap(find.byTooltip('Medicinas'));
      await pumpAppFrames(tester);
      await _openHistory(tester, spanish: true);
      expect(find.text('Domingo, 23 de agosto'), findsOneWidget);
      await tester.tap(find.text('26'));
      await pumpAppFrames(tester);
      expect(find.text('Pendiente'), findsNWidgets(5));
    },
  );

  testWidgets(
    'retiring a medication preserves past outcomes only until reset',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = MamiroRepository(db);
      final day = DateTime(2026, 8, 26);
      final med = demoCabinet().first.copyWith(
        timesMinutes: [480, 540, 600, 720, 900],
      );
      await pumpMamiro(
        tester,
        database: db,
        demo: [med],
        startedOn: day,
        at: DateTime(2026, 8, 26, 21),
      );
      for (final (hour, action) in [
        (8, DoseAction.taken),
        (9, DoseAction.skipped),
      ]) {
        final at = day.add(Duration(hours: hour));
        expect(
          await repo.recordDose(
            DoseEvent(
              id: 'event-$hour',
              medicationId: med.id,
              medicationName: med.name,
              scheduledAt: at,
              at: at,
              action: action,
            ),
            decrementQuantity: false,
          ),
          isA<Ok<void, StorageFailure>>(),
        );
      }
      expect(
        await repo.softDeleteMedication(med.id, DateTime(2026, 8, 26, 12, 30)),
        isA<Ok<void, StorageFailure>>(),
      );
      await pumpAppFrames(tester);
      await _openHistory(tester);
      expect(find.text('1 taken'), findsOneWidget);
      expect(find.text('1 skipped'), findsOneWidget);
      expect(find.text('1 missed'), findsOneWidget);
      expect(find.text(med.name), findsNWidgets(3));
      expect(await repo.clearAll(), isA<Ok<void, StorageFailure>>());
      await pumpAppFrames(tester);
      expect(find.text('No doses to count yet.'), findsOneWidget);
    },
  );

  testWidgets('weekly totals exclude pending doses and keep the action log', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await pumpMamiro(tester, database: db, startedOn: DateTime(2026, 8, 25));
    final repository = MamiroRepository(db);
    for (final (id, name, action, minute) in [
      ('demo-omega-3', 'Omega-3', DoseAction.snoozed, 1),
      ('demo-omega-3', 'Omega-3', DoseAction.taken, 9),
      ('demo-lisinopril', 'Lisinopril', DoseAction.skipped, 3),
    ]) {
      expect(
        await repository.recordDose(
          DoseEvent(
            id: 'event-$minute',
            medicationId: id,
            medicationName: name,
            scheduledAt: DateTime(2026, 8, 25, 8),
            at: DateTime(2026, 8, 25, 8, minute),
            action: action,
            snoozeUntil: action == DoseAction.snoozed
                ? DateTime(2026, 8, 25, 8, 8)
                : null,
          ),
          decrementQuantity: false,
        ),
        isA<Ok<void, StorageFailure>>(),
      );
    }
    await _openHistory(tester);
    expect(find.text('20%'), findsOneWidget);
    expect(find.text('1 taken'), findsOneWidget);
    expect(find.text('1 skipped'), findsOneWidget);
    expect(find.text('3 missed'), findsOneWidget);
    await tester.tap(find.text('25'));
    await pumpAppFrames(tester);
    expect(find.text('Taken at 8:09\u202fAM'), findsOneWidget);
    expect(find.text('Skipped at 8:03\u202fAM'), findsOneWidget);
    expect(find.text('Missed'), findsNWidgets(3));
    expect(find.textContaining('Snoozed at'), findsNothing);
    await tester.tap(find.text('Recent log'));
    await pumpAppFrames(tester);
    expect(find.textContaining('Snoozed at 8:01\u202fAM'), findsOneWidget);
  });

  testWidgets(
    'days before installation are empty, and today follows midnight',
    (tester) async {
      final ticks = StreamController<DateTime>();
      addTearDown(ticks.close);
      final start = DateTime(2026, 12, 31, 7);
      await pumpMamiro(
        tester,
        at: start,
        startedOn: start,
        timeStream: ticks.stream,
      );
      await _openHistory(tester);
      expect(find.text('Today, December 31'), findsOneWidget);
      await tester.tap(find.text('30'));
      await pumpAppFrames(tester);
      expect(find.text('No doses were scheduled.'), findsOneWidget);
      await tester.tap(find.text('31'));
      await pumpAppFrames(tester);
      ticks.add(DateTime(2027, 1, 1, 7));
      await pumpAppFrames(tester);
      expect(find.text('Today, January 1'), findsOneWidget);
      expect(find.text('Dec 26 – Jan 1'), findsOneWidget);
      expect(find.text('8:00\u202fAM'), findsOneWidget);
    },
  );

  testWidgets(
    'large text on a narrow screen keeps the last group and log reachable',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpMamiro(
        tester,
        size: const Size(320, 568),
        locale: const Locale('es'),
      );
      await _openHistory(tester, spanish: true);
      await tester.scrollUntilVisible(find.text('23'), 180);
      await tester.ensureVisible(find.text('23'));
      await pumpAppFrames(tester);
      await tester.tap(find.text('23'));
      await pumpAppFrames(tester);
      await tester.scrollUntilVisible(find.text('21:00'), 200);
      await tester.scrollUntilVisible(find.text('Registro reciente'), 160);
      expect(find.text('Sin tomar'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
