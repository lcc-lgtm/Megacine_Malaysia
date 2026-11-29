import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  // 60% L0 Base Canvas (Deep Slate-Obsidian #090D16)
  static const Color canvas = Color(0xFF090D16);
  static const Color canvasMuted = Color(0xFF0F172A);

  // 30% L1 Elevated Glass Surface & Crisp Cards
  static const Color surface = Color(0xFF0F172A);
  static const Color surfaceAlt = Color(0xFF1E293B);
  static const Color glassSurface = Color(0xC70F172A); // rgba(15, 23, 42, 0.78)
  static const Color slotRecessed = Color(0xCC020617); // rgba(2, 6, 23, 0.80)

  // Borders
  static const Color border = Color(0xFF334155);
  static const Color borderGlass = Color(0x8C334155);
  static const Color borderCrisp = Color(0xFF334155);
  static const Color borderSubtle = Color(0xFF1E293B);
  static const Color borderStrong = Color(0xFF475569);

  // Four-Tier Ink Hierarchy
  static const Color inkPrimary = Color(0xFFF8FAFC);   // #f8fafc
  static const Color inkSecondary = Color(0xFFCBD5E1); // #cbd5e1 (slate-300)
  static const Color inkMuted = Color(0xFF94A3B8);     // #94a3b8 (slate-400)
  static const Color inkDim = Color(0xFF64748B);       // #64748b (slate-500)

  // 10% Single High-Luminance Accent (Electric Emerald #34D399) & Semantic Colors
  static const Color emerald = Color(0xFF34D399);       // #34d399 (emerald-400)
  static const Color emeraldHover = Color(0xFF6EE7B7);  // #6ee7b7
  static const Color obsidianInk = Color(0xFF020617);   // #020617 (slate-950)
  static const Color emeraldTint = Color(0x1A34D399);   // 10% tint
  static const Color emeraldBorder = Color(0x3334D399); // 20% border

  static const Color amber = Color(0xFFFACC15);
  static const Color amberTint = Color(0x26FACC15);
  static const Color coral = Color(0xFFF87171);
  static const Color coralTint = Color(0x26F87171);

  // Transition aliases mapped to emerald / coral for backward compatibility across batches
  static const Color crimson = emerald;
  static const Color crimsonPressed = emeraldHover;
  static const Color crimsonTint = emeraldTint;

  static const Color darkStage = Color(0xFF090D16);
  static const Color darkStageBorder = Color(0xFF1E293B);

  // Motion & Radius Tokens
  static const Duration microDuration = Duration(milliseconds: 180);
  static const Curve microCurve = Cubic(0.16, 1, 0.3, 1);
  static const double radiusCard = 16.0;
  static const double radiusInner = 12.0;

  // Optical Frosted Glass Decoration (Strictly for Top Bars, Floating Docks & Modals)
  static BoxDecoration opticalGlassDecoration({
    double borderRadius = 28.0,
    Color? backgroundColor,
  }) {
    return BoxDecoration(
      color: backgroundColor ?? const Color(0xFF0F172A).withValues(alpha: 0.76),
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.08),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.45),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  // Anti-Polarity Primary CTA Button Style (#34D399 fill + #090D16 bold ink)
  static ButtonStyle get emeraldPrimaryButtonStyle => ElevatedButton.styleFrom(
        backgroundColor: emerald,
        foregroundColor: canvas,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusInner),
        ),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      );

  static TextStyle tabular(TextStyle base) {
    return base.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle monoTabular({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
    Color color = inkSecondary,
  }) {
    return TextStyle(
      fontFamily: 'JetBrains Mono',
      fontFamilyFallback: const ['Cascadia Mono', 'Consolas', 'Roboto Mono', 'SF Mono', 'monospace'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle eyebrow({
    double fontSize = 11,
    FontWeight fontWeight = FontWeight.w700,
    Color color = inkMuted,
    double letterSpacing = 1.2,
  }) {
    return TextStyle(
      fontFamily: 'JetBrains Mono',
      fontFamilyFallback: const ['Cascadia Mono', 'Consolas', 'Roboto Mono', 'SF Mono', 'monospace'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = const ColorScheme.dark(
      primary: emerald,
      onPrimary: obsidianInk,
      primaryContainer: emeraldTint,
      onPrimaryContainer: emerald,
      secondary: inkPrimary,
      onSecondary: obsidianInk,
      secondaryContainer: surfaceAlt,
      onSecondaryContainer: inkPrimary,
      tertiary: amber,
      onTertiary: obsidianInk,
      surface: surface,
      onSurface: inkPrimary,
      surfaceContainerHighest: surfaceAlt,
      onSurfaceVariant: inkSecondary,
      outline: border,
      outlineVariant: borderStrong,
      error: coral,
      onError: obsidianInk,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      dividerColor: borderSubtle,
      fontFamily: 'Inter',
      fontFamilyFallback: const ['Segoe UI', 'Roboto', 'SF Pro Display', 'sans-serif'],
      dividerTheme: const DividerThemeData(
        color: borderSubtle,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: glassSurface,
        foregroundColor: inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          color: inkPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(color: inkPrimary),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: const BorderSide(color: borderCrisp, width: 1),
        ),
      ),
    );
  }
}
