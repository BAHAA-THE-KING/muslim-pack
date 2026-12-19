import 'dart:async';

import 'package:flutter/material.dart';

import 'day_cycle_view.dart';

/// Paints the pixel-accurate day-cycle illustration behind [child].
///
/// Progress comes from local clock time: `00:00` is `0` (Midnight) and
/// `23:59` is `99` (Night). No full-card scrim is painted so the sky,
/// mountains, lake, tents, campfire, and woodland render in their exact colours.
class HeroSceneBackground extends StatefulWidget {
  const HeroSceneBackground({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(26)),
    this.progress,
    this.animated = true,
  });

  final Widget child;
  final BorderRadius borderRadius;

  /// Optional override for tests. When null, [dayCycleProgress] is used.
  final int? progress;

  /// Whether ambient motion (stars, meteors, clouds, ripples, campfire) runs.
  final bool animated;

  @override
  State<HeroSceneBackground> createState() => _HeroSceneBackgroundState();
}

class _HeroSceneBackgroundState extends State<HeroSceneBackground>
    with WidgetsBindingObserver {
  Timer? _ticker;
  late int _progress;

  @override
  void initState() {
    super.initState();
    _progress = widget.progress ?? dayCycleProgress();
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
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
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

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: Stack(
          children: [
            Positioned.fill(
              child: DayCycleView(
                progress: _progress,
                borderRadius: BorderRadius.zero,
                animated: widget.animated,
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}
