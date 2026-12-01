import 'package:flutter/material.dart';

/// Shared design tokens for the Divine Passport mobile experience.
class DP {
  static const navy = Color(0xFF09245A);
  static const navy2 = Color(0xFF123D86);
  static const card = Color(0xFFFFFFFF);
  static const blue = Color(0xFF0866D8);
  static const gold = Color(0xFFD6AC55);
  static const goldLight = Color(0xFFE5C574);
  static const danger = Color(0xFFC9302C);
  static const ok = Color(0xFF1F9D55);
  static const radius = 18.0;
  static const buttonRadius = 13.0;

  /// Elegant serif for headings and scripture (matches the logo).
  static const serif = 'Playfair';

  /// Clean sans-serif used for everything else.
  static const sans = 'Jakarta';
}

class DPColors extends ThemeExtension<DPColors> {
  final Color bg,
      surface,
      surface2,
      inputBg,
      text,
      muted,
      border,
      blueInk,
      goldSoft;
  const DPColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.inputBg,
    required this.text,
    required this.muted,
    required this.border,
    required this.blueInk,
    required this.goldSoft,
  });

  static const light = DPColors(
    bg: Color(0xFFF4F8FD),
    surface: Colors.white,
    surface2: Color(0xFFEAF2FC),
    inputBg: Color(0xFFF2F7FD),
    text: Color(0xFF0B1B3D),
    muted: Color(0xFF3F4D63),
    border: Color(0xFFD8E4F2),
    blueInk: Color(0xFF0756B5),
    goldSoft: Color(0xFFE8F1FE),
  );

  static const dark = DPColors(
    bg: DP.navy,
    surface: Color(0xFF172747),
    surface2: Color(0xFF1D3154),
    inputBg: DP.navy2,
    text: Color(0xFFFFFFFF),
    muted: Color(0xFFC9D3E3),
    border: Color(0xFF2B3D5E),
    blueInk: Color(0xFFD8E4FA),
    goldSoft: Color(0xFF352F25),
  );

  @override
  DPColors copyWith() => this;

  @override
  DPColors lerp(ThemeExtension<DPColors>? other, double t) => this;
}

extension DPThemeX on BuildContext {
  DPColors get dp => Theme.of(this).extension<DPColors>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? DPColors.dark : DPColors.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: DP.blue,
    brightness: brightness,
    primary: DP.blue,
    secondary: DP.gold,
    surface: c.surface,
  );
  OutlineInputBorder border(Color color, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: w),
      );
  return ThemeData(
    useMaterial3: true,
    fontFamily: DP.sans,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
    textTheme: _textTheme(brightness, c),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.text,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    dividerColor: c.border,
    iconTheme: IconThemeData(color: c.muted),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: border(c.border),
      enabledBorder: border(c.border),
      focusedBorder: border(DP.blue, 1.5),
      errorBorder: border(DP.danger),
      focusedErrorBorder: border(DP.danger, 1.5),
      hintStyle: TextStyle(color: c.muted),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      indicatorColor: const Color(0xFFE5F0FF),
      elevation: 0,
      height: 72,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected) ? DP.blue : c.muted,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 11,
            height: 1.2,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? DP.blue : c.muted,
          )),
    ),
  );
}

/// Sans body text at a slightly heavier default weight so it reads crisply,
/// with the big display/headline styles set in the serif.
TextTheme _textTheme(Brightness brightness, DPColors c) {
  final base = (brightness == Brightness.dark
          ? Typography.material2021().white
          : Typography.material2021().black)
      .apply(fontFamily: DP.sans, bodyColor: c.text, displayColor: c.text);
  TextStyle? serif(TextStyle? s) =>
      s?.copyWith(fontFamily: DP.serif, fontWeight: FontWeight.w700);
  TextStyle? solid(TextStyle? s) => s?.copyWith(fontWeight: FontWeight.w500);
  return base.copyWith(
    displayLarge: serif(base.displayLarge),
    displayMedium: serif(base.displayMedium),
    displaySmall: serif(base.displaySmall),
    headlineLarge: serif(base.headlineLarge),
    headlineMedium: serif(base.headlineMedium),
    headlineSmall: serif(base.headlineSmall),
    bodyLarge: solid(base.bodyLarge),
    bodyMedium: solid(base.bodyMedium),
    bodySmall: solid(base.bodySmall),
  );
}

/// A restrained cool-white background behind member screens.
BoxDecoration pageBackground(BuildContext context) {
  return const BoxDecoration(color: Color(0xFFF4F8FD));
}
