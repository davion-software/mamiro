import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/features/medications/presentation/widgets/color_picker.dart';
import 'package:mamiro/features/medications/presentation/widgets/shape_picker.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/paper_card.dart';

@immutable
final class Appearance {
  const Appearance({required this.shape, required this.color});

  final PillShape shape;
  final PillColor color;

  @override
  bool operator ==(Object other) =>
      other is Appearance && other.shape == shape && other.color == color;

  @override
  int get hashCode => Object.hash(shape, color);
}

@immutable
final class Extras {
  const Extras({this.notes = '', this.quantity, this.threshold});

  final String notes;
  final int? quantity;
  final int? threshold;

  @override
  bool operator ==(Object other) =>
      other is Extras &&
      other.notes == notes &&
      other.quantity == quantity &&
      other.threshold == threshold;

  @override
  int get hashCode => Object.hash(notes, quantity, threshold);
}

/// Keep changes local to the sheet until Apply is tapped.
final class AppearanceSheet extends StatefulWidget {
  const AppearanceSheet({required this.initial, super.key});
  final Appearance initial;
  @override
  State<AppearanceSheet> createState() => _AppearanceSheetState();
}

final class _AppearanceSheetState extends State<AppearanceSheet> {
  late PillShape _shape = widget.initial.shape;
  late PillColor _color = widget.initial.color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShapePicker(
          shape: _shape,
          color: _color,
          onChanged: (value) => setState(() => _shape = value),
        ),
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(context.l10n.editorColor, style: text.titleMedium),
            Text(context.formats.color(_color), style: text.bodyMedium),
          ],
        ),
        const SizedBox(height: 6),
        ColorPicker(
          color: _color,
          onChanged: (value) => setState(() => _color = value),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, Appearance(shape: _shape, color: _color)),
          child: Text(context.l10n.editorApply),
        ),
      ],
    );
  }
}

final class ExtrasCard extends StatelessWidget {
  const ExtrasCard({required this.extras, required this.onTap, super.key});
  final Extras extras;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    final details = [
      if (extras.quantity case final count?) l10n.editorQuantity(count),
      if (extras.threshold case final threshold?)
        l10n.editorRefillAt(threshold),
    ];
    final empty = details.isEmpty && extras.notes.isEmpty;
    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: c.muted,
            child: Icon(Icons.inventory_2_outlined, color: c.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(l10n.editorExtras, style: text.titleMedium),
                if (empty) Text(l10n.editorOptional, style: text.bodyMedium),
                if (details.isNotEmpty)
                  Text(details.join(' · '), style: text.bodyMedium),
                if (extras.notes.isNotEmpty)
                  Text(
                    extras.notes,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (empty)
            CircleAvatar(
              radius: 16,
              backgroundColor: c.primaryContainer,
              child: Icon(Icons.add_rounded, color: c.primary, size: 20),
            )
          else
            Icon(Icons.edit_outlined, size: 20, color: c.primary),
        ],
      ),
    );
  }
}

final class ExtrasSheet extends StatefulWidget {
  const ExtrasSheet({required this.initial, super.key});
  final Extras initial;
  @override
  State<ExtrasSheet> createState() => _ExtrasSheetState();
}

final class _ExtrasSheetState extends State<ExtrasSheet> {
  late bool _tracking = widget.initial.quantity != null;
  late final _count = TextEditingController(
    text: widget.initial.quantity?.toString(),
  );
  late final _threshold = TextEditingController(
    text: widget.initial.threshold?.toString(),
  );
  late final _notes = TextEditingController(text: widget.initial.notes);
  bool _submitted = false;
  int? get _quantityValue => int.tryParse(_count.text);
  int? get _thresholdValue => int.tryParse(_threshold.text);

  @override
  void dispose() {
    _count.dispose();
    _threshold.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _apply(BuildContext context) {
    if (!Form.of(context).validate()) {
      setState(() => _submitted = true);
      return;
    }
    final extras = Extras(
      notes: _notes.text.trim(),
      quantity: _tracking ? _quantityValue : null,
      threshold: _tracking ? _thresholdValue : null,
    );
    Navigator.pop(context, extras);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final quantity = _quantityValue;
    final threshold = _thresholdValue;
    final low = quantity != null && threshold != null && quantity <= threshold;
    return Form(
      autovalidateMode: _submitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.trackPills, style: text.titleMedium),
            subtitle: Text(l10n.trackPillsHelp, style: text.bodyMedium),
            value: _tracking,
            onChanged: (value) => setState(() => _tracking = value),
          ),
          if (_tracking) ...[
            const SizedBox(height: 12),
            EditorFieldPair(
              first: _NumberField(
                controller: _count,
                label: l10n.editorAvailable,
                error: l10n.countRequired,
                onChanged: () => setState(() {}),
              ),
              second: _NumberField(
                controller: _threshold,
                label: l10n.editorThreshold,
                error: l10n.thresholdRequired,
                onChanged: () => setState(() {}),
              ),
            ),
            if (low)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.thresholdWarning,
                  style: text.bodyMedium?.copyWith(
                    color: context.colors.warning,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: _notes,
            decoration: editorDecoration(
              context,
              l10n.fieldNotes,
              hint: l10n.notesHint,
            ),
            minLines: 1,
            maxLines: 3,
          ),
          const SizedBox(height: 20),
          Builder(
            builder: (context) => FilledButton(
              onPressed: () => _apply(context),
              child: Text(l10n.editorApply),
            ),
          ),
        ],
      ),
    );
  }
}

final class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.error,
    required this.onChanged,
  });
  final TextEditingController controller;
  final String label;
  final String error;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(9),
      ],
      textInputAction: TextInputAction.next,
      decoration: editorDecoration(context, label),
      onChanged: (_) => onChanged(),
      validator: (value) {
        if (value == null || value.isEmpty) return error;
        return int.tryParse(value) == null ? context.l10n.wholeNumber : null;
      },
    );
  }
}

/// Stack form pairs when there isn't enough room for the inputs and labels.
final class EditorFieldPair extends StatelessWidget {
  const EditorFieldPair({
    required this.first,
    required this.second,
    this.firstFlex = 1,
    this.secondFlex = 1,
    super.key,
  });
  final Widget first;
  final Widget second;
  final int firstFlex;
  final int secondFlex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <
            MediaQuery.textScalerOf(context).scale(16) * 18) {
          return Column(spacing: 12, children: [first, second]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Expanded(flex: firstFlex, child: first),
            Expanded(flex: secondFlex, child: second),
          ],
        );
      },
    );
  }
}

InputDecoration editorDecoration(
  BuildContext context,
  String label, {
  String? hint,
}) => InputDecoration(
  labelText: label,
  hintText: hint,
  fillColor: context.colors.muted,
  enabledBorder: UnderlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide.none,
  ),
  focusedBorder: UnderlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: context.colors.primary, width: 2),
  ),
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
  errorMaxLines: 3,
);
