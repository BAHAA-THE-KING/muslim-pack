import 'dart:async';

import 'package:flutter/material.dart';

import '../../../domain/models/day_timespan.dart';
import '../../../domain/models/hero_scene_style.dart';
import 'day_cycle_view.dart';
import 'hero_scene_palettes.dart';
import 'retro_pixel_scene_painter.dart';
import 'smooth_vector_scene_painter.dart';

/// Paints the selected hero-card scene behind [child].
///
/// [HeroSceneStyle.dayCycle] uses the clock-driven 0–99 illustration.
/// The older pixel, vector, and gradient styles follow prayer-time spans.
class HeroSceneBackground extends StatefulWidget {
  const HeroSceneBackground({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(26)),
    this.style = HeroSceneStyle.dayCycle,
    this.animated = true,
    this.progress,
    this.timespan,
    this.timespanProgress,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final HeroSceneStyle style;
  final bool animated;

  /// Optional day-cycle override for tests. When null, [dayCycleProgress] is used.
  final int? progress;

  /// Prayer-time span used by the pixel, vector, and gradient styles.
  final DayTimespan? timespan;
  final double? timespanProgress;

  @override
  State<HeroSceneBackground> createState() => _HeroSceneBackgroundState();
}

class _HeroSceneBackgroundState extends State<HeroSceneBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Timer? _ticker;
  late int _progress;
  late final AnimationController _controller;
  bool _lifecycleActive = true;
  bool _shouldAnimate = false;

  @override
  void initState() {
    super.initState();
    _progress = widget.progress ?? dayCycleProgress();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    );
    WidgetsBinding.instance.addObserver(this);
    _ticker = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _syncProgress(),
    );
  }

  @override
  void didUpdateWidget(covariant HeroSceneBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.progress != oldWidget.progress) {
      _progress = widget.progress ?? dayCycleProgress();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active != _lifecycleActive && mounted) {
      setState(() => _lifecycleActive = active);
    }
    if (state == AppLifecycleState.resumed) {
      _syncProgress();
    }
  }

  void _syncProgress() {
    if (!mounted || widget.progress != null) return;
    final next = dayCycleProgress();
    if (next != _progress) {
      setState(() => _progress = next);
    }
  }

  void _syncLegacyAnimation(bool shouldAnimate) {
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animateLegacy = widget.animated &&
        widget.style.canAnimate &&
        !widget.style.usesDayCycle &&
        _lifecycleActive &&
        !reduceMotion;
    _syncLegacyAnimation(animateLegacy);

    final Widget scene;
    Widget? scrim;
    if (widget.style.usesDayCycle) {
      scene = DayCycleView(
        progress: _progress,
        borderRadius: BorderRadius.zero,
        animated: widget.animated,
      );
    } else {
      final timespan = widget.timespan ?? DayTimespan.midday;
      final palette = HeroScenePalettes.of(
        timespan,
        Theme.of(context).brightness,
      );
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
                    timespan: timespan,
                    progress: widget.timespanProgress ?? 0.5,
                    phase: animateLegacy ? _controller.value : 0.0,
                    palette: palette,
                  )
                : SmoothVectorScenePainter(
                    timespan: timespan,
                    progress: widget.timespanProgress ?? 0.5,
                    phase: animateLegacy ? _controller.value : 0.0,
                    palette: palette,
                  );
            return CustomPaint(painter: painter, size: Size.infinite);
          },
        );
      }
      scrim = DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topCenter,
            end: AlignmentDirectional.bottomCenter,
            colors: [
              palette.scrimColor.withValues(alpha: palette.scrimColor.a * 0.55),
              palette.scrimColor,
            ],
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: Stack(
          children: [
            Positioned.fill(child: scene),
            if (scrim != null) Positioned.fill(child: scrim),
            widget.child,
          ],
        ),
      ),
    );
  }
}
