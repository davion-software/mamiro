import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/data/app_database.dart';
import 'package:mamiro/services/alarm_gateway.dart';

import '../../../support/pump_mamiro.dart';
import '../../../support/fake_alarm_gateway.dart';

Future<void> _start(
  WidgetTester tester,
  FakeAlarmGateway gateway, {
  AppDatabase? database,
  Size size = const Size(393, 852),
}) async {
  await pumpMamiro(
    tester,
    fresh: true,
    locale: const Locale('es'),
    size: size,
    at: DateTime(2026, 8, 26, 7, 30),
    alarmGateway: gateway,
    database: database,
  );
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).first;
  await tester.ensureVisible(target);
  await pumpAppFrames(tester);
  await tester.tap(target);
  await pumpAppFrames(tester);
}

Future<void> _save(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.first, 'Vitamina C');
  await tester.enterText(fields.last, '500 mg');
  FocusManager.instance.primaryFocus?.unfocus();
  await pumpAppFrames(tester);
  await _tap(tester, 'Guardar medicamento');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadMamiroFonts);

  testWidgets(
    'Explore is empty and a test survives restart without recording a dose',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final gateway = FakeAlarmGateway(grantedAccess: AlarmAccess.unknown);
      await _start(tester, gateway, database: db);
      expect(find.text('Añadir mi primera medicina'), findsOneWidget);
      expect(find.text('Permitir notificaciones'), findsNothing);
      await _tap(tester, 'Explorar Mamiro');
      expect(find.text('0 de 3'), findsOneWidget);
      expect(find.text('Vitamina D3'), findsNothing);
      await _tap(tester, 'Probar la alarma');
      await _tap(tester, 'Finalizar prueba');
      await tester.pumpWidget(const SizedBox.shrink());
      await _start(tester, gateway, database: db);
      expect(find.text('Explorar Mamiro'), findsNothing);
      expect(find.text('1 de 3'), findsOneWidget);
      expect(await db.select(db.doseEvents).get(), isEmpty);
      expect(await db.select(db.medications).get(), isEmpty);
      expect(gateway.notificationRequests, 0);
    },
  );

  testWidgets(
    'First save explains the actual reminder and setup ends after the test',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final gateway = FakeAlarmGateway(grantedAccess: AlarmAccess.unknown);
      await _start(tester, gateway, database: db);
      await _tap(tester, 'Añadir mi primera medicina');
      expect(find.text('Nuevo medicamento'), findsOneWidget);
      expect(find.text('Permitir notificaciones'), findsNothing);
      await _save(tester);
      expect(find.text('¿Te avisamos a las 8:00?'), findsOneWidget);
      expect(gateway.notificationRequests, 0);
      gateway.grantedAccess = const AlarmAccess(
        notifications: true,
        exactTiming: false,
      );
      await _tap(tester, 'Permitir notificaciones');
      expect(gateway.notificationRequests, 1);
      expect(gateway.exactTimingRequests, 1);
      expect(find.text('2 de 3'), findsOneWidget);
      await _tap(tester, 'Probar la alarma');
      await _tap(tester, 'Finalizar prueba');
      expect(find.text('Primeros pasos'), findsNothing);
      expect(await db.select(db.doseEvents).get(), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await _start(
        tester,
        FakeAlarmGateway(grantedAccess: AlarmAccess.unknown),
        database: db,
      );
      expect(find.text('Primeros pasos'), findsNothing);
      expect(find.text('Vitamina C'), findsOneWidget);
      expect(find.text('Permitir notificaciones'), findsNothing);
    },
  );

  testWidgets(
    'iOS explains how to find Mamiro if Settings opens on another page',
    (tester) async {
      const hint = 'En Ajustes, busca Mamiro y activa las notificaciones.';
      final gateway = FakeAlarmGateway(grantedAccess: AlarmAccess.unknown);
      await _start(tester, gateway);
      await _tap(tester, 'Explorar Mamiro');
      await _tap(tester, 'Añadir una medicina');
      await _save(tester);
      await _tap(tester, 'Permitir notificaciones');
      expect(find.text(hint), findsOneWidget);
      await _tap(tester, 'Activar avisos');
      expect(gateway.settingsOpened, 1);
      await _tap(tester, 'Ocultar primeros pasos');
      expect(find.text(hint), findsOneWidget);
      await tester.tap(find.byTooltip('Ajustes'));
      await pumpAppFrames(tester);
      expect(find.text(hint), findsOneWidget);
      gateway.grantedAccess = const AlarmAccess(notifications: true);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpAppFrames(tester);
      expect(find.text(hint), findsNothing);
      expect(find.text('Notificaciones activas'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('Defer, retry or hide setup and keep access to the dose', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final gateway = FakeAlarmGateway(grantedAccess: AlarmAccess.unknown);
    await _start(tester, gateway, database: db);
    await _tap(tester, 'Explorar Mamiro');
    await _tap(tester, 'Añadir una medicina');
    await _save(tester);
    await _tap(tester, 'Ahora no');
    expect(gateway.notificationRequests, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await _start(tester, gateway, database: db);
    expect(find.text('Permitir notificaciones'), findsNothing);
    expect(find.text('1 de 3'), findsOneWidget);
    expect(find.text('Tomar'), findsOneWidget);
    await _tap(tester, 'Activar avisos');
    expect(gateway.notificationRequests, 1);
    expect(gateway.settingsOpened, 1);
    expect(gateway.exactTimingRequests, 0);
    await _tap(tester, 'Ocultar primeros pasos');
    expect(find.text('Primeros pasos'), findsNothing);
    expect(
      find.text('Las alarmas no sonarán con la app cerrada'),
      findsOneWidget,
    );
  });

  testWidgets('Large text on a narrow screen keeps exploration reachable', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _start(tester, FakeAlarmGateway(), size: const Size(320, 568));
    await _tap(tester, 'Explorar Mamiro');
    expect(find.text('Primeros pasos'), findsOneWidget);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -640),
    );
    await pumpAppFrames(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Backing out of the editor leaves Today empty without prompting',
    (tester) async {
      final gateway = FakeAlarmGateway(grantedAccess: AlarmAccess.unknown);
      await pumpMamiro(
        tester,
        fresh: true,
        locale: const Locale('en'),
        size: const Size(390, 844),
        alarmGateway: gateway,
      );
      await _tap(tester, 'Add my first medicine');
      expect(find.text('Save medication'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await pumpAppFrames(tester);
      expect(find.text('0 of 3'), findsOneWidget);
      expect(find.text('Allow notifications'), findsNothing);
      expect(gateway.notificationRequests, 0);
    },
  );

  testWidgets('Already authorized notifications skip the primer after saving', (
    tester,
  ) async {
    final gateway = FakeAlarmGateway();
    await _start(tester, gateway);
    await _tap(tester, 'Añadir mi primera medicina');
    await _save(tester);
    expect(find.text('Permitir notificaciones'), findsNothing);
    expect(find.text('2 de 3'), findsOneWidget);
    expect(gateway.notificationRequests, 0);
  });
}
