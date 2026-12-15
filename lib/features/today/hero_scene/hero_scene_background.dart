import 'package:flutter/material.dart';

import '../../../domain/models/day_timespan.dart';
import '../../../domain/models/hero_scene_style.dart';
import 'hero_scene_palettes.dart';
import 'retro_pixel_scene_painter.dart';
import 'smooth_vector_scene_painter.dart';

/// Paints the time-of-day illustration behind [child].
///
/// The animation controller is kept strictly inside this widget (and the
/// painters are wrapped in a [RepaintBoundary]) so the 1-second countdown does
/// not force the illustration to rebuild.
class HeroSceneBackground extends StatefulWidget {
  const HeroSceneBackground({
    super.key,
    required this.timespan,
    required this.progress,
    required this.style,
    required this.animated,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(26)),
  });

  final DayTimespan timespan;
  final double progress;
  final HeroSceneStyle style;
  final bool animated;
  final Widget child;
  final BorderRadius borderRadius;

  @override
  State<HeroSceneBackground> createState() => _HeroSceneBackgroundState();
}

class _HeroSceneBackgroundState extends State<HeroSceneBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  bool _lifecycleActive = true;
  bool _shouldAnimate = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active != _lifecycleActive && mounted) {
      setState(() => _lifecycleActive = active);
    }
  }

  void _syncAnimation(bool shouldAnimate) {
    if (_shouldAnimate == shouldAnimate) return;
    _shouldAnimate = shouldAnimate;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_shouldAnimate) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = HeroScenePalettes.of(
      widget.timespan,
      Theme.of(context).brightness,
    );
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shouldAnimate = widget.animated &&
        widget.style != HeroSceneStyle.minimalGradient &&
        _lifecycleActive &&
        !reduceMotion;
    _syncAnimation(shouldAnimate);

    Widget scene;
    if (widget.style == HeroSceneStyle.minimalGradient) {
      scene = DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: palette.skyColors,
          ),
        ),
      );
    } else {
      scene = AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final painter = widget.style == HeroSceneStyle.retroPixel
              ? RetroPixelScenePainter(
                  timespan: widget.timespan,
                  progress: widget.progress,
                  phase: _controller.value,
                  palette: palette,
                )
              : SmoothVectorScenePainter(
                  timespan: widget.timespan,
                  progress: widget.progress,
                  phase: _controller.value,
                  palette: palette,
                );
          return CustomPaint(painter: painter, size: Size.infinite);
        },
      );
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: Stack(
          children: [
            Positioned.fill(child: scene),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topCenter,
                    end: AlignmentDirectional.bottomCenter,
                    colors: [
                      palette.scrimColor.withValues(
                        alpha: palette.scrimColor.a * 0.55,
                      ),
                      palette.scrimColor,
                    ],
                  ),
                ),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}
