import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models/calendar_day_tier.dart';

/// One tier's visual recipe. Kept deliberately small so it can be lerped
/// cheaply between light and dark themes.
class CalendarTierStyle {
  const CalendarTierStyle({
    this.fillColor,
    this.fillGradient,
    this.borderColor,
    this.borderGradient,
    this.borderWidth = 1,
    this.glowColor,
    this.glowBlur = 0,
    this.accentIcon,
    this.accentColor,
    this.shimmer = false,
  });

  final Color? fillColor;
  final List<Color>? fillGradient;
  final Color? borderColor;
  final List<Color>? borderGradient;
  final double borderWidth;
  final Color? glowColor;
  final double glowBlur;
  final IconData? accentIcon;
  final Color? accentColor;
  final bool shimmer;

  static CalendarTierStyle lerp(
    CalendarTierStyle a,
    CalendarTierStyle b,
    double t,
  ) {
    return CalendarTierStyle(
      fillColor: Color.lerp(a.fillColor, b.fillColor, t),
      fillGradient: _lerpColors(a.fillGradient, b.fillGradient, t),
      borderColor: Color.lerp(a.borderColor, b.borderColor, t),
      borderGradient: _lerpColors(a.borderGradient, b.borderGradient, t),
      borderWidth: _lerpDouble(a.borderWidth, b.borderWidth, t),
      glowColor: Color.lerp(a.glowColor, b.glowColor, t),
      glowBlur: _lerpDouble(a.glowBlur, b.glowBlur, t),
      accentIcon: t < 0.5 ? a.accentIcon : b.accentIcon,
      accentColor: Color.lerp(a.accentColor, b.accentColor, t),
      shimmer: t < 0.5 ? a.shimmer : b.shimmer,
    );
  }

  static List<Color>? _lerpColors(
    List<Color>? a,
    List<Color>? b,
    double t,
  ) {
    if (a == null || b == null) return t < 0.5 ? a : b;
    final length = math.min(a.length, b.length);
    return [
      for (var i = 0; i < length; i++) Color.lerp(a[i], b[i], t)!,
      if (b.length > length) ...b.sublist(length),
    ];
  }

  static double _lerpDouble(double a, double b, double t) => a + (b - a) * t;
}

/// Light/dark palettes for the internal calendar tiers. The tier names are
/// intentionally never exposed to users.
class CalendarTierPalette extends ThemeExtension<CalendarTierPalette> {
  const CalendarTierPalette({
    required this.none,
    required this.rare,
    required this.epic,
    required this.legendary,
    required this.mythic,
  });

  final CalendarTierStyle none;
  final CalendarTierStyle rare;
  final CalendarTierStyle epic;
  final CalendarTierStyle legendary;
  final CalendarTierStyle mythic;

  CalendarTierStyle styleFor(CalendarDayTier tier) => switch (tier) {
    CalendarDayTier.none => none,
    CalendarDayTier.rare => rare,
    CalendarDayTier.epic => epic,
    CalendarDayTier.legendary => legendary,
    CalendarDayTier.mythic => mythic,
  };

  static CalendarTierPalette light() {
    return CalendarTierPalette(
      none: const CalendarTierStyle(),
      rare: CalendarTierStyle(
        fillGradient: [
          const Color(0xFF0EA5E9).withValues(alpha: 0.10),
          const Color(0xFF14B8A6).withValues(alpha: 0.16),
        ],
        borderColor: const Color(0xFF0EA5E9),
        borderWidth: 1.4,
        accentIcon: Icons.circle,
        accentColor: const Color(0xFF0EA5E9),
      ),
      epic: CalendarTierStyle(
        fillGradient: [
          const Color(0xFF10B981).withValues(alpha: 0.14),
          const Color(0xFF8B5CF6).withValues(alpha: 0.22),
        ],
        borderGradient: const [Color(0xFF10B981), Color(0xFF8B5CF6)],
        borderColor: const Color(0xFF10B981),
        borderWidth: 1.6,
        glowColor: const Color(0xFF8B5CF6).withValues(alpha: 0.22),
        glowBlur: 6,
        accentIcon: Icons.star_rounded,
        accentColor: const Color(0xFF10B981),
      ),
      legendary: CalendarTierStyle(
        fillGradient: [
          const Color(0xFFD97706).withValues(alpha: 0.18),
          const Color(0xFFFDE68A).withValues(alpha: 0.26),
        ],
        borderGradient: const [Color(0xFFD97706), Color(0xFFFDE68A)],
        borderColor: const Color(0xFFD97706),
        borderWidth: 1.8,
        glowColor: const Color(0xFFD97706).withValues(alpha: 0.24),
        glowBlur: 8,
        accentIcon: Icons.auto_awesome_rounded,
        accentColor: const Color(0xFFD97706),
      ),
      mythic: CalendarTierStyle(
        fillGradient: [
          const Color(0xFFF59E0B).withValues(alpha: 0.14),
          const Color(0xFF22D3EE).withValues(alpha: 0.16),
          const Color(0xFFA78BFA).withValues(alpha: 0.18),
        ],
        borderGradient: const [
          Color(0xFFF59E0B),
          Color(0xFF22D3EE),
          Color(0xFFA78BFA),
          Color(0xFFF59E0B),
        ],
        borderWidth: 1.8,
        glowColor: const Color(0xFFA78BFA).withValues(alpha: 0.28),
        glowBlur: 10,
        accentIcon: Icons.diamond_rounded,
        accentColor: const Color(0xFFA78BFA),
        shimmer: true,
      ),
    );
  }

  static CalendarTierPalette dark() {
    return CalendarTierPalette(
      none: const CalendarTierStyle(),
      rare: CalendarTierStyle(
        fillGradient: [
          const Color(0xFF38BDF8).withValues(alpha: 0.14),
          const Color(0xFF2DD4BF).withValues(alpha: 0.20),
        ],
        borderColor: const Color(0xFF38BDF8),
        borderWidth: 1.4,
        accentIcon: Icons.circle,
        accentColor: const Color(0xFF38BDF8),
      ),
      epic: CalendarTierStyle(
        fillGradient: [
          const Color(0xFF34D399).withValues(alpha: 0.18),
          const Color(0xFFA78BFA).withValues(alpha: 0.26),
        ],
        borderGradient: const [Color(0xFF34D399), Color(0xFFA78BFA)],
        borderColor: const Color(0xFF34D399),
        borderWidth: 1.6,
        glowColor: const Color(0xFFA78BFA).withValues(alpha: 0.30),
        glowBlur: 7,
        accentIcon: Icons.star_rounded,
        accentColor: const Color(0xFF34D399),
      ),
      legendary: CalendarTierStyle(
        fillGradient: [
          const Color(0xFFB45309).withValues(alpha: 0.22),
          const Color(0xFFF59E0B).withValues(alpha: 0.30),
        ],
        borderGradient: const [Color(0xFFF59E0B), Color(0xFFFDE68A)],
        borderColor: const Color(0xFFF59E0B),
        borderWidth: 1.8,
        glowColor: const Color(0xFFF59E0B).withValues(alpha: 0.32),
        glowBlur: 9,
        accentIcon: Icons.auto_awesome_rounded,
        accentColor: const Color(0xFFFBBF24),
      ),
      mythic: CalendarTierStyle(
        fillGradient: [
          const Color(0xFFF59E0B).withValues(alpha: 0.18),
          const Color(0xFF22D3EE).withValues(alpha: 0.20),
          const Color(0xFFC4B5FD).withValues(alpha: 0.24),
        ],
        borderGradient: const [
          Color(0xFFFBBF24),
          Color(0xFF22D3EE),
          Color(0xFFC4B5FD),
          Color(0xFFFBBF24),
        ],
        borderWidth: 1.8,
        glowColor: const Color(0xFFC4B5FD).withValues(alpha: 0.36),
        glowBlur: 12,
        accentIcon: Icons.diamond_rounded,
        accentColor: const Color(0xFFC4B5FD),
        shimmer: true,
      ),
    );
  }

  @override
  CalendarTierPalette copyWith({
    CalendarTierStyle? none,
    CalendarTierStyle? rare,
    CalendarTierStyle? epic,
    CalendarTierStyle? legendary,
    CalendarTierStyle? mythic,
  }) {
    return CalendarTierPalette(
      none: none ?? this.none,
      rare: rare ?? this.rare,
      epic: epic ?? this.epic,
      legendary: legendary ?? this.legendary,
      mythic: mythic ?? this.mythic,
    );
  }

  @override
  CalendarTierPalette lerp(
    covariant ThemeExtension<CalendarTierPalette>? other,
    double t,
  ) {
    if (other is! CalendarTierPalette) return this;
    return CalendarTierPalette(
      none: CalendarTierStyle.lerp(none, other.none, t),
      rare: CalendarTierStyle.lerp(rare, other.rare, t),
      epic: CalendarTierStyle.lerp(epic, other.epic, t),
      legendary: CalendarTierStyle.lerp(legendary, other.legendary, t),
      mythic: CalendarTierStyle.lerp(mythic, other.mythic, t),
    );
  }
}

extension CalendarTierTheme on BuildContext {
  CalendarTierPalette get calendarTierPalette =>
      Theme.of(this).extension<CalendarTierPalette>() ??
      CalendarTierPalette.light();
}

/// Paints the animated iridescent border for the highest tier.
class MythicBorderPainter extends CustomPainter {
  MythicBorderPainter({
    required this.colors,
    required this.phase,
    required this.strokeWidth,
    this.radius = 12,
  });

  final List<Color> colors;
  final double phase;
  final double strokeWidth;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(radius),
    );
    final shader = SweepGradient(
      colors: colors,
      transform: GradientRotation(phase * math.pi * 2),
    ).createShader(rect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = shader
      ..isAntiAlias = true;
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant MythicBorderPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.colors != colors ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Convenience wrapper that draws the animated mythic frame over [child].
class MythicFrame extends StatelessWidget {
  const MythicFrame({
    super.key,
    required this.style,
    required this.child,
    this.shimmer,
    this.radius = 12,
  });

  final CalendarTierStyle style;
  final Widget child;
  final Animation<double>? shimmer;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = style.borderGradient ?? const [Color(0xFFF59E0B)];
    CustomPaint frame(double phase) {
      return CustomPaint(
        foregroundPainter: MythicBorderPainter(
          colors: colors,
          phase: phase,
          strokeWidth: style.borderWidth,
          radius: radius,
        ),
        child: child,
      );
    }

    final animation = shimmer;
    if (animation == null) return frame(0);
    return AnimatedBuilder(
      animation: animation,
      builder: (_, _) => frame(animation.value),
    );
  }
}
