import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/data/demo_cabinet.dart';

import '../../support/pump_mamiro.dart';

void main() {
  for (final spanish in [true, false]) {
    testWidgets(
      'Wheels preserve hour format and apply minutes in ${spanish ? 'Spanish' : 'English'}',
      (tester) async {
        await pumpMamiro(
          tester,
          locale: Locale(spanish ? 'es' : 'en'),
          size: const Size(358, 720),
          demo: [demoCabinet().first],
          at: DateTime(2026, 8, 26, 10, 30),
        );
        await tester.tap(find.text(spanish ? 'Tomar' : 'Take').first);
        await pumpAppFrames(tester);
        await tester.tap(find.text(spanish ? 'Otra hora…' : 'Another time…'));
        await pumpAppFrames(tester);
        final clock = find.byType(CupertinoDatePicker);
        expect(tester.widget<CupertinoDatePicker>(clock).use24hFormat, spanish);
        final wheels = find.descendant(
          of: clock,
          matching: find.byType(CupertinoPicker),
        );
        await tester.timedDrag(
          wheels.first,
          const Offset(0, -48),
          const Duration(milliseconds: 700),
        );
        await tester.pumpAndSettle();
        await tester.timedDrag(
          find.widgetWithText(CupertinoPicker, '00').first,
          const Offset(0, -144),
          const Duration(milliseconds: 1300),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(spanish ? 'Aplicar' : 'Apply'));
        await pumpAppFrames(tester);
        expect(
          find.text(spanish ? 'Tomada a las 9:03' : 'Taken at 9:03\u202fAM'),
          findsOneWidget,
        );
      },
    );
  }
  testWidgets('Cancelling a custom time leaves the dose pending', (
    tester,
  ) async {
    await pumpMamiro(tester, at: DateTime(2026, 8, 26, 10, 30));
    for (final action in ['Take', 'Another time…', 'Cancel']) {
      await tester.tap(find.text(action).first);
      await pumpAppFrames(tester);
    }
    expect(find.text('0/5'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
  });
}
