import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Palet "Aurora": teal -> biru laut, aksen jingga hangat (senada logo).
  static const primary = Color(0xFF0B8A7B);
  static const primaryDeep = Color(0xFF0A6F8E);
  static const primaryDark = Color(0xFF075A52);
  static const primarySoft = Color(0xFFD5F3EE);
  static const gradStart = Color(0xFF12A594);
  static const sun = Color(0xFFFF9F43);
  static const lightBg = Color(0xFFF3F8F7);
  static const lightInk = Color(0xFF10282A);
  static const lightMuted = Color(0xFF5A7375);
  static const lightBorder = Color(0xFFC8DAD7);
  static const lightFill = Color(0xFFDFEBE9);
  static const darkBg = Color(0xFF0A1517);
  static const darkCard = Color(0xFF112327);
  static const darkInk = Color(0xFFEAF6F4);
  static const darkMuted = Color(0xFF8DAEAA);
  static const darkBorder = Color(0xFF24403E);
  static const darkFill = Color(0xFF16302F);
  static const green = Color(0xFF16A34A);
  static const danger = Color(0xFFDC2626);
}

extension Pal on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get bg => isDark ? AppColors.darkBg : AppColors.lightBg;
  Color get card => isDark ? AppColors.darkCard : Colors.white;
  Color get ink => isDark ? AppColors.darkInk : AppColors.lightInk;
  Color get muted => isDark ? AppColors.darkMuted : AppColors.lightMuted;
  Color get border => isDark ? AppColors.darkBorder : AppColors.lightBorder;
  Color get fill => isDark ? AppColors.darkFill : AppColors.lightFill;
  Color get accent => isDark ? const Color(0xFF4FD8C2) : AppColors.primary;
  Color get softIndigo =>
      isDark ? const Color(0xFF123736) : const Color(0xFFE3F5F2);
}

enum Tone { indigo, yellow, green, red, gray }

class ToneColors {
  const ToneColors(this.bg, this.fg);
  final Color bg;
  final Color fg;
}

ToneColors toneOf(BuildContext c, Tone t) {
  final d = c.isDark;
  switch (t) {
    case Tone.indigo:
      return d
          ? const ToneColors(Color(0xFF14423E), Color(0xFFA7EDE0))
          : const ToneColors(Color(0xFFD5F3EE), Color(0xFF075A52));
    case Tone.yellow:
      return d
          ? const ToneColors(Color(0xFF4A3A12), Color(0xFFFDE68A))
          : const ToneColors(Color(0xFFFEF3C7), Color(0xFF92400E));
    case Tone.green:
      return d
          ? const ToneColors(Color(0xFF123B27), Color(0xFF86EFAC))
          : const ToneColors(Color(0xFFDCFCE7), Color(0xFF166534));
    case Tone.red:
      return d
          ? const ToneColors(Color(0xFF4A1D1D), Color(0xFFFCA5A5))
          : const ToneColors(Color(0xFFFEE2E2), Color(0xFF991B1B));
    case Tone.gray:
      return d
          ? const ToneColors(Color(0xFF273449), Color(0xFFCBD5E1))
          : const ToneColors(Color(0xFFE2E8F0), Color(0xFF475569));
  }
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final ink = dark ? AppColors.darkInk : AppColors.lightInk;
  final base = ThemeData(
    brightness: b,
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: b,
    ).copyWith(primary: AppColors.primary),
  );
  final text = GoogleFonts.interTextTheme(base.textTheme)
      .apply(bodyColor: ink, displayColor: ink);
  return base.copyWith(
    scaffoldBackgroundColor: dark ? AppColors.darkBg : AppColors.lightBg,
    textTheme: text,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
