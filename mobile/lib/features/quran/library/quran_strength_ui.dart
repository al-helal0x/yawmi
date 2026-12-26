// OWNER: Member 5. Name and colour of a strength category. The colour is always shown together with the name.
import 'package:flutter/material.dart';
import 'quran_library_strings.dart';
import 'quran_strength.dart';

String strengthName(QuranStrength? s) => switch (s) {
      QuranStrength.solid => QuranLibraryStrings.solid,
      QuranStrength.soon => QuranLibraryStrings.soon,
      QuranStrength.weak => QuranLibraryStrings.weak,
      null => QuranLibraryStrings.none,
    };

Color strengthColor(QuranStrength? s) => switch (s) {
      QuranStrength.solid => const Color(0xFF16A34A),
      QuranStrength.soon => const Color(0xFFF59E0B),
      QuranStrength.weak => const Color(0xFFEA580C),
      null => const Color(0xFF94A3B8),
    };
