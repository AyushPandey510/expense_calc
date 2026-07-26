import 'package:flutter/material.dart';

/// Single source of truth for every color used across the app.
/// Access anywhere via `context.colors.xxx` — never hardcode a hex
/// value in a screen again. Light/dark palettes are defined once,
/// here, and Flutter picks the right one automatically based on
/// ThemeMode / system brightness.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color bg;
  final Color surface;
  final Color primary;
  final Color primaryDark;
  final Color primarySoft;
  final Color ink;
  final Color inkMuted;
  final Color inkFaint;
  final Color line;
  final Color credit;
  final Color creditSoft;
  final Color debit;
  final Color debitSoft;
  final List<Color> chartSeries;

  const AppColors({
    required this.bg,
    required this.surface,
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.line,
    required this.credit,
    required this.creditSoft,
    required this.debit,
    required this.debitSoft,
    required this.chartSeries,
  });

  // -----------------------------------------------------------------
  // Light palette — the original "trustworthy fintech" look.
  // -----------------------------------------------------------------
  static const light = AppColors(
    bg: Color(0xFFF4F6FA),
    surface: Colors.white,
    primary: Color(0xFF4338CA),
    primaryDark: Color(0xFF3730A3),
    primarySoft: Color(0xFFEEF0FE),
    ink: Color(0xFF14161F),
    inkMuted: Color(0xFF6B7280),
    inkFaint: Color(0xFF9CA3AF),
    line: Color(0xFFE9EBF2),
    credit: Color(0xFF059669),
    creditSoft: Color(0xFFECFDF5),
    debit: Color(0xFFDC2626),
    debitSoft: Color(0xFFFEF2F2),
    chartSeries: [
      Color(0xFF4338CA), Color(0xFF059669), Color(0xFFDC2626),
      Color(0xFF0EA5E9), Color(0xFFF59E0B), Color(0xFFEC4899),
      Color(0xFF8B5CF6), Color(0xFF14B8A6), Color(0xFF6366F1),
      Color(0xFF84CC16),
    ],
  );

  // -----------------------------------------------------------------
  // Dark palette — same roles, tuned for a dark surface (desaturated
  // accents so they don't vibrate against near-black backgrounds).
  // -----------------------------------------------------------------
  static const dark = AppColors(
    bg: Color(0xFF0F1117),
    surface: Color(0xFF1A1D27),
    primary: Color(0xFF818CF8),
    primaryDark: Color(0xFF6366F1),
    primarySoft: Color(0xFF262B3D),
    ink: Color(0xFFF4F6FA),
    inkMuted: Color(0xFF9CA3AF),
    inkFaint: Color(0xFF6B7280),
    line: Color(0xFF2A2E3A),
    credit: Color(0xFF34D399),
    creditSoft: Color(0xFF12281F),
    debit: Color(0xFFF87171),
    debitSoft: Color(0xFF2C1616),
    chartSeries: [
      Color(0xFF818CF8), Color(0xFF34D399), Color(0xFFF87171),
      Color(0xFF38BDF8), Color(0xFFFBBF24), Color(0xFFF472B6),
      Color(0xFFA78BFA), Color(0xFF2DD4BF), Color(0xFF6366F1),
      Color(0xFFA3E635),
    ],
  );

  @override
  AppColors copyWith({
    Color? bg,
    Color? surface,
    Color? primary,
    Color? primaryDark,
    Color? primarySoft,
    Color? ink,
    Color? inkMuted,
    Color? inkFaint,
    Color? line,
    Color? credit,
    Color? creditSoft,
    Color? debit,
    Color? debitSoft,
    List<Color>? chartSeries,
  }) {
    return AppColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      primary: primary ?? this.primary,
      primaryDark: primaryDark ?? this.primaryDark,
      primarySoft: primarySoft ?? this.primarySoft,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      inkFaint: inkFaint ?? this.inkFaint,
      line: line ?? this.line,
      credit: credit ?? this.credit,
      creditSoft: creditSoft ?? this.creditSoft,
      debit: debit ?? this.debit,
      debitSoft: debitSoft ?? this.debitSoft,
      chartSeries: chartSeries ?? this.chartSeries,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      inkFaint: Color.lerp(inkFaint, other.inkFaint, t)!,
      line: Color.lerp(line, other.line, t)!,
      credit: Color.lerp(credit, other.credit, t)!,
      creditSoft: Color.lerp(creditSoft, other.creditSoft, t)!,
      debit: Color.lerp(debit, other.debit, t)!,
      debitSoft: Color.lerp(debitSoft, other.debitSoft, t)!,
      chartSeries: t < 0.5 ? chartSeries : other.chartSeries,
    );
  }
}

/// Shorthand so every screen just writes `context.colors.ink` instead
/// of `Theme.of(context).extension<AppColors>()!.ink`.
extension AppColorsX on BuildContext {
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;
}