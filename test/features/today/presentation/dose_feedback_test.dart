import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/core/theme_choice.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/features/today/presentation/today_screen.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/services/app_providers.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/mamiro_theme.dart';

import '../../../support/fake_alarm_gateway.dart';
import '../../../support/pump_mamiro.dart';

void main() {
  for (final grouped in [false, true]) {
    testWidgets(
      'Failed ${grouped ? 'group' : 'dose'} stays pending and retries at the selected time',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await pumpMamiro(
          tester,
          database: db,
          at: DateTime(2026, 8, 26, 10, 30),
        );
        // Fail the second insert in a group to check that the first is rolled back.
        await db.customStatement('''
        CREATE TRIGGER reject_dose BEFORE INSERT ON dose_events
        WHEN (SELECT count(*) FROM dose_events) = ${grouped ? 1 : 0}
        BEGIN SELECT RAISE(ABORT, 'temporary failure'); END;
      ''');
        await tester.tap(find.text(grouped ? 'Take all (3)' : 'Take').first);
        await pumpAppFrames(tester);
        await tester.tap(find.text('On time'));
        await pumpAppFrames(tester);
        expect(find.text('Not saved'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(find.text('0/5'), findsOneWidget);
        expect(await db.select(db.doseEvents).get(), isEmpty);
        await db.customStatement('DROP TRIGGER reject_dose');
        final retry = find.text(grouped ? 'Retry all 3' : 'Retry');
        await tester.tap(retry);
        await tester.tap(retry);
        await pumpAppFrames(tester);
        expect(retry, findsNothing);
        final count = grouped ? 3 : 1;
        expect(find.text('Taken at 8:00\u202fAM'), findsNWidgets(count));
        expect(await db.select(db.doseEvents).get(), hasLength(count));
        await tester.tap(find.text(grouped ? 'Undo all 3' : 'Undo'));
        await pumpAppFrames(tester);
        expect(find.text('0/5'), findsOneWidget);
      },
    );
  }
  testWidgets('Mimo offers a way to add a medicine from both empty tabs', (
    tester,
  ) async {
    await pumpMamiro(
      tester,
      demo: const [],
      locale: const Locale('es'),
      size: const Size(360, 740),
    );
    for (final tab in ['Hoy', 'Medicinas']) {
      await tester.tap(find.byTooltip(tab));
      await pumpAppFrames(tester);
      expect(find.text('Tu primera medicina'), findsOneWidget);
      expect(
        find.image(const AssetImage('assets/splash/sunrise.webp')),
        findsOneWidget,
      );
    }
    await tester.tap(find.text('Añadir medicamento'));
    await pumpAppFrames(tester);
    expect(find.text('Nuevo medicamento'), findsOneWidget);
  });

  testWidgets('Storage failure on Today does not claim nothing is scheduled', (
    tester,
  ) async {
    final now = DateTime(2026, 8, 26, 10, 30);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          medicationsProvider.overrideWith(
            (ref) => Stream.value(const Err(StorageUnavailable())),
          ),
          doseEventsProvider.overrideWith((ref) => Stream.value(const Ok([]))),
          settingsProvider.overrideWith(
            (ref) => Stream.value(const Err(StorageUnavailable())),
          ),
          clockProvider.overrideWithValue(Clock.fixed(now)),
          currentMinuteProvider.overrideWithValue(AsyncData(now)),
          alarmGatewayProvider.overrideWithValue(FakeAlarmGateway()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: mamiroTheme(MamiroColors.of(ThemeChoice.nightApricot)),
          home: const Scaffold(body: TodayScreen()),
        ),
      ),
    );
    await pumpAppFrames(tester);
    expect(find.text('Storage is temporarily unavailable.'), findsOneWidget);
    expect(find.text('Nothing scheduled today.'), findsNothing);
  });

  testWidgets('Double-tapping Take on a late dose opens only one sheet', (
    tester,
  ) async {
    await pumpMamiro(tester, at: DateTime(2026, 8, 26, 10, 30));
    final take = find.widgetWithText(FilledButton, 'Take').first;
    final button = tester.widget<FilledButton>(take);
    button.onPressed!();
    button.onPressed!();
    await pumpAppFrames(tester);
    expect(find.text('On time'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await pumpAppFrames(tester);
    expect(find.text('On time'), findsNothing);
  });
}
