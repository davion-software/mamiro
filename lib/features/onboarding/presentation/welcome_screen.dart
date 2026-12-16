import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mamiro/core/medication.dart';
import 'package:mamiro/features/onboarding/presentation/onboarding_notifier.dart';
import 'package:mamiro/features/onboarding/presentation/widgets/onboarding_art.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/routing/routes.dart';
import 'package:mamiro/theme/mamiro_colors.dart';
import 'package:mamiro/theme/widgets/pill_glyph.dart';
import 'package:mamiro/theme/widgets/storage_banner.dart';

final class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

final class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _entering = false;

  Future<void> _enter({required bool add}) async {
    if (_entering) return;
    _entering = true;
    final router = GoRouter.of(context);
    final failure = await ref.read(onboardingProvider.notifier).enter();
    if (!mounted) return;
    if (failure != null) {
      _entering = false;
      showStorageFailureSnackBar(context, failure);
      return;
    }
    if (add) await router.push<void>(Routes.newMedication);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.alarm_rounded,
                              size: 28,
                              color: c.primary,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                l.appTitle,
                                style: t.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 26,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 12, bottom: 10),
                          child: _ClockIllustration(),
                        ),
                        Column(
                          children: [
                            Text(
                              l.welcomeTitle,
                              textAlign: TextAlign.center,
                              style: t.displayMedium?.copyWith(
                                fontSize: 39,
                                letterSpacing: -1.4,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Text(
                                l.welcomeBody,
                                textAlign: TextAlign.center,
                                style: t.bodyLarge?.copyWith(
                                  color: c.inkSoft,
                                  fontSize: 17,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 24),
                            const PrivacyNote(center: true),
                            const SizedBox(height: 22),
                            FilledButton.icon(
                              onPressed: () => _enter(add: true),
                              icon: const Icon(Icons.add_rounded, size: 22),
                              label: Text(
                                l.welcomeAdd,
                                textAlign: TextAlign.center,
                              ),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 60),
                                textStyle: t.titleMedium?.copyWith(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: () => _enter(add: false),
                              child: Text(
                                l.welcomeExplore,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class PrivacyNote extends StatelessWidget {
  const PrivacyNote({this.center = false, super.key});
  final bool center;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: center
        ? MainAxisAlignment.center
        : MainAxisAlignment.start,
    children: [
      Icon(Icons.lock_outline_rounded, size: 17, color: context.colors.inkSoft),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          context.l10n.welcomePrivacy,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}

final class _ClockIllustration extends StatelessWidget {
  const _ClockIllustration();
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 350,
        height: 300,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: ClockArt(context.colors)),
            ),
            Positioned(
              left: 33,
              bottom: 7,
              child: Transform.rotate(
                angle: -.17,
                child: const PillGlyph(
                  shape: PillShape.capsule,
                  color: PillColor.terracotta,
                  size: 99,
                ),
              ),
            ),
            Positioned(
              left: 227,
              bottom: 10,
              child: Transform.rotate(
                angle: .55,
                child: const PillGlyph(
                  shape: PillShape.tablet,
                  color: PillColor.sage,
                  size: 70,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
