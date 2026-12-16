import 'package:flutter/material.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

final class DeleteMedicationDialog extends StatelessWidget {
  const DeleteMedicationDialog({required this.name, super.key});
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      insetPadding: const EdgeInsets.all(24),
      constraints: const BoxConstraints(maxWidth: 390),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: CircleAvatar(
                radius: 32,
                backgroundColor: c.dangerContainer,
                child: Icon(
                  Icons.delete_outline_rounded,
                  color: c.danger,
                  size: 30,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Semantics(
              namesRoute: true,
              child: Text(
                l10n.deleteTitle(name),
                textAlign: TextAlign.center,
                style: text.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.deleteBody,
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(color: c.inkSoft),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: c.danger,
                foregroundColor: c.onDanger,
              ),
              child: Text(l10n.deleteMedication, textAlign: TextAlign.center),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      ),
    );
  }
}
