import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mamiro/features/splash/presentation/splash_scene.dart';
import 'package:mamiro/l10n/l10n.dart';
import 'package:mamiro/theme/widgets/sky_background.dart';

/// A short, dismissible layer. The router and alarms start underneath it.
final class MimoSplash extends StatefulWidget {
  const MimoSplash({required this.scene, required this.onFinished, super.key});

  final SplashScene scene;
  final VoidCallback onFinished;

  @override
  State<MimoSplash> createState() => _MimoSplashState();
}

final class _MimoSplashState extends State<MimoSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;

  @override
  void initState() {
    super.initState();
    _animation =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 760),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) widget.onFinished();
        });
    _animation.forward();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final night = widget.scene == SplashScene.orbit;
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: night ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: BlockSemantics(
        child: Semantics(
          label: context.l10n.appTitle,
          image: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onFinished,
            child: FadeTransition(
              opacity: _animation
                  .drive(
                    CurveTween(
                      curve: const Interval(.68, 1, curve: Curves.easeOut),
                    ),
                  )
                  .drive(Tween(begin: 1, end: 0)),
              child: _SceneArtwork(scene: widget.scene, animation: _animation),
            ),
          ),
        ),
      ),
    );
  }
}

final class _SceneArtwork extends StatelessWidget {
  const _SceneArtwork({required this.scene, required this.animation});

  final SplashScene scene;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final (width, height, center, baseline, fontSize) = switch (scene) {
      SplashScene.orbit => (220, 220, 362, 532, 55),
      SplashScene.sunrise => (200, 200, 382, 207, 55),
      SplashScene.rest => (270, 240, 352, 535, 50),
      SplashScene.wink => (560, 560, 701, 233, 63),
    };
    final lightLogo = scene == SplashScene.orbit;
    final wink = scene == SplashScene.wink;
    final entrance = animation.drive(
      CurveTween(curve: const Interval(0, .40, curve: Curves.easeOutCubic)),
    );
    final word = animation.drive(
      CurveTween(curve: const Interval(.07, .35, curve: Curves.easeOut)),
    );
    // The illustrations use a 393 × 852 artboard. Let the sky bleed to the
    // edges, keeping the character and lettering proportional on tablets.
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final scale = math.min(w / 393, h / 852);
        final logoScale = scale * fontSize / 55;
        final centerX = w / 2 - (wink ? 52.5 * scale : 0);
        final centerY = wink ? h - (852 - center) * scale : h * center / 852;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (scene == SplashScene.rest)
              const SkyBackground(child: SizedBox.expand())
            else
              ColoredBox(
                color: switch (scene) {
                  SplashScene.orbit => const Color(0xFF1F3A68),
                  SplashScene.wink => const Color(0xFFFFCF90),
                  _ => const Color(0xFFE8F0FB),
                },
                child: _Artwork(
                  '${scene.name}-sky',
                  fit: w / h > .7 ? BoxFit.cover : BoxFit.fill,
                ),
              ),
            Positioned(
              left: centerX - width * scale / 2,
              top: centerY - height * scale / 2,
              width: width * scale,
              height: height * scale,
              child: AnimatedBuilder(
                animation: entrance,
                child: wink
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          const _Artwork('hello'),
                          FadeTransition(
                            opacity: animation.drive(
                              CurveTween(curve: const Interval(.32, .42)),
                            ),
                            child: const _Artwork('wink'),
                          ),
                        ],
                      )
                    : _Artwork(scene.name),
                builder: (context, child) {
                  final remaining = 1 - entrance.value;
                  return switch (scene) {
                    SplashScene.orbit => Transform.rotate(
                      angle: -.15 * remaining,
                      child: Transform.scale(
                        scale: 1 - .08 * remaining,
                        child: child,
                      ),
                    ),
                    SplashScene.sunrise => Transform.translate(
                      offset: Offset(0, 32 * scale * remaining),
                      child: child,
                    ),
                    SplashScene.rest => Transform.translate(
                      offset: Offset(0, 10 * scale * remaining),
                      child: child,
                    ),
                    SplashScene.wink => Transform.translate(
                      offset: Offset(0, 80 * scale * remaining),
                      child: Transform.rotate(
                        angle: .07 * remaining,
                        child: child,
                      ),
                    ),
                  };
                },
              ),
            ),
            if (scene == SplashScene.rest)
              Positioned(
                left: w / 2 - 165 * scale,
                top: centerY + 28 * scale,
                width: 330 * scale,
                height: 90 * scale,
                child: SlideTransition(
                  position: entrance.drive(
                    Tween(begin: const Offset(-.04, 0), end: Offset.zero),
                  ),
                  child: const _Artwork('clouds'),
                ),
              ),
            Positioned(
              left: (w - 204 * logoScale) / 2,
              top: baseline * h / 852 - 46 * logoScale,
              width: 204 * logoScale,
              height: 52 * logoScale,
              child: FadeTransition(
                opacity: word,
                child: _Artwork(lightLogo ? 'logo-white' : 'logo-blue'),
              ),
            ),
          ],
        );
      },
    );
  }
}

final class _Artwork extends StatelessWidget {
  const _Artwork(this.name, {this.fit = BoxFit.contain});
  final String name;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/splash/$name.webp',
    fit: fit,
    excludeFromSemantics: true,
  );
}
