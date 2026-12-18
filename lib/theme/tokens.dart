import 'package:material_ui/material_ui.dart';

/// Vynt design tokens.
///
/// The palette is built from the brand's own colors (deep plum #320943,
/// lavender haze #F3E2FB, magenta #DC40A4) instead of neutral greys, so every
/// surface carries a little of the record-sleeve purple.
abstract final class VyntColors {
  // Dark
  static const night = Color(0xFF12041A); // app background, a plum-black
  static const plum = Color(0xFF320943); // brand plum, raised surfaces
  static const grape = Color(0xFF45175A); // pressed / selected surfaces
  static const haze = Color(0xFFF3E2FB); // primary text on dark
  static const orchid = Color(0xFFB8A1C6); // secondary text on dark
  static const line = Color(0x33F3E2FB); // hairlines on dark

  // Light
  static const paper = Color(0xFFF8F0FC);
  static const card = Color(0xFFFFFFFF);
  static const lilac = Color(0xFFEBDAF4);
  static const ink = Color(0xFF320943);
  static const inkSoft = Color(0xFF7A5C88);
  static const lineLight = Color(0x22320943);

  // Accent
  static const magenta = Color(0xFFDC40A4);
  static const violet = Color(0xFF8A3FFC);
  static const live = Color(0xFFFF4D6D);

  /// Only used for the wordmark, the vinyl sheen and the record button.
  static const brandGradient = LinearGradient(
    colors: [violet, magenta],
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
  );
}

abstract final class VyntFonts {
  static const display = 'Unbounded';
  static const body = 'InstrumentSans';
}

abstract final class VyntRadii {
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const pill = 999.0;
}

abstract final class VyntSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const page = 20.0; // horizontal page gutter
}

abstract final class VyntMotion {
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 460);
  static const emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
  static const spring = Curves.easeOutBack;
  static const out = Curves.easeOutCubic;

  /// Honour the OS "reduce motion" setting.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}
