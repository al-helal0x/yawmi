// OWNER: Member 4. CSV helpers — a literal port of web/src/features/settings/backup/csv.ts (Member 2), so a CSV
// written by one platform reads identically on the other. UTF-8 with BOM, comma separated, CRLF line ends. Pure Dart.
import 'dart:convert';

const String kCsvBom = '\uFEFF';

/// Cells starting with these would run as formulas in Excel/Sheets: they are prefixed with an apostrophe on export.
/// (Same expression as the web `FORMULA_START`: `= + @ TAB CR`, or `-` unless the whole cell is a plain number.)
final RegExp kFormulaStart = RegExp(r'^[=+@\t\r]|^-(?![\d.]+$)');

String guardCell(String s) => kFormulaStart.hasMatch(s) ? "'$s" : s;

/// Inverse of [guardCell] for imported text (only when the apostrophe really guards a formula trigger).
String unguardCell(String s) => s.startsWith("'") && kFormulaStart.hasMatch(s.substring(1)) ? s.substring(1) : s;

String _scalar(Object v) {
  // JS prints 5.0 as "5"; keep the same text on both platforms.
  if (v is double && v.isFinite && v == v.truncateToDouble()) return v.toInt().toString();
  return v.toString();
}

String _cellText(Object? v) {
  if (v == null) return '';
  if (v is List) return v.map((e) => e == null ? 'null' : _scalar(e)).join(';');
  if (v is Map) return jsonEncode(v);
  if (v is String) return guardCell(v);
  return _scalar(v);
}

String _quote(String s) => RegExp(r'["\,\r\n]').hasMatch(s) || s != s.trim() ? '"${s.replaceAll('"', '""')}"' : s;

/// Rows -> CSV text (BOM, header = [columns], CRLF).
String toCsv(List<Map<String, dynamic>> rows, {List<String>? columns}) {
  final cols = columns ?? csvColumns(rows);
  final lines = <String>[cols.join(',')];
  for (final r in rows) {
    final cells = [for (final c in cols) _quote(_cellText(r[c]))];
    if (cells.length == 1 && cells.first.isEmpty) cells[0] = '""'; // a lone empty field would be a blank line
    lines.add(cells.join(','));
  }
  return '$kCsvBom${lines.join('\r\n')}\r\n';
}

/// Columns of an exported table: id, created_at, updated_at, deleted_at first, then the rest in row order;
/// never `user_id` / `search` (same as the web `columnsOf`).
List<String> csvColumns(List<Map<String, dynamic>> rows) {
  final seen = <String>{};
  final rest = <String>[];
  for (final r in rows) {
    for (final k in r.keys) {
      if (k == 'user_id' || k == 'search' || !seen.add(k)) continue;
      rest.add(k);
    }
  }
  const first = ['id', 'created_at', 'updated_at', 'deleted_at'];
  return [...first.where(seen.contains), ...rest.where((k) => !first.contains(k))];
}

/// One table -> CSV. Soft-deleted rows are left out (a CSV is for reading; the JSON backup keeps everything).
String tableToCsv(List<Map<String, dynamic>> rows) => toCsv([
      for (final r in rows)
        if (r['deleted_at'] == null) r
    ]);

/// RFC 4180 parser: quoted fields, escaped quotes, embedded newlines, CRLF/LF/CR. Strips a BOM.
List<List<String>> parseCsv(String text, {String delimiter = ','}) {
  final s = text.startsWith(kCsvBom) ? text.substring(1) : text;
  final rows = <List<String>>[];
  var row = <String>[];
  final cur = StringBuffer();
  var inQ = false;
  var any = false;
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (inQ) {
      if (ch == '"') {
        if (i + 1 < s.length && s[i + 1] == '"') {
          cur.write('"');
          i++;
        } else {
          inQ = false;
        }
      } else {
        cur.write(ch);
      }
    } else if (ch == '"') {
      inQ = true;
      any = true;
    } else if (ch == delimiter) {
      row.add(cur.toString());
      cur.clear();
      any = true;
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < s.length && s[i + 1] == '\n') i++;
      if (any || cur.isNotEmpty) {
        row.add(cur.toString());
        rows.add(row);
      }
      row = <String>[];
      cur.clear();
      any = false;
    } else {
      cur.write(ch);
      any = true;
    }
  }
  if (any || cur.isNotEmpty) {
    row.add(cur.toString());
    rows.add(row);
  }
  return rows;
}

/// Excel in many locales writes `;`: pick it when the header line has no comma.
String detectDelimiter(String text) {
  final t = text.startsWith(kCsvBom) ? text.substring(1) : text;
  final first = t.split(RegExp(r'\r?\n')).first;
  return !first.contains(',') && first.contains(';') ? ';' : ',';
}

/// 128-bit FNV-style hash -> UUID-shaped id, so the same note always maps to the same id (re-importing never
/// duplicates). Literal port of the web `derivedId` (UTF-16 code units, 32-bit wrap-around arithmetic).
String derivedId(String seed) {
  final parts = <int>[];
  for (var k = 0; k < 4; k++) {
    var h = (0x811c9dc5 ^ ((k * 0x9e3779b1) & 0xffffffff)) & 0xffffffff;
    for (var i = 0; i < seed.length; i++) {
      h = ((h ^ seed.codeUnitAt(i)) * 0x01000193) & 0xffffffff;
    }
    parts.add(h);
  }
  final hex = parts.map((p) => p.toRadixString(16).padLeft(8, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-4${hex.substring(13, 16)}-8${hex.substring(17, 20)}-${hex.substring(20, 32)}';
}

/// Tags: a JSON array, or words separated by ; , ، | (de-duplicated).
List<String> parseTags(String s) {
  final t = s.trim();
  if (t.isEmpty) return const [];
  if (t.startsWith('[')) {
    try {
      final v = jsonDecode(t);
      if (v is List) return [for (final x in v) x.toString().trim()].where((x) => x.isNotEmpty).toList();
    } catch (_) {/* fall through */}
  }
  final out = <String>[];
  for (final x in t.split(RegExp(r'[;,،|]'))) {
    final w = x.trim();
    if (w.isNotEmpty && !out.contains(w)) out.add(w);
  }
  return out;
}
