import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/features/splash/presentation/mimo_splash.dart';
import 'package:mamiro/features/splash/presentation/splash_scene.dart';

import '../../../support/pump_mamiro.dart';

void main() {
  test('Local launch time selects the scene up to the minute', () {
    for (final (hour, minute, scene) in [
      (0, 0, SplashScene.rest),
      (4, 59, SplashScene.rest),
      (5, 0, SplashScene.sunrise),
      (11, 59, SplashScene.sunrise),
      (12, 0, SplashScene.orbit),
      (19, 59, SplashScene.orbit),
      (20, 0, SplashScene.rest),
      (23, 59, SplashScene.rest),
    ]) {
      final now = DateTime(2026, 8, 26, hour, minute);
      expect(SplashScene.forLaunch(now: now, firstLaunch: false), scene);
      expect(
        SplashScene.forLaunch(now: now, firstLaunch: true),
        SplashScene.wink,
      );
    }
  });

  testWidgets('Only the first launch winks, even when welcome is unfinished', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final splash = find.byType(MimoSplash);
    for (final scene in [SplashScene.wink, SplashScene.sunrise]) {
      await pumpMamiro(tester, fresh: true, database: db, settleLaunch: false);
      expect(tester.widget<MimoSplash>(splash).scene, scene);
      await tester.pump(const Duration(milliseconds: 400));
      expect(splash, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(splash, findsNothing);
      expect(find.text('Explore Mamiro'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('A ringing alarm bypasses the splash immediately', (
    tester,
  ) async {
    await pumpMamiro(
      tester,
      at: DateTime(2026, 8, 26, 8, 5),
      settleLaunch: false,
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(find.byType(MimoSplash), findsNothing);
    expect(find.text('I took Lisinopril').hitTestable(), findsOneWidget);
  });

  testWidgets('A tap dismisses the scene without opening a medicine', (
    tester,
  ) async {
    await pumpMamiro(
      tester,
      settleLaunch: false,
      at: DateTime(2026, 8, 26, 15),
      demo: const [],
      size: const Size(700, 320),
    );
    expect(
      tester.widget<MimoSplash>(find.byType(MimoSplash)).scene,
      SplashScene.orbit,
    );
    await tester.tap(find.byType(MimoSplash));
    await tester.pump();
    expect(find.byType(MimoSplash), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('The orbit splash restores dark system icons on the pale sky', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    await pumpMamiro(
      tester,
      settleLaunch: false,
      at: DateTime(2026, 8, 26, 15),
      demo: const [],
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.dark);
    await tester.pump(const Duration(milliseconds: 500));
    await pumpAppFrames(tester);
    expect(find.byType(MimoSplash), findsNothing);
    expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.light);
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
  });

  testWidgets('A paused launch does not replay on resume', (tester) async {
    await pumpMamiro(
      tester,
      settleLaunch: false,
      at: DateTime(2026, 8, 26, 23),
      demo: const [],
    );
    expect(
      tester.widget<MimoSplash>(find.byType(MimoSplash)).scene,
      SplashScene.rest,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byType(MimoSplash), findsNothing);
    // Let Drift close the queries replaced during the refresh on resume.
    await tester.pump(Duration.zero);
  });

  testWidgets('Reduced motion leaves the app accessible immediately', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpMamiro(tester, fresh: true, settleLaunch: false);
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(Image), findsNothing);
    expect(find.text('Explore Mamiro').hitTestable(), findsOneWidget);
  });
}
