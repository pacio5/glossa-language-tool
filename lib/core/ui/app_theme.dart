import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Centralized Glossa theme, aligned with the mockup (cream/dark palette,
/// green accent, Geist + Source Serif typography for the document).
abstract final class AppTheme {
  /// Green accent of the mockup (oklch 0.58 0.15 150 ≈).
  static const accent = Color(0xFF1E9E5A);

  /// Serif font for the document body (as in the mockup).
  static TextStyle docTextStyle({
    required Color color,
    double fontSize = 17,
    double height = 1.7,
  }) {
    return GoogleFonts.sourceSerif4(
      color: color,
      fontSize: fontSize,
      height: height,
    );
  }

  static ThemeData light() => _build(_lightTokens);

  static ThemeData dark() => _build(_darkTokens);

  static ThemeData _build(_Tokens t) {
    final base = ThemeData(brightness: t.brightness);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: t.brightness,
        ).copyWith(
          primary: accent,
          onPrimary: Colors.white,
          surface: t.surface,
          onSurface: t.text,
          surfaceContainerLowest: t.panel,
          surfaceContainerLow: t.panel,
          surfaceContainer: t.chip,
          surfaceContainerHigh: t.chip,
          surfaceContainerHighest: t.chip,
          onSurfaceVariant: t.muted,
          outline: t.faint,
          outlineVariant: t.border,
          error: t.strike,
        );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: t.canvas,
      dividerColor: t.border,
      dividerTheme: DividerThemeData(color: t.border, space: 1, thickness: 1),
      textTheme: GoogleFonts.geistTextTheme(base.textTheme).apply(
        bodyColor: t.text,
        displayColor: t.text,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: t.chrome,
        foregroundColor: t.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.geist(
          color: t.text,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: t.tabTrack,
        selectedColor: t.surface,
        side: BorderSide(color: t.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        showCheckmark: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: t.btnBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: t.btnBorder),
        ),
      ),
      extensions: [
        GlossaColors(
          canvas: t.canvas,
          panel: t.panel,
          surface: t.surface,
          border: t.border,
          faint: t.faint,
          softText: t.softText,
          strike: t.strike,
        ),
      ],
    );
  }

  static const _lightTokens = _Tokens(
    brightness: Brightness.light,
    canvas: Color(0xFFFAF9F6),
    chrome: Color(0xFFFFFFFF),
    panel: Color(0xFFFAF9F6),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFECEBE6),
    text: Color(0xFF232320),
    softText: Color(0xFF3A3A36),
    muted: Color(0xFF74736D),
    faint: Color(0xFF9B9A93),
    tabTrack: Color(0xFFF0EFEA),
    chip: Color(0xFFF0EFEA),
    btnBorder: Color(0xFFE0DFD8),
    strike: Color(0xFFB0140C),
  );

  static const _darkTokens = _Tokens(
    brightness: Brightness.dark,
    canvas: Color(0xFF161618),
    chrome: Color(0xFF1C1C1F),
    panel: Color(0xFF1C1C1F),
    surface: Color(0xFF232327),
    border: Color(0xFF2C2C30),
    text: Color(0xFFEDEDEC),
    softText: Color(0xFFCFCFCA),
    muted: Color(0xFF9A9AA0),
    faint: Color(0xFF74747A),
    tabTrack: Color(0xFF26262A),
    chip: Color(0xFF26262A),
    btnBorder: Color(0xFF3A3A40),
    strike: Color(0xFFE6948C),
  );
}

/// Set of mockup color tokens not covered by the ColorScheme.
class _Tokens {
  const _Tokens({
    required this.brightness,
    required this.canvas,
    required this.chrome,
    required this.panel,
    required this.surface,
    required this.border,
    required this.text,
    required this.softText,
    required this.muted,
    required this.faint,
    required this.tabTrack,
    required this.chip,
    required this.btnBorder,
    required this.strike,
  });

  final Brightness brightness;
  final Color canvas;
  final Color chrome;
  final Color panel;
  final Color surface;
  final Color border;
  final Color text;
  final Color softText;
  final Color muted;
  final Color faint;
  final Color tabTrack;
  final Color chip;
  final Color btnBorder;
  final Color strike;
}

/// Extra app colors accessible via `Theme.of(context).extension`.
@immutable
class GlossaColors extends ThemeExtension<GlossaColors> {
  const GlossaColors({
    required this.canvas,
    required this.panel,
    required this.surface,
    required this.border,
    required this.faint,
    required this.softText,
    required this.strike,
  });

  final Color canvas;
  final Color panel;
  final Color surface;
  final Color border;
  final Color faint;
  final Color softText;
  final Color strike;

  static GlossaColors of(BuildContext context) =>
      Theme.of(context).extension<GlossaColors>()!;

  @override
  GlossaColors copyWith({
    Color? canvas,
    Color? panel,
    Color? surface,
    Color? border,
    Color? faint,
    Color? softText,
    Color? strike,
  }) {
    return GlossaColors(
      canvas: canvas ?? this.canvas,
      panel: panel ?? this.panel,
      surface: surface ?? this.surface,
      border: border ?? this.border,
      faint: faint ?? this.faint,
      softText: softText ?? this.softText,
      strike: strike ?? this.strike,
    );
  }

  @override
  GlossaColors lerp(GlossaColors? other, double t) {
    if (other == null) return this;
    return GlossaColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      border: Color.lerp(border, other.border, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      softText: Color.lerp(softText, other.softText, t)!,
      strike: Color.lerp(strike, other.strike, t)!,
    );
  }
}
