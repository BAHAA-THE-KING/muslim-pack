import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/arabic_strings.dart';
import '../../domain/models/prayer_streak.dart';

const _gold = Color(0xFFD4A017);
const _goldDeep = Color(0xFF8A5A00);
const _silver = Color(0xFF8E9AAB);
const _silverDeep = Color(0xFF4B5563);

const _milestones = <int>{5, 10, 25, 50, 100};

bool isStreakMilestone(int value) {
  if (_milestones.contains(value)) return true;
  return value > 100 && value % 100 == 0;
}

class PrayerStreakCard extends StatefulWidget {
  const PrayerStreakCard({super.key, required this.summary});

  final PrayerStreakSummary summary;

  @override
  State<PrayerStreakCard> createState() => _PrayerStreakCardState();
}

class _PrayerStreakCardState extends State<PrayerStreakCard>
    with TickerProviderStateMixin {
  late final AnimationController _shimmer;
  late final AnimationController _goldPulse;
  late final AnimationController _silverPulse;
  late final AnimationController _burst;
  int _goldShown = 0;
  int _silverShown = 0;
  bool _goldMuted = false;
  bool _silverMuted = false;
  bool _burstGold = true;

  @override
  void initState() {
    super.initState();
    _goldShown = widget.summary.goldCurrent;
    _silverShown = widget.summary.silverCurrent;
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _goldPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _silverPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncShimmer();
  }

  @override
  void didUpdateWidget(covariant PrayerStreakCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _applyCountChange(
      previous: oldWidget.summary.goldCurrent,
      next: widget.summary.goldCurrent,
      reduceMotion: reduceMotion,
      gold: true,
    );
    _applyCountChange(
      previous: oldWidget.summary.silverCurrent,
      next: widget.summary.silverCurrent,
      reduceMotion: reduceMotion,
      gold: false,
    );
    _syncShimmer();
  }

  @override
  void dispose() {
    _shimmer.dispose();
    _goldPulse.dispose();
    _silverPulse.dispose();
    _burst.dispose();
    super.dispose();
  }

  void _syncShimmer() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _shimmer.stop();
      return;
    }
    if (!_shimmer.isAnimating) _shimmer.repeat();
  }

  void _applyCountChange({
    required int previous,
    required int next,
    required bool reduceMotion,
    required bool gold,
  }) {
    if (previous == next) return;
    if (gold) {
      _goldShown = next;
    } else {
      _silverShown = next;
    }
    if (reduceMotion) return;

    if (next > previous) {
      (gold ? _goldPulse : _silverPulse).forward(from: 0);
      if (isStreakMilestone(next)) {
        _burstGold = gold;
        _burst.forward(from: 0);
        HapticFeedback.lightImpact();
      }
    } else if (next < previous) {
      if (gold) {
        _goldMuted = true;
      } else {
        _silverMuted = true;
      }
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        setState(() {
          if (gold) {
            _goldMuted = false;
          } else {
            _silverMuted = false;
          }
        });
      });
    }
  }

  Future<void> _openRules() {
    final summary = widget.summary;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            20 + MediaQuery.paddingOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ArabicStrings.streakRulesTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${ArabicStrings.streakGold}: ${summary.goldCurrent}  ·  ${ArabicStrings.streakBest}: ${summary.goldBest}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: _goldDeep,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (summary.silverCurrent != summary.goldCurrent ||
                    summary.silverBest != summary.goldBest) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${ArabicStrings.streakSilver}: ${summary.silverCurrent}  ·  ${ArabicStrings.streakBest}: ${summary.silverBest}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: _silverDeep,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                if (summary.silverPending) ...[
                  const SizedBox(height: 6),
                  Text(
                    ArabicStrings.streakSilverPending,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  ArabicStrings.streakRulesBody,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: _openRules,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _StreakPill(
                        label: ArabicStrings.streakGold,
                        hint: ArabicStrings.streakGoldHint,
                        count: _goldShown,
                        icon: Icons.workspace_premium_rounded,
                        colors: const [_goldDeep, _gold, Color(0xFFFFF1C2)],
                        shimmer: reduceMotion ? null : _shimmer,
                        pulse: _goldPulse,
                        muted: _goldMuted,
                        pending: false,
                      ),
                    ),
                    if (widget.summary.silverCurrent !=
                        widget.summary.goldCurrent) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StreakPill(
                          label: ArabicStrings.streakSilver,
                          hint: widget.summary.silverPending
                              ? ArabicStrings.streakSilverPending
                              : ArabicStrings.streakSilverHint,
                          count: _silverShown,
                          icon: Icons.military_tech_rounded,
                          colors: const [
                            _silverDeep,
                            _silver,
                            Color(0xFFF4F7FB),
                          ],
                          shimmer: reduceMotion ? null : _shimmer,
                          pulse: _silverPulse,
                          muted: _silverMuted,
                          pending: widget.summary.silverPending,
                        ),
                      ),
                    ],
                  ],
                ),
                if (!reduceMotion)
                  AnimatedBuilder(
                    animation: _burst,
                    builder: (context, _) {
                      if (_burst.value == 0 || _burst.value == 1) {
                        return const SizedBox.shrink();
                      }
                      return SizedBox(
                        height: 18,
                        child: CustomPaint(
                          painter: _BurstPainter(
                            progress: _burst.value,
                            color: _burstGold ? _gold : _silver,
                          ),
                          size: const Size(double.infinity, 18),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StreakPill extends StatelessWidget {
  const _StreakPill({
    required this.label,
    required this.hint,
    required this.count,
    required this.icon,
    required this.colors,
    required this.shimmer,
    required this.pulse,
    required this.muted,
    required this.pending,
  });

  final String label;
  final String hint;
  final int count;
  final IconData icon;
  final List<Color> colors;
  final Animation<double>? shimmer;
  final Animation<double> pulse;
  final bool muted;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = muted
        ? theme.colorScheme.surfaceContainerHighest
        : colors[1].withValues(alpha: 0.16);
    final border = muted
        ? theme.colorScheme.outlineVariant
        : colors[0].withValues(alpha: pending ? 0.85 : 0.45);

    Widget content = AnimatedBuilder(
      animation: Listenable.merge([pulse, ?shimmer]),
      builder: (context, _) {
        final scale = 1 + (math.sin(pulse.value * math.pi) * 0.12);
        final countText = Text(
          '$count',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
            color: muted ? theme.colorScheme.onSurfaceVariant : colors[0],
          ),
        );
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: pending ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Transform.scale(
                scale: scale,
                child: Icon(
                  icon,
                  color: muted ? theme.colorScheme.onSurfaceVariant : colors[0],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: muted
                            ? theme.colorScheme.onSurfaceVariant
                            : colors[0],
                      ),
                    ),
                    Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (shimmer == null || muted)
                countText
              else
                ShaderMask(
                  shaderCallback: (bounds) {
                    final t = shimmer!.value;
                    return LinearGradient(
                      begin: Alignment(-1.2 + 2.4 * t, 0),
                      end: Alignment(-0.2 + 2.4 * t, 0),
                      colors: [colors[0], colors[2], colors[0]],
                    ).createShader(bounds);
                  },
                  blendMode: BlendMode.srcIn,
                  child: countText,
                ),
            ],
          ),
        );
      },
    );

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 280),
      opacity: muted ? 0.72 : 1,
      child: content,
    );
  }
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 1 - progress);
    final center = Offset(size.width / 2, 2);
    for (var i = 0; i < 8; i++) {
      final angle = (i / 8) * math.pi * 2;
      final distance = 6 + progress * 16;
      canvas.drawCircle(
        center + Offset(math.cos(angle) * distance, math.sin(angle) * 8),
        1.6,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
