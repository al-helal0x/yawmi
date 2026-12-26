// OWNER: Manager
import 'package:flutter/material.dart';
import 'enums.dart';

const kBrand = Color(0xFF0F5C5C);
const kBrandDark = Color(0xFF0A3F3F);
const kBrandLight = Color(0xFFDCEBE8);
const kBrandMid = Color(0xFF7FB5AD);
const kInk = Color(0xFF16201F);
const kMuted = Color(0xFF4A5553);
const kLine = Color(0xFFC5CECB);
const kTrack = Color(0xFFE4E9E7);
const kFill = Color(0xFFEEF2F1);
const kWarn = Color(0xFFE9B949);
const double kCardRadius = 16;
const double kButtonRadius = 12;
const kAccent = Color(0xFFF59E0B);
const kCanvas = Color(0xFFF4F6F5);

const Map<BlockKind, Color> kBlockColors = {
  BlockKind.university: Color(0xFF2563EB),
  BlockKind.course: Color(0xFF7C3AED),
  BlockKind.commute: Color(0xFF64748B),
  BlockKind.prayer: Color(0xFF0F5C5C),
  BlockKind.sleep: Color(0xFF334155),
  BlockKind.free: Color(0xFF16A34A),
  BlockKind.work: Color(0xFFEA580C),
  BlockKind.other: Color(0xFF94A3B8),
};

ThemeData buildTheme(Brightness b) {
  final light = b == Brightness.light;
  final seeded = ColorScheme.fromSeed(seedColor: kBrand, brightness: b);
  final button = RoundedRectangleBorder(borderRadius: BorderRadius.circular(kButtonRadius));
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    fontFamily: 'IBMPlexSansArabic',
    colorScheme: light ? seeded.copyWith(primary: kBrand, onPrimary: Colors.white, onSurface: kInk, onSurfaceVariant: kMuted, outlineVariant: kLine) : seeded,
    scaffoldBackgroundColor: light ? kCanvas : null,
    appBarTheme: AppBarTheme(backgroundColor: light ? kCanvas : null, scrolledUnderElevation: 0),
    cardTheme: CardThemeData(
      color: light ? Colors.white : null,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: button)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: button)),
  );
}
