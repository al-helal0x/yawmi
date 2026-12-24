// OWNER: Manager. Contract phase4_prayer.md §7: no blaming or punishing wording in the prayer UI strings.
// Scans every file under lib/features whose path contains both "prayer" and "strings".
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

const bannedAr = <String>[
  'فشل', 'تأخر', 'ضاع', 'ضيع', 'ضيّع', 'فاتت', 'فاتك', 'فوّت', 'كسل', 'تقصير', 'قصّر', 'عقاب', 'عقوب', 'خسر', 'خسارة',
  'إهمال', 'مهمل', 'سيئ', 'سيء', 'ذنب', 'تفريط', 'تهاون', 'لم تصلّ', 'لم تلتزم', 'غبت',
];
const bannedEn = <String>['failed', 'fail', 'late', 'lost', 'missed', 'miss', 'penalty', 'guilt', 'shame', 'lazy'];

/// Content of every single- or double-quoted literal on a line (identifiers and comments are not scanned).
Iterable<String> literals(String src) sync* {
  final re = RegExp(r'''(['"])((?:\\.|(?!\1)[^\\\n])*)\1''');
  for (final m in re.allMatches(src)) {
    yield m.group(2)!;
  }
}

void main() {
  final root = Directory('lib/features');
  final files = root
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) {
        final p = f.path.replaceAll('\\', '/').toLowerCase();
        return p.endsWith('.dart') && (p.contains('prayer') || p.contains('timer') || p.contains('habit') || p.contains('field') || p.contains('quran')) && p.contains('strings');
      })
      .toList();

  test('the prayer strings files are found', () => expect(files, isNotEmpty));

  for (final f in files) {
    test('no blaming language: ${f.path}', () {
      final hits = <String>[];
      for (final s in literals(f.readAsStringSync())) {
        for (final w in bannedAr) {
          if (s.contains(w)) hits.add('$w <- $s');
        }
        for (final w in bannedEn) {
          if (RegExp('\\b$w\\b', caseSensitive: false).hasMatch(s)) hits.add('$w <- $s');
        }
      }
      expect(hits, isEmpty);
    });
  }
}
