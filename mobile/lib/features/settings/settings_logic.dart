// OWNER: Member 4. Pure helpers for the settings form (no Flutter imports).
import 'dart:convert';

import '../../shared/models/models.dart';

/// Converts Arabic-Indic / Persian digits and the Arabic decimal separator to ASCII.
String normalizeDigits(String s) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.runes) {
    final c = String.fromCharCode(ch);
    final a = arabic.indexOf(c);
    final p = persian.indexOf(c);
    if (a >= 0) {
      b.write(a);
    } else if (p >= 0) {
      b.write(p);
    } else if (c == '٫' || c == ',' || c == '،') {
      b.write('.');
    } else {
      b.write(c);
    }
  }
  return b.toString().trim();
}

/// Parses a number within [min]..[max]; null when empty/invalid/out of range.
double? parseBounded(String? raw, {required double min, required double max}) {
  if (raw == null) return null;
  final v = double.tryParse(normalizeDigits(raw));
  if (v == null || v.isNaN || v < min || v > max) return null;
  return v;
}

int? parseIntBounded(String? raw, {required int min, required int max}) {
  if (raw == null) return null;
  final v = int.tryParse(normalizeDigits(raw));
  if (v == null || v < min || v > max) return null;
  return v;
}

/// Identity of what the main settings form shows: it is rebuilt only when this changes, so saving the separate prayer
/// section (`prayer_settings`) does not throw away what is being typed in the form.
String settingsFormKey(UserSettings s) => jsonEncode(s.toJson()
  ..remove('prayer_settings')
  ..remove('field_state')
  ..remove('updated_at'));


/// The sync failure reason shown in Settings (so a failure is never a bare "sync failed"). Pure: masks UUIDs and long token-like strings,
/// collapses whitespace and cuts to 400 characters. Never includes row content by itself (the engine only keeps the exception text).
String? syncReasonText(String? raw) {
  if (raw == null) return null;
  var t = raw
      .replaceAll(RegExp(r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'), '<id>')
      .replaceAll(RegExp(r'eyJ[A-Za-z0-9_\-]{10,}(\.[A-Za-z0-9_\-]{5,}){0,2}'), '<token>')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (t.isEmpty) return null;
  if (t.length > 400) t = '${t.substring(0, 400)}…';
  return t;
}
