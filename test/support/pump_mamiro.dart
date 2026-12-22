import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mamiro/app.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/data/demo_cabinet.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/data/repository.dart';
import 'package:mamiro/services/alarm_gateway.dart';
import 'package:mamiro/services/app_providers.dart';

import 'fake_alarm_gateway.dart';

/// Use production text metrics when checking wrapping and overflow.
Future<void> loadMamiroFonts() async {
  final fonts = FontLoader('PlusJakartaSans');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    fonts.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$weight.ttf'));
  }
  await fonts.load();
}

Future<void> pumpAppFrames(WidgetTester tester) async {
  for (var frame = 0; frame < 5; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> pumpMamiro(
  WidgetTester tester, {
  DateTime? at,
  Clock? clock,
  List<Medication>? demo,
  bool fresh = false,
  bool settleLaunch = true,
  Stream<DateTime>? timeStream,
  Size size = const Size(1200, 2400),
  FakeAlarmGateway? alarmGateway,
  Locale? locale,
  DateTime? startedOn,
  AppDatabase? database,
}) async {
  if (locale != null) {
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  }
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final now = at ?? DateTime(2026, 8, 26, 7);
  // Unique ids: several writes in one test must not collide.
  var nextId = 0;
  // Passing a database simulates a restart: same storage, new app.
  final db = database ?? AppDatabase(NativeDatabase.memory());
  if (database == null) addTearDown(db.close);
  final repository = MamiroRepository(db);
  final firstLaunch = switch (await repository.initialize(
    demo: fresh ? null : demo ?? demoCabinet(),
    now: startedOn ?? DateTime(2026, 8, 20),
  )) {
    Ok(:final value) => value,
    Err(:final failure) => fail('Initialization failed: ${failure.code}'),
  };
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        mamiroRepositoryProvider.overrideWithValue(repository),
        clockProvider.overrideWithValue(clock ?? Clock.fixed(now)),
        idGeneratorProvider.overrideWithValue(() => 'widget-${nextId++}'),
        alarmGatewayProvider.overrideWithValue(
          alarmGateway ?? FakeAlarmGateway(),
        ),
        if (timeStream == null)
          currentMinuteProvider.overrideWithValue(AsyncData(now))
        else
          currentMinuteProvider.overrideWith((ref) => timeStream),
      ],
      child: MamiroApp(firstLaunch: firstLaunch),
    ),
  );
  if (settleLaunch) {
    await tester.pump(const Duration(milliseconds: 800));
    await pumpAppFrames(tester);
  }
}
