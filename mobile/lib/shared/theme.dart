// OWNER: Manager
import 'package:flutter/material.dart';
import 'enums.dart';

const kBrand = Color(0xFF0F766E);
const kAccent = Color(0xFFF59E0B);
const kCanvas = Color(0xFFF8FAFC);

const Map<BlockKind, Color> kBlockColors = {
  BlockKind.university: Color(0xFF2563EB),
  BlockKind.course: Color(0xFF7C3AED),
  BlockKind.commute: Color(0xFF64748B),
  BlockKind.prayer: Color(0xFF0F766E),
  BlockKind.sleep: Color(0xFF334155),
  BlockKind.free: Color(0xFF16A34A),
  BlockKind.work: Color(0xFFEA580C),
  BlockKind.other: Color(0xFF94A3B8),
};

ThemeData buildTheme(Brightness b) => ThemeData(
      useMaterial3: true,
      brightness: b,
      colorSchemeSeed: kBrand,
      scaffoldBackgroundColor: b == Brightness.light ? kCanvas : null,
    );
