import 'package:flutter/material.dart';

class XColors {
  static const bg = Color(0xFF060203);
  static const surface = Color(0xFF14080B);
  static const surface2 = Color(0xFF2A1015);
  static const primary = Color(0xFFFF1E2D);
  static const primaryDeep = Color(0xFF9E0010);
  static const glow = Color(0xFFFF4D5A);
  static const good = Color(0xFF00E676);
  static const warn = Color(0xFFFFB300);
  static const text = Color(0xFFFFFFFF);
  static const textDim = Color(0xFFC9AEB3);
}

const kDeveloper = 'Adfaya Fathin Arya';
const kWebsite = 'adfayafathinarya.my.id';
const kWebsiteUrl = 'https://adfayafathinarya.my.id';

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: XColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: XColors.primary,
      secondary: XColors.glow,
      surface: XColors.surface,
    ),
  );
}
