import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mamiro/app.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/result.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/data/providers.dart';
import 'package:mamiro/features/medications/presentation/medications_notifier.dart';
import 'package:mamiro/features/medications/presentation/widgets/medication_preview.dart';
import 'package:mamiro/routing/routes.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';

import '../../../support/pump_mamiro.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder.hitTestable());
  await pumpAppFrames(tester);
}

Future<void> _open(
  WidgetTester tester, {
  Size size = const Size(1200, 2400),
  bool spanish = false,
}) async {
  await pumpMamiro(tester, size: size, locale: Locale(spanish ? 'es' : 'en'));
  await _tap(tester, find.byTooltip(spanish ? 'Medicinas' : 'Meds'));
  await _tap(tester, find.byIcon(Icons.add));
}

Finder _inside(Type parent, Finder finder) =>
    find.descendant(of: find.byType(parent), matching: finder);
Finder get _sheetFields => _inside(BottomSheet, find.byType(TextFormField));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadMamiroFonts);

  testWidgets(
    'name, dosage and applied appearance update the preview and survive editing',
    (tester) async {
      await _open(tester);
      expect(find.byTooltip('Delete medication'), findsNothing);
      await _tap(tester, find.text('Save medication'));
      expect(find.text('Give it a name'), findsOneWidget);
      expect(find.text('Add a dosage'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Sample');
      await tester.enterText(find.byType(TextFormField).last, '500 mg');
      await pumpAppFrames(tester);
      expect(_inside(MedicationPreview, find.text('Sample')), findsOneWidget);
      expect(
        _inside(MedicationPreview, find.text('500 mg · Capsule')),
        findsOneWidget,
      );

      await _tap(tester, find.text('Appearance'));
      await _tap(tester, find.text('Tablet'));
      await _tap(tester, find.byTooltip('Moss'));
      await _tap(tester, find.text('Apply'));
      final glyph = _inside(MedicationPreview, find.byType(PillGlyph));
      expect(tester.widget<PillGlyph>(glyph).color, PillColor.moss);
      expect(tester.widget<PillGlyph>(glyph).shape, PillShape.tablet);

      await _tap(tester, find.text('Appearance'));
      await _tap(tester, find.text('Softgel'));
      await _tap(tester, find.byIcon(Icons.close_rounded));
      expect(tester.widget<PillGlyph>(glyph).shape, PillShape.tablet);
      await _tap(tester, find.text('Save medication'));
      await _tap(tester, find.text('Sample'));
      await _tap(tester, find.text('Edit'));
      expect(tester.widget<PillGlyph>(glyph).color, PillColor.moss);
      expect(find.text('Tablet · Moss'), findsOneWidget);
      await _tap(tester, find.byTooltip('Delete medication'));
      expect(find.text('Remove Sample?'), findsOneWidget);
      await _tap(tester, find.text('Cancel'));
      expect(tester.widget<PillGlyph>(glyph).shape, PillShape.tablet);
    },
  );

  testWidgets(
    'Remove only deletes the selected medication after confirmation',
    (tester) async {
      await pumpMamiro(tester);
      await _tap(tester, find.byTooltip('Meds'));
      await _tap(tester, find.text('Vitamin D3'));
      await _tap(tester, find.text('Edit'));
      await _tap(tester, find.byTooltip('Delete medication'));
      expect(find.text('Remove Vitamin D3?'), findsOneWidget);
      expect(find.textContaining('Your history will be kept.'), findsOneWidget);
      await _tap(tester, find.text('Delete medication'));
      expect(find.text('3 medications'), findsOneWidget);
      expect(find.text('Vitamin D3'), findsNothing);
      expect(find.text('Omega-3'), findsOneWidget);
    },
  );

  testWidgets(
    'stock validation, cancellation and optional notes stay local until applied',
    (tester) async {
      await _open(tester);
      await _tap(tester, find.text('Inventory and notes'));
      await _tap(tester, find.byType(Switch));
      await _tap(tester, find.text('Apply'));
      expect(find.text('Add a count'), findsOneWidget);
      expect(find.text('Add a refill level'), findsOneWidget);
      await tester.enterText(_sheetFields.at(0), '4');
      await tester.enterText(_sheetFields.at(1), '5');
      await tester.enterText(_sheetFields.at(2), 'Top shelf');
      await pumpAppFrames(tester);
      expect(find.textContaining('already at or below'), findsOneWidget);
      await _tap(tester, find.text('Apply'));
      expect(find.text('4 left'), findsOneWidget);
      expect(find.text('4 pills · Refill at 5'), findsOneWidget);
      await _tap(tester, find.text('Inventory and notes'));
      await tester.enterText(_sheetFields.at(0), '30');
      await _tap(tester, find.byIcon(Icons.close_rounded));
      expect(find.text('4 left'), findsOneWidget);
      await _tap(tester, find.text('Inventory and notes'));
      await _tap(tester, find.byType(Switch));
      await _tap(tester, find.text('Apply'));
      expect(find.text('4 left'), findsNothing);
      expect(find.text('Top shelf'), findsOneWidget);
    },
  );

  testWidgets(
    'times and weekdays in the preview follow changes to the schedule',
    (tester) async {
      tester.platformDispatcher.alwaysUse24HourFormatTestValue = true;
      addTearDown(tester.platformDispatcher.clearAlwaysUse24HourTestValue);
      await _open(tester, spanish: true);
      await _tap(tester, find.text('Añadir hora'));
      await _tap(tester, find.byIcon(Icons.keyboard_outlined));
      final fields = _inside(TimePickerDialog, find.byType(TextFormField));
      await tester.enterText(fields.first, '20');
      await tester.enterText(fields.last, '00');
      final locale = MaterialLocalizations.of(
        tester.element(find.byType(TimePickerDialog)),
      );
      await _tap(tester, find.text(locale.okButtonLabel));
      expect(find.text('8:00 · 20:00'), findsOneWidget);
      await _tap(tester, find.text('Días concretos'));
      await _tap(tester, find.text('V'));
      await _tap(tester, find.text('L'));
      expect(find.text('Lun, Vie'), findsOneWidget);
      await _tap(
        tester,
        _inside(InputChip, find.byIcon(Icons.close_rounded)).last,
      );
      expect(find.byType(InputChip), findsOneWidget);
      expect(_inside(MedicationPreview, find.text('8:00')), findsOneWidget);
      await _tap(tester, _inside(TextButton, find.text('Todos los días')));
      expect(
        _inside(MedicationPreview, find.text('Todos los días')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'large text, keyboard and long inputs keep the form and sheets reachable',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, spanish: true, size: const Size(320, 568));
      await tester.enterText(
        find.byType(TextFormField).first,
        'Un nombre de medicamento muy largo',
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      addTearDown(tester.view.resetViewInsets);
      await pumpAppFrames(tester);
      tester.view.resetViewInsets();
      await pumpAppFrames(tester);
      await tester.scrollUntilVisible(
        find.text('Aspecto').hitTestable(),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await pumpAppFrames(tester);
      await _tap(tester, find.text('Aspecto'));
      expect(find.text('Comprimido'), findsOneWidget);
      await _tap(tester, find.byIcon(Icons.close_rounded));
      await tester.scrollUntilVisible(
        find.text('Días concretos').hitTestable(),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await pumpAppFrames(tester);
      await _tap(tester, find.text('Días concretos'));
      await tester.scrollUntilVisible(
        find.text('Existencias y notas').hitTestable(),
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await pumpAppFrames(tester);
      await _tap(tester, find.text('Existencias y notas'));
      await _tap(tester, find.byType(Switch));
      expect(_sheetFields, findsNWidgets(3));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('saving a name preserves stock added while the editor was open', (
    tester,
  ) async {
    await pumpMamiro(tester);
    await _tap(tester, find.byTooltip('Meds'));
    await _tap(tester, find.text('Vitamin D3'));
    await _tap(tester, find.text('Edit'));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MamiroApp)),
      listen: false,
    );
    final repository = container.read(mamiroRepositoryProvider);
    final result = await tester.runAsync(
      () => repository.addPills(
        medicationId: 'demo-vitamin-d3',
        count: 7,
        now: DateTime(2026, 8, 26, 7),
      ),
    );
    expect(result, isA<Ok<void, StorageFailure>>());
    await pumpAppFrames(tester);
    await tester.enterText(find.byType(TextFormField).first, 'D3');
    await _tap(tester, find.text('Save'));
    final saved = container
        .read(medicationsNotifierProvider)
        .requireValue
        .medicationById('demo-vitamin-d3')!;
    expect(saved.name, 'D3');
    expect(saved.quantity, 15);
  });

  testWidgets('double-tapping save creates only one medication', (
    tester,
  ) async {
    await _open(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Zinc');
    await tester.enterText(find.byType(TextFormField).last, '20 mg');
    await pumpAppFrames(tester);

    final save = find.text('Save medication');
    await tester.tap(save);
    await tester.tap(save, warnIfMissed: false);
    await pumpAppFrames(tester);

    expect(find.text('5 medications'), findsOneWidget);
    expect(find.text('Zinc').hitTestable(), findsOneWidget);
  });

  testWidgets(
    'stale pop feedback before opening editor does not block saving and popping',
    (tester) async {
      await pumpMamiro(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MamiroApp)),
      );
      container.read(medicationsFeedbackProvider.notifier).pop();

      await _tap(tester, find.byTooltip('Meds'));
      await _tap(tester, find.byIcon(Icons.add));
      expect(find.text('Add medication'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Iron');
      await tester.enterText(find.byType(TextFormField).last, '65 mg');
      await _tap(tester, find.text('Save medication'));

      expect(find.text('Add medication'), findsNothing);
      expect(find.text('Iron').hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'editing a missing medication shows an error with a working back button',
    (tester) async {
      await pumpMamiro(tester);
      await _tap(tester, find.byTooltip('Meds'));
      final context = tester.element(find.text('Cabinet'));
      GoRouter.of(context).go(Routes.editMedication('missing-id'));
      await pumpAppFrames(tester);

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('That item is no longer available.'), findsOneWidget);
      await _tap(tester, find.byTooltip('Back'));
      expect(find.text('Cabinet'), findsOneWidget);
    },
  );

  testWidgets('inventory inputs cap length at 9 digits to avoid overflow', (
    tester,
  ) async {
    await _open(tester);
    await _tap(tester, find.text('Inventory and notes'));
    await _tap(tester, find.byType(Switch));
    await tester.enterText(_sheetFields.at(0), '123456789012345');
    await tester.enterText(_sheetFields.at(1), '987654321098765');
    await pumpAppFrames(tester);

    expect(
      tester.widget<TextFormField>(_sheetFields.at(0)).controller!.text,
      '123456789',
    );
    expect(
      tester.widget<TextFormField>(_sheetFields.at(1)).controller!.text,
      '987654321',
    );
  });
}
