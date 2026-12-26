import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Change these and the whole app follows.
abstract final class C {
  static const ink = Color(0xFF1D1D1F);
  static const grey = Color(0xFF5F5F66);
  static const line = Color(0xFFE6E6E8);
  static const fill = Color(0xFFF3F3F4);
  static const page = Color(0xFFFAFAFA);
  static const lime = Color(0xFFDFFF4A);
  static const orange = Color(0xFFFF7A3D);
  static const red = Color(0xFFD92D20);

  /// Habit colours.
  static const habits = [
    Color(0xFFFF7A3D),
    Color(0xFF3B5BF0),
    Color(0xFF35B58A),
    Color(0xFFDF78F2),
    Color(0xFFF2B01E),
    Color(0xFFD93A30),
  ];
}

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

/// The text colour that is readable on [bg]. Always at least 4.5 to 1.
Color onColor(Color bg) => contrast(C.ink, bg) >= 4.5
    ? C.ink
    : contrast(Colors.white, bg) >= 4.5
    ? Colors.white
    : Colors.black;

const softShadow = [
  BoxShadow(color: Color(0x0F000000), blurRadius: 18, offset: Offset(0, 6)),
  BoxShadow(color: Color(0x0A000000), blurRadius: 2, offset: Offset(0, 1)),
];

abstract final class T {
  static const title = TextStyle(
    fontFamily: 'Syne',
    fontWeight: FontWeight.w700,
    fontSize: 27,
    height: 1.2,
    letterSpacing: -.3,
    color: C.ink,
  );

  /// Syne's old-style figures sit low, so numbers use Inter.
  static const number = TextStyle(
    fontFamily: 'Inter',
    fontWeight: FontWeight.w600,
    fontSize: 27,
    height: 1.2,
    letterSpacing: -.8,
    color: C.ink,
    // Every digit is as wide as the next, so counting up doesn't jitter.
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const heading = TextStyle(
    fontFamily: 'Syne',
    fontWeight: FontWeight.w700,
    fontSize: 19,
    height: 1.25,
    color: C.ink,
  );
  static const strong = TextStyle(
    fontWeight: FontWeight.w600,
    fontSize: 16,
    color: C.ink,
  );
  static const small = TextStyle(fontSize: 14, height: 1.35, color: C.grey);
}

ThemeData appTheme() => ThemeData(
  fontFamily: 'Inter',
  fontFamilyFallback: const ['Apple Color Emoji', 'Noto Color Emoji'],
  scaffoldBackgroundColor: C.page,
  colorScheme: ColorScheme.fromSeed(
    seedColor: C.orange,
    primary: C.ink,
    surface: Colors.white,
  ),
  textSelectionTheme: const TextSelectionThemeData(cursorColor: C.orange),
  bottomSheetTheme: const BottomSheetThemeData(
    dragHandleColor: Color(0xFFD5D5DA),
    dragHandleSize: Size(36, 5),
  ),
  snackBarTheme: const SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: C.ink,
    actionTextColor: C.lime,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
    ),
  ),
);
