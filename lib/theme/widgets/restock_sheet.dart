import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/mamiro_sheet.dart';

void showRestockSheet(
  BuildContext context, {
  required Medication medication,
  required ValueChanged<int> onRestock,
}) {
  final quantity = medication.quantity;
  if (quantity == null) return;
  showMamiroSheet<int>(
    context,
    title: context.l10n.restock,
    subtitle: '${medication.name} · ${context.l10n.pillsLeft(quantity)}',
    icon: Icons.inventory_2_outlined,
    onSelected: onRestock,
    child: _RestockForm(quantity: quantity),
  );
}

final class _RestockForm extends StatefulWidget {
  const _RestockForm({required this.quantity});
  final int quantity;

  @override
  State<_RestockForm> createState() => _RestockFormState();
}

final class _RestockFormState extends State<_RestockForm> {
  final _field = TextEditingController(text: '30');
  int get _count => int.tryParse(_field.text) ?? 0;
  bool _invalid = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _setCount(int count) {
    FocusScope.of(context).unfocus();
    setState(() {
      _field.text = count.toString();
      _invalid = false;
    });
  }

  void _submit() {
    if (_count <= 0) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, _count);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final count = _count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.restockField, style: text.titleMedium),
        const SizedBox(height: 10),
        _Stepper(
          field: _field,
          count: count,
          onSet: _setCount,
          onChanged: () => setState(() => _invalid = false),
          onSubmit: _submit,
        ),
        if (_invalid)
          Text(
            l10n.restockPositive,
            style: text.bodyMedium?.copyWith(color: context.colors.danger),
          ),
        const SizedBox(height: 12),
        _Presets(selected: count, onSet: _setCount),
        const SizedBox(height: 20),
        Semantics(
          liveRegion: true,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                l10n.restockTotal,
                style: text.bodyLarge?.copyWith(color: context.colors.inkSoft),
              ),
              Text(
                l10n.editorQuantity(widget.quantity + count),
                style: text.titleMedium?.copyWith(
                  color: context.colors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.add_rounded),
          label: Text(count > 0 ? l10n.addPills(count) : l10n.restockConfirm),
        ),
      ],
    );
  }
}

final class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.field,
    required this.count,
    required this.onSet,
    required this.onChanged,
    required this.onSubmit,
  });
  final TextEditingController field;
  final int count;
  final ValueChanged<int> onSet;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.muted,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            IconButton.filled(
              tooltip: context.l10n.decreaseCount,
              style: IconButton.styleFrom(
                backgroundColor: colors.surface,
                foregroundColor: colors.primary,
                minimumSize: const Size.square(48),
              ),
              onPressed: count > 1 ? () => onSet(count - 1) : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            Expanded(
              child: TextField(
                controller: field,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineLarge,
                keyboardType: TextInputType.number,
                selectAllOnFocus: true,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(9),
                ],
                decoration: null,
                onChanged: (_) => onChanged(),
                onSubmitted: (_) => onSubmit(),
              ),
            ),
            IconButton.filled(
              tooltip: context.l10n.increaseCount,
              style: IconButton.styleFrom(minimumSize: const Size.square(48)),
              onPressed: count < 999999999 ? () => onSet(count + 1) : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

final class _Presets extends StatelessWidget {
  const _Presets({required this.selected, required this.onSet});
  final int selected;
  final ValueChanged<int> onSet;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        for (final n in [10, 20, 30, 60]) ...[
          if (n != 10) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              selected: n == selected,
              child: FilledButton(
                onPressed: () => onSet(n),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  backgroundColor: n == selected ? c.accentContainer : c.muted,
                  foregroundColor: n == selected
                      ? c.onAccentContainer
                      : c.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  side: n == selected
                      ? BorderSide(color: c.accent, width: 1.5)
                      : null,
                ),
                child: Text('$n'),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
