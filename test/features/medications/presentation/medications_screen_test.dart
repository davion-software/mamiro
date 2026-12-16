import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/pump_mamiro.dart';

Future<void> _openCabinet(
  WidgetTester tester, {
  Size size = const Size(1200, 2400),
  bool spanish = false,
}) async {
  await pumpMamiro(
    tester,
    size: size,
    locale: spanish ? const Locale('es') : null,
  );
  await tester.tap(find.byTooltip(spanish ? 'Medicinas' : 'Meds'));
  await pumpAppFrames(tester);
}

void main() {
  testWidgets('search spans both groups and clearing it restores the cabinet', (
    tester,
  ) async {
    await _openCabinet(tester);
    expect(find.text('4 medications'), findsOneWidget);
    expect(find.text('Refill soon'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Vitamin D3')).dy,
      lessThan(tester.getTopLeft(find.text('Lisinopril')).dy),
    );

    final search = find.byType(TextField);
    await tester.enterText(search, ' VITAMIN ');
    await pumpAppFrames(tester);
    expect(find.text('Vitamin D3'), findsOneWidget);
    expect(find.text('Lisinopril'), findsNothing);
    await tester.enterText(search, 'omega');
    await pumpAppFrames(tester);
    expect(find.text('Omega-3'), findsOneWidget);
    expect(find.text('Refill soon'), findsNothing);
    expect(find.text('No refills needed'), findsNothing);
    await tester.enterText(search, 'xyz');
    await pumpAppFrames(tester);
    expect(find.text('No matching medications'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await pumpAppFrames(tester);
    await tester.tap(find.byTooltip('Sort Z to A'));
    await pumpAppFrames(tester);
    expect(
      tester.getTopLeft(find.text('Omega-3')).dy,
      lessThan(tester.getTopLeft(find.text('Lisinopril')).dy),
    );
    expect(find.text('Vitamin D3'), findsOneWidget);
  });

  testWidgets(
    'the selected card shows instructions and opens the right editor',
    (tester) async {
      await _openCabinet(tester);
      await tester.tap(find.text('Lisinopril'));
      await pumpAppFrames(tester);
      expect(find.text('20 left'), findsOneWidget);
      expect(find.text('same times each day'), findsOneWidget);
      await tester.tap(find.text('Omega-3'));
      await pumpAppFrames(tester);
      expect(find.text('20 left'), findsNothing);
      expect(find.text('40 left'), findsOneWidget);
      await tester.tap(find.text('Edit'));
      await pumpAppFrames(tester);
      expect(find.text('Edit medication'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        'Omega-3',
      );
      await tester.enterText(find.byType(TextFormField).first, 'Omega edited');
      await tester.tap(find.text('Save'));
      await pumpAppFrames(tester);
      expect(find.text('Omega edited'), findsOneWidget);
      expect(find.text('40 left'), findsOneWidget);
      await tester.tap(find.text('Omega edited'));
      await pumpAppFrames(tester);
      expect(find.text('Edit'), findsNothing);
    },
  );

  testWidgets('restocking updates both tabs and leaves the cabinet open', (
    tester,
  ) async {
    await _openCabinet(tester);
    expect(find.text('8 left'), findsOneWidget);
    await tester.tap(find.text('Restock'));
    await pumpAppFrames(tester);
    final input = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    expect(find.text('38 pills'), findsOneWidget);
    await tester.tap(find.text('10'));
    await tester.pump();
    expect(find.text('18 pills'), findsOneWidget);
    await tester.tap(find.byTooltip('Add one pill'));
    await tester.pump();
    expect(find.text('19 pills'), findsOneWidget);
    await tester.enterText(input, '0');
    await tester.pump();
    await tester.tap(find.text('Add').last);
    await pumpAppFrames(tester);
    expect(find.text('Enter a number greater than zero'), findsOneWidget);
    await tester.enterText(input, '20');
    await tester.pump();
    await tester.tap(find.text('Add 20 pills'));
    await pumpAppFrames(tester);
    expect(find.text('Cabinet'), findsOneWidget);
    expect(find.text('Refill soon'), findsNothing);
    expect(find.text('No refills needed'), findsOneWidget);
    await tester.tap(find.text('Vitamin D3'));
    await pumpAppFrames(tester);
    expect(find.text('28 left'), findsOneWidget);
    await tester.tap(find.byTooltip('Today'));
    await pumpAppFrames(tester);
    expect(find.text('Restock'), findsNothing);
  });

  testWidgets('Large type restock panel cancels without updating inventory', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _openCabinet(tester, size: const Size(320, 568), spanish: true);
    await tester.ensureVisible(find.text('Reponer'));
    await pumpAppFrames(tester);
    await tester.tap(find.text('Reponer'));
    await pumpAppFrames(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('38 pastillas'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await pumpAppFrames(tester);
    expect(find.text('Quedan 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large Spanish text and expanded actions fit a narrow phone', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _openCabinet(tester, size: const Size(320, 568), spanish: true);
    expect(find.text('4 medicamentos'), findsOneWidget);
    final list = find.byType(CustomScrollView);
    await tester.scrollUntilVisible(
      find.text('Lisinopril'),
      170,
      scrollable: find
          .descendant(of: list, matching: find.byType(Scrollable))
          .first,
    );
    await tester.tap(find.text('Lisinopril'));
    await pumpAppFrames(tester);
    expect(find.text('Editar'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Reponer').last).dy,
      greaterThan(tester.getBottomLeft(find.text('Editar')).dy),
    );
    expect(tester.takeException(), isNull);
  });
}
