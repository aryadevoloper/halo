import 'package:flutter/material.dart';

class C {
  static const bg = Color(0xFF05070F);
  static const blue = Color(0xFF1F7BFF);
  static const blueLight = Color(0xFF59A8FF);
  static const panel = Color(0xE6091024);
  static const silver = Color(0xFFD7DCE8);
  static const line = Color(0xFF22335C);
  static const danger = Color(0xFFFF6B7A);
}

ThemeData buildTheme() {
  const radius = BorderRadius.all(Radius.circular(10));
  OutlineInputBorder border(Color c) =>
      OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c));
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(primary: C.blue, secondary: C.blueLight),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF0E1A3A),
      border: border(C.line),
      enabledBorder: border(C.line),
      focusedBorder: border(C.blueLight),
      labelStyle: const TextStyle(color: C.silver),
    ),
  );
}

/// Pindah layar dengan fade, mengganti layar sekarang.
Future<T?> fadeTo<T>(BuildContext context, Widget page) {
  return Navigator.of(context).pushReplacement<T, void>(PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 600),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, anim, __, child) =>
        FadeTransition(opacity: anim, child: child),
  ));
}
