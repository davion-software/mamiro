import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/core/storage_failure.dart';
import 'package:mamiro/features/medications/presentation/medications_notifier.dart';
import 'package:mamiro/features/medications/presentation/widgets/delete_medication_dialog.dart';
import 'package:mamiro/features/medications/presentation/widgets/editor_details.dart';
import 'package:mamiro/features/medications/presentation/widgets/editor_schedule.dart';
import 'package:mamiro/features/medications/presentation/widgets/medication_preview.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/routing/routes.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/circle_button.dart';
import 'package:mamiro/theme/widgets/dose_time_picker.dart';
import 'package:mamiro/theme/widgets/mamiro_sheet.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';
import 'package:mamiro/theme/widgets/storage_banner.dart';

final class MedicationEditorScreen extends ConsumerStatefulWidget {
  const MedicationEditorScreen({super.key, this.medicationId});

  final String? medicationId;

  @override
  ConsumerState<MedicationEditorScreen> createState() =>
      _MedicationEditorScreenState();
}

final class _MedicationEditorScreenState
    extends ConsumerState<MedicationEditorScreen> {
  final _name = TextEditingController();
  final _dosage = TextEditingController();
  Extras _extras = const Extras();
  Appearance _appearance = const Appearance(
    shape: PillShape.capsule,
    color: PillColor.sage,
  );

  // Subscribed once in initState and closed in dispose.
  late final ProviderSubscription<MedicationsFeedback> _feedbackSubscription;
  // Subscribed once in initState and closed in dispose.
  late final ProviderSubscription<AsyncValue<MedicationsState>>
  _medicationsSubscription;

  List<int> _times = const [8 * 60];
  Set<int> _days = const {};
  bool _specificDays = false;
  bool _submitted = false;
  bool _pendingAction = false;
  bool _sheetOpen = false;
  Medication? _original;
  StorageFailure? _loadFailure;
  bool _daysError = false;

  bool get _isEditing => widget.medicationId != null;

  @override
  void initState() {
    super.initState();
    _syncFromMedications(ref.read(medicationsNotifierProvider));
    _medicationsSubscription = ref.listenManual(medicationsNotifierProvider, (
      previous,
      next,
    ) {
      final wasHydrated = _original?.id;
      final previousFailure = _loadFailure;
      _syncFromMedications(next);
      if ((_original?.id != wasHydrated || _loadFailure != previousFailure) &&
          mounted) {
        setState(() {});
      }
    });
    _feedbackSubscription = ref.listenManual(medicationsFeedbackProvider, (
      previous,
      next,
    ) {
      if (!mounted || !_pendingAction) return;
      if (next.shouldPop && previous?.shouldPop != true) {
        ref.read(medicationsFeedbackProvider.notifier).clear();
        _close();
        return;
      }
      final failure = next.failure;
      if (failure != null && failure != previous?.failure) {
        setState(() => _pendingAction = false);
        ref.read(medicationsFeedbackProvider.notifier).clear();
        showStorageFailureSnackBar(context, failure);
      }
    });
  }

  @override
  void dispose() {
    _feedbackSubscription.close();
    _medicationsSubscription.close();
    _name.dispose();
    _dosage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (_isEditing && _original?.id == null) {
      if (_loadFailure case final failure?) {
        return _EditorUnavailable(
          title: l10n.editorEditTitle,
          failure: failure,
          onClose: _close,
        );
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return _EditorLayout(
      submitted: _submitted,
      saveLabel: _isEditing ? l10n.save : l10n.editorSave,
      onSave: _save,
      children: [
        _EditorHeader(
          title: _isEditing ? l10n.editorEditTitle : l10n.editorAddTitle,
          onClose: _close,
          onDelete: _isEditing ? _delete : null,
        ),
        ListenableBuilder(
          listenable: Listenable.merge([_name, _dosage]),
          builder: (context, child) => MedicationPreview(
            name: _name.text.trim(),
            dosage: _dosage.text.trim(),
            appearance: _appearance,
            quantity: _extras.quantity,
            times: _times,
            days: _specificDays ? _days : null,
          ),
        ),
        _IdentityCard(
          name: _name,
          dosage: _dosage,
          appearance: _appearance,
          onAppearance: _editAppearance,
        ),
        EditorSchedule(
          times: _times,
          days: _days,
          specificDays: _specificDays,
          daysError: _daysError,
          onPick: _pickTime,
          onRemove: (minutes) {
            if (_times.length <= 1) return;
            setState(() {
              _times = List.unmodifiable([
                for (final value in _times)
                  if (value != minutes) value,
              ]);
            });
          },
          onSpecificDays: (value) => setState(() {
            _specificDays = value;
            _daysError = false;
          }),
          onToggle: (day) => setState(() {
            final next = {..._days};
            if (!next.remove(day)) next.add(day);
            _days = Set.unmodifiable(next);
            _daysError = false;
          }),
        ),
        ExtrasCard(extras: _extras, onTap: _editExtras),
      ],
    );
  }

  void _editAppearance() {
    _openSheet<Appearance>(
      title: context.l10n.editorAppearance,
      child: AppearanceSheet(initial: _appearance),
      onSelected: (result) => setState(() => _appearance = result),
    );
  }

  void _editExtras() {
    _openSheet<Extras>(
      title: context.l10n.editorExtras,
      child: ExtrasSheet(initial: _extras),
      onSelected: (result) => setState(() => _extras = result),
    );
  }

  void _openSheet<T extends Object>({
    required String title,
    required Widget child,
    required ValueChanged<T> onSelected,
  }) {
    if (_sheetOpen || _pendingAction) return;
    _sheetOpen = true;
    unawaited(
      _runSheet<T>(
        title: title,
        child: child,
        onSelected: onSelected,
      ).catchError(
        unexpectedLogger('mamiro.medications', 'medication_editor.sheet'),
      ),
    );
  }

  Future<void> _runSheet<T extends Object>({
    required String title,
    required Widget child,
    required ValueChanged<T> onSelected,
  }) async {
    try {
      final result = await pickMamiroSheet<T>(
        context,
        title: title,
        child: child,
      );
      if (mounted && result != null) onSelected(result);
    } finally {
      _sheetOpen = false;
    }
  }

  void _close() {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(Routes.medications);
    }
  }

  void _pickTime({int? replacing}) {
    if (_sheetOpen || _pendingAction) return;
    _sheetOpen = true;
    FocusScope.of(context).unfocus();
    unawaited(
      _choose(replacing).catchError(
        unexpectedLogger('mamiro.medications', 'medication_editor.intent'),
      ),
    );
  }

  Future<void> _choose(int? replacing) async {
    try {
      final initial = replacing ?? 8 * 60;
      final picked = await pickDoseTime(
        context,
        confirm: replacing == null
            ? context.l10n.addTime
            : context.l10n.editorApply,
        medication: _name.text.trim().isEmpty ? null : _name.text.trim(),
        initial: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      );
      if (picked == null || !mounted) return;
      final minutes = picked.hour * 60 + picked.minute;
      setState(() {
        final times = {..._times};
        if (replacing != null) times.remove(replacing);
        times.add(minutes);
        _times = List.unmodifiable(times.toList()..sort());
      });
    } finally {
      _sheetOpen = false;
    }
  }

  void _save(BuildContext formContext) {
    if (_pendingAction) return;
    FocusScope.of(context).unfocus();
    final invalid = Form.of(formContext).validateGranularly();
    setState(() {
      _submitted = true;
      _daysError = _specificDays && _days.isEmpty;
    });
    if (invalid.isNotEmpty) {
      final field = invalid.first;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (field.mounted) {
          unawaited(
            Scrollable.ensureVisible(field.context, alignment: .25).catchError(
              unexpectedLogger('mamiro.medications', 'editor.validation'),
            ),
          );
        }
      });
      return;
    }
    if (_times.isEmpty || _daysError) return;
    final notifier = ref.read(medicationsNotifierProvider.notifier);
    final medicationId = widget.medicationId;
    setState(() => _pendingAction = true);
    notifier.save(
      Medication(
        id: medicationId ?? notifier.createId(),
        name: _name.text.trim(),
        dosage: _dosage.text.trim(),
        notes: _extras.notes,
        shape: _appearance.shape,
        color: _appearance.color,
        timesMinutes: [..._times]..sort(),
        daysOfWeek: _specificDays ? (_days.toList()..sort()) : [],
        startsOn: _original?.startsOn,
        quantity: _extras.quantity,
        refillThreshold: _extras.threshold,
      ),
      preserveQuantity:
          _extras.quantity != null && _original?.quantity == _extras.quantity,
    );
  }

  void _delete() {
    if (_pendingAction || _sheetOpen) return;
    _sheetOpen = true;
    unawaited(
      _confirmDelete().catchError(
        unexpectedLogger('mamiro.medications', 'medication_editor.intent'),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    try {
      final medicationId = widget.medicationId;
      if (medicationId == null) return;
      final existing = ref
          .read(medicationsNotifierProvider)
          .value
          ?.medicationById(medicationId);
      if (existing == null) return;
      final ok = await showDialog<bool>(
        context: context,
        barrierColor: context.colors.onPrimaryContainer.withValues(alpha: .47),
        builder: (context) => DeleteMedicationDialog(name: existing.name),
      );
      if (ok != true || !mounted || _pendingAction) return;
      setState(() => _pendingAction = true);
      ref.read(medicationsNotifierProvider.notifier).delete(existing.id);
    } finally {
      _sheetOpen = false;
    }
  }

  void _syncFromMedications(AsyncValue<MedicationsState> asyncState) {
    final medicationId = widget.medicationId;
    if (medicationId == null || _original?.id == medicationId) return;
    switch (asyncState) {
      case AsyncLoading():
        return;
      case AsyncError():
        _loadFailure = const StorageUnavailable();
      case AsyncData(:final value):
        if (value.failure case final failure?) {
          _loadFailure = failure;
          return;
        }
        final existing = value.medicationById(medicationId);
        if (existing == null) {
          _loadFailure = StorageNotFound(medicationId);
          return;
        }
        _loadFailure = null;
        _hydrate(existing);
    }
  }

  void _hydrate(Medication existing) {
    _original = existing;
    _name.text = existing.name;
    _dosage.text = existing.dosage;
    _appearance = Appearance(shape: existing.shape, color: existing.color);
    _extras = Extras(
      notes: existing.notes,
      quantity: existing.quantity,
      threshold: existing.refillThreshold,
    );
    _times = List.unmodifiable([...existing.timesMinutes]..sort());
    _days = Set.unmodifiable({...existing.daysOfWeek});
    _specificDays = _days.isNotEmpty;
  }
}

final class _EditorUnavailable extends StatelessWidget {
  const _EditorUnavailable({
    required this.title,
    required this.failure,
    required this.onClose,
  });

  final String title;
  final StorageFailure failure;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              _EditorHeader(title: title, onClose: onClose, onDelete: null),
              StorageBanner(failure: failure),
            ],
          ),
        ),
      ),
    );
  }
}

final class _EditorLayout extends StatelessWidget {
  const _EditorLayout({
    required this.submitted,
    required this.saveLabel,
    required this.onSave,
    required this.children,
  });

  final bool submitted;
  final String saveLabel;
  final ValueChanged<BuildContext> onSave;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          autovalidateMode: submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: children,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 20, 12),
                child: Builder(
                  builder: (formContext) => FilledButton.icon(
                    onPressed: () => onSave(formContext),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(saveLabel, textAlign: TextAlign.center),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.name,
    required this.dosage,
    required this.appearance,
    required this.onAppearance,
  });

  final TextEditingController name;
  final TextEditingController dosage;
  final Appearance appearance;
  final VoidCallback onAppearance;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final formats = context.formats;
    return PaperCard(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 4),
      child: Column(
        children: [
          EditorFieldPair(
            firstFlex: 3,
            secondFlex: 2,
            first: TextFormField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: text.titleMedium,
              decoration: editorDecoration(context, l10n.fieldName),
              validator: (value) => value == null || value.trim().isEmpty
                  ? l10n.nameRequired
                  : null,
            ),
            second: TextFormField(
              controller: dosage,
              style: text.titleMedium,
              decoration: editorDecoration(
                context,
                l10n.fieldDosage,
                hint: l10n.dosageHint,
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? l10n.dosageRequired
                  : null,
            ),
          ),
          ListTile(
            minTileHeight: 64,
            contentPadding: EdgeInsets.zero,
            leading: PillGlyph(
              shape: appearance.shape,
              color: appearance.color,
              size: 42,
            ),
            title: Text(l10n.sectionAppearance, style: text.titleMedium),
            subtitle: Text(
              '${formats.shape(appearance.shape)} · ${formats.color(appearance.color)}',
              style: text.bodyMedium,
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onAppearance,
          ),
        ],
      ),
    );
  }
}

final class _EditorHeader extends StatelessWidget {
  const _EditorHeader({
    required this.title,
    required this.onClose,
    required this.onDelete,
  });
  final String title;
  final VoidCallback onClose;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleButton(
          icon: Icons.arrow_back_rounded,
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: onClose,
          size: 46,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: context.colors.primary,
              fontWeight: FontWeight.w800,
              fontSize: 23,
            ),
          ),
        ),
        if (onDelete case final remove?)
          CircleButton(
            icon: Icons.delete_outline_rounded,
            tooltip: context.l10n.deleteMedication,
            onPressed: remove,
            size: 46,
          ),
      ],
    );
  }
}
