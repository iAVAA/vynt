import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Extra semantic colors that ColorScheme doesn't cover.
@immutable
class VyntPalette extends ThemeExtension<VyntPalette> {
  const VyntPalette({
    required this.textMuted,
    required this.line,
    required this.raised,
    required this.pressed,
  });

  final Color textMuted;
  final Color line;
  final Color raised;
  final Color pressed;

  static VyntPalette of(BuildContext context) =>
      Theme.of(context).extension<VyntPalette>()!;

  @override
  VyntPalette copyWith({Color? textMuted, Color? line, Color? raised, Color? pressed}) =>
      VyntPalette(
        textMuted: textMuted ?? this.textMuted,
        line: line ?? this.line,
        raised: raised ?? this.raised,
        pressed: pressed ?? this.pressed,
      );

  @override
  VyntPalette lerp(VyntPalette? other, double t) {
    if (other == null) return this;
    return VyntPalette(
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      line: Color.lerp(line, other.line, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      pressed: Color.lerp(pressed, other.pressed, t)!,
    );
  }
}

abstract final class VyntTheme {
  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        background: VyntColors.night,
        surface: VyntColors.plum,
        text: VyntColors.haze,
        palette: const VyntPalette(
          textMuted: VyntColors.orchid,
          line: VyntColors.line,
          raised: Color(0xFF220A2E),
          pressed: VyntColors.grape,
        ),
      );

  static ThemeData light() => _build(
        brightness: Brightness.light,
        background: VyntColors.paper,
        surface: VyntColors.card,
        text: VyntColors.ink,
        palette: const VyntPalette(
          textMuted: VyntColors.inkSoft,
          line: VyntColors.lineLight,
          raised: VyntColors.card,
          pressed: VyntColors.lilac,
        ),
      );

  static TextTheme _text(Color c, Color muted) {
    TextStyle d(double size, FontWeight w, {double h = 1.1, double ls = -0.2}) =>
        TextStyle(
          fontFamily: VyntFonts.display,
          fontSize: size,
          fontWeight: w,
          height: h,
          letterSpacing: ls,
          color: c,
        );
    TextStyle b(double size, FontWeight w, {double h = 1.4, Color? color}) =>
        TextStyle(
          fontFamily: VyntFonts.body,
          fontSize: size,
          fontWeight: w,
          height: h,
          color: color ?? c,
        );
    return TextTheme(
      displayLarge: d(44, FontWeight.w800, ls: -1.2),
      displayMedium: d(34, FontWeight.w800, ls: -0.8),
      displaySmall: d(28, FontWeight.w700, ls: -0.6),
      headlineLarge: d(24, FontWeight.w700, ls: -0.4),
      headlineMedium: d(20, FontWeight.w700, ls: -0.3),
      headlineSmall: d(17, FontWeight.w700, ls: -0.2, h: 1.2),
      titleLarge: b(19, FontWeight.w700, h: 1.25),
      titleMedium: b(16, FontWeight.w600, h: 1.3),
      titleSmall: b(14, FontWeight.w600, h: 1.3),
      bodyLarge: b(16, FontWeight.w400, h: 1.45),
      bodyMedium: b(14.5, FontWeight.w400, h: 1.45),
      bodySmall: b(12.5, FontWeight.w400, h: 1.4, color: muted),
      labelLarge: b(15, FontWeight.w600, h: 1.2),
      labelMedium: b(13, FontWeight.w600, h: 1.2),
      labelSmall: b(11.5, FontWeight.w500, h: 1.2, color: muted),
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color text,
    required VyntPalette palette,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: VyntColors.magenta,
      onPrimary: Colors.white,
      secondary: VyntColors.violet,
      onSecondary: Colors.white,
      tertiary: VyntColors.magenta,
      onTertiary: Colors.white,
      error: const Color(0xFFFF5C7A),
      onError: Colors.white,
      surface: surface,
      onSurface: text,
      surfaceContainerHighest: palette.pressed,
      surfaceContainerHigh: palette.raised,
      surfaceContainer: palette.raised,
      surfaceContainerLow: background,
      onSurfaceVariant: palette.textMuted,
      outline: palette.line,
      outlineVariant: palette.line,
    );
    final textTheme = _text(text, palette.textMuted);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      fontFamily: VyntFonts.body,
      textTheme: textTheme,
      extensions: [palette],
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerTheme: DividerThemeData(color: palette.line, thickness: 0.6, space: 0.6),
      iconTheme: IconThemeData(color: text, size: 24),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: text,
        titleTextStyle: textTheme.headlineSmall,
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? const Color(0xFF1C0827) : VyntColors.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: palette.textMuted.withValues(alpha: 0.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(VyntRadii.lg + 4)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? const Color(0xFF1C0827) : VyntColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VyntRadii.lg)),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? VyntColors.haze : VyntColors.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? VyntColors.ink : VyntColors.haze,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VyntRadii.md)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1F0A2B) : VyntColors.card,
        hintStyle: textTheme.bodyLarge?.copyWith(color: palette.textMuted),
        labelStyle: textTheme.bodyMedium?.copyWith(color: palette.textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VyntRadii.md),
          borderSide: BorderSide(color: palette.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VyntRadii.md),
          borderSide: BorderSide(color: palette.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VyntRadii.md),
          borderSide: const BorderSide(color: VyntColors.magenta, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VyntRadii.md),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VyntRadii.md),
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: VyntColors.magenta,
          foregroundColor: Colors.white,
          disabledBackgroundColor: VyntColors.magenta.withValues(alpha: 0.35),
          minimumSize: const Size.fromHeight(54),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VyntRadii.pill)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: const Size.fromHeight(54),
          side: BorderSide(color: palette.line, width: 1.2),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VyntRadii.pill)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: VyntColors.magenta,
          textStyle: textTheme.labelLarge,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: VyntColors.magenta),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}
