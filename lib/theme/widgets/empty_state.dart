import 'package:flutter/material.dart';
import 'package:mamiro/theme/mamiro_colors.dart';

/// A centered first-run message with one clear next step.
final class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
    super.key,
  });

  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        const _MimoWelcome(),
        const SizedBox(height: 22),
        Text(
          title,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          body,
          textAlign: TextAlign.center,
          style: textTheme.bodyLarge?.copyWith(color: context.colors.inkSoft),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onAction,
          icon: const Icon(Icons.add),
          label: Text(actionLabel),
        ),
      ],
    );
  }
}

final class _MimoWelcome extends StatelessWidget {
  const _MimoWelcome();
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: SizedBox(
        width: 320,
        height: (MediaQuery.sizeOf(context).height * .28).clamp(156.0, 236.0),
        child: FittedBox(
          child: SizedBox(
            width: 320,
            height: 236,
            child: Stack(
              alignment: Alignment.center,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color.lerp(c.accent, c.surface, .55)!,
                        c.accentContainer,
                        c.surface,
                      ],
                    ),
                  ),
                  child: const SizedBox.square(dimension: 232),
                ),
                Positioned(
                  left: 23,
                  top: 50,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: c.accent,
                    size: 29,
                  ),
                ),
                Positioned(
                  right: 43,
                  top: 28,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: c.primary,
                    size: 18,
                  ),
                ),
                Positioned(
                  top: 10,
                  child: Image.asset('assets/splash/sunrise.webp', width: 205),
                ),
                Positioned(
                  bottom: 0,
                  child: Image.asset('assets/splash/clouds.webp', width: 318),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
