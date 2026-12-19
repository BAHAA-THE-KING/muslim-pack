import 'dart:async';

import 'package:flutter/material.dart';

import 'day_cycle_view.dart';

/// Paints the day-cycle illustration behind [child].
///
/// Progress comes only from local clock time: `00:00` is `0` and `23:59` is `99`.
/// A short timer refreshes the card when that integer value changes, without
/// rebuilding the prayer countdown every second.
class HeroSceneBackground extends StatefulWidget {
  const HeroSceneBackground({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(26)),
    this.progress,
  });

  final Widget child;
  final BorderRadius borderRadius;

  /// Optional override for tests. When null, [dayCycleProgress] is used.
  final int? progress;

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
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) => _syncProgress());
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
    final scrim = dayCycleScrim(_progress);
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: Stack(
          children: [
            Positioned.fill(child: DayCycleView(progress: _progress)),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      scrim.withValues(alpha: scrim.a * 0.55),
                      scrim,
                    ],
                  ),
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                widget.child,
                const SizedBox(height: 84),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
