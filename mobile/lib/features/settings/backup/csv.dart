// OWNER: Member 4. CSV helpers (RFC 4180, UTF-8 with BOM). Pure Dart.
import 'dart:convert';

const String kCsvBom = '\uFEFF';

String _cell(Object? v) {
  String s;
  if (v == null) {
    s = '';
  } else if (v is List && v.every((e) => e is String || e is num || e is bool)) {
    s = v.join(';'); // tags etc.: a;b;c
  } else if (v is Map || v is List) {
    s = jsonEncode(v);
  } else {
    s = v.toString();
  }
  if (s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r')) {
    s = '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

/// Ordered union of the keys of [rows] (first row's order first).
List<String> csvColumns(List<Map<String, dynamic>> rows) {
  final cols = <String>[];
  final seen = <String>{};
  for (final r in rows) {
    for (final k in r.keys) {
      if (seen.add(k)) cols.add(k);
    }
  }
  return cols;
}

/// Header = column names, then one line per row. UTF-8 BOM first so Excel opens Arabic correctly.
String toCsv(List<Map<String, dynamic>> rows, {List<String>? columns}) {
  final cols = columns ?? csvColumns(rows);
  final b = StringBuffer(kCsvBom)..write(cols.map(_cell).join(',')); // names are plain identifiers
  for (final r in rows) {
    b
      ..write('\r\n')
      ..write(cols.map((c) => _cell(r[c])).join(','));
  }
  b.write('\r\n');
  return b.toString();
}

/// Parses CSV text into rows of cells. Handles BOM, quotes, doubled quotes, CRLF/LF and newlines inside quotes.
/// Fully empty lines are skipped.
List<List<String>> parseCsv(String input) {
  var text = input.startsWith(kCsvBom) ? input.substring(1) : input;
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  var cellStarted = false;

  void endCell() {
    row.add(cell.toString());
    cell.clear();
    cellStarted = false;
  }

  void endRow() {
    endCell();
    if (!(row.length == 1 && row.first.isEmpty)) rows.add(row);
    row = <String>[];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(c);
      }
      continue;
    }
    if (c == '"' && !cellStarted) {
      inQuotes = true;
      cellStarted = true;
    } else if (c == ',') {
      endCell();
    } else if (c == '\r') {
      if (i + 1 < text.length && text[i + 1] == '\n') i++;
      endRow();
    } else if (c == '\n') {
      endRow();
    } else {
      cell.write(c);
      cellStarted = true;
    }
  }
  if (cellStarted || cell.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}
