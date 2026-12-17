import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/core/app_settings.dart';
import 'package:mamiro/data/demo_cabinet.dart';
import 'package:mamiro/services/foreground_alarm_feedback.dart';

import '../../../support/fake_alarm_gateway.dart';
import '../../../support/pump_mamiro.dart';

const _tone = MethodChannel('mamiro/alarm_tone');

List<String> _captureFeedback(WidgetTester tester, {bool failSound = false}) {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger
    ..setMockMethodCallHandler(_tone, (call) async {
      calls.add(call.method);
      if (failSound && call.method == 'play') {
        throw PlatformException(code: 'alarm_tone');
      }
      return null;
    })
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        calls.add(call.arguments == null ? 'vibrate' : 'impact');
      }
      return null;
    });
  return calls;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadMamiroFonts);
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('iOS repeats while visible and stops on exit or finish', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final opens = StreamController<void>();
    addTearDown(opens.close);
    await pumpMamiro(
      tester,
      locale: const Locale('es'),
      demo: const [],
      alarmGateway: FakeAlarmGateway()..testAlarmOpens = opens.stream,
    );
    final calls = _captureFeedback(tester);
    opens.add(null);
    await pumpAppFrames(tester);
    const pulse = ['play', 'vibrate'];
    expect(calls, pulse);
    await tester.pump(const Duration(seconds: 2));
    expect(calls, [...pulse, ...pulse]);

    calls.clear();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 4));
    expect(calls, ['stop']);

    calls.clear();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpAppFrames(tester);
    expect(calls, pulse);
    await tester.tap(find.text('Finalizar prueba'));
    await pumpAppFrames(tester);
    await tester.pump(const Duration(seconds: 4));
    expect(calls, [...pulse, 'stop']);
  }, variant: ios);

  testWidgets(
    'a due dose hands off to iOS while inactive and stops on snooze',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final gateway = FakeAlarmGateway();
      final calls = _captureFeedback(tester);
      await pumpMamiro(
        tester,
        at: DateTime(2026, 8, 26, 8),
        demo: [demoCabinet().first],
        alarmGateway: gateway,
      );
      expect(calls, ['play', 'vibrate']);
      expect(gateway.dismissals, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(seconds: 4));
      expect(calls.last, 'stop');
      expect(gateway.dismissals, 1);
      calls.clear();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpAppFrames(tester);
      expect(calls, ['play', 'vibrate']);
      expect(gateway.dismissals, 2);
      await tester.tap(find.text('Snooze 10 min').hitTestable().first);
      await pumpAppFrames(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(calls, ['play', 'vibrate', 'stop']);
    },
    variant: ios,
  );

  testWidgets(
    'Android uses the native alarm player and stops without another pulse',
    (tester) async {
      final calls = _captureFeedback(tester);
      ForegroundAlarmFeedback()
        ..pulse(AppSettings.defaults.copyWith(sound: false))
        ..pulse(AppSettings.defaults.copyWith(vibration: false))
        ..pulse(AppSettings.defaults)
        ..stop()
        ..stop();
      await tester.pump();
      expect(calls, ['impact', 'play', 'play', 'impact', 'stop']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('iOS respects independent audio and vibration settings', (
    tester,
  ) async {
    final calls = _captureFeedback(tester);
    ForegroundAlarmFeedback()
      ..pulse(AppSettings.defaults.copyWith(sound: false, vibration: false))
      ..pulse(AppSettings.defaults.copyWith(sound: false))
      ..pulse(AppSettings.defaults.copyWith(vibration: false))
      ..stop()
      ..stop();
    await tester.pump();
    expect(calls, ['vibrate', 'play', 'stop']);
  }, variant: ios);

  testWidgets('iOS still vibrates if the player fails', (tester) async {
    final calls = _captureFeedback(tester, failSound: true);
    ForegroundAlarmFeedback()
      ..pulse(AppSettings.defaults)
      ..stop();
    await tester.pump();
    expect(calls, ['play', 'vibrate', 'stop']);
  }, variant: ios);
}
