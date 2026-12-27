// OWNER: Member 5. contracts/mushaf.md section 2 against contracts/test_vectors/mushaf.json (every case).
// The vectors hold numbers only: the text is read from the bundled asset. No Quran text here.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/reader/mushaf_logic.dart';
import 'package:yawmi/features/quran/reader/quran_text_parser.dart';
import 'package:yawmi/shared/quran_data.dart';

String _read(List<String> paths) => File(paths.firstWhere((p) => File(p).existsSync())).readAsStringSync();

List<Map<String, dynamic>> _list(dynamic value) => (value as List).cast<Map<String, dynamic>>();

List<String> _marks(List<Bookmark> marks) => [for (final m in marks) '${m.surah}:${m.ayah}@${m.at}'];

void main() {
  final vectors = jsonDecode(
    _read(['../contracts/test_vectors/mushaf.json', 'contracts/test_vectors/mushaf.json']),
  ) as Map<String, dynamic>;
  final text = parseQuranText(_read(['assets/quran/quran-uthmani.txt', 'mobile/assets/quran/quran-uthmani.txt']));

  test('splitBasmala و units و reciteUnits على كل آيات المتجه', () {
    for (final v in _list(vectors['ayat'])) {
      final surah = v['surah'] as int;
      final ayah = v['ayah'] as int;
      final source = text.ayat(surah, ayah, ayah).single;
      final split = splitBasmala(surah, ayah, source);
      final where = '$surah:$ayah';
      expect(split.basmala != null, v['basmala'], reason: where);
      final basmala = split.basmala;
      expect(basmala == null ? split.rest : '$basmala ${split.rest}', source, reason: where);
      final u = units(split.rest);
      expect(u.join(' '), split.rest, reason: where);
      expect([for (final x in u) x.split(' ').length], v['tokensPerUnit'], reason: where);
      final recite = reciteUnits(split.rest);
      expect(recite.where((x) => x.hidden).length, v['hidden'], reason: where);
      expect(recite.take(2).any((x) => x.hidden), isFalse, reason: where);
    }
  });

  test('units: رمز بلا حرف في أول النص يلتحق بالكلمة التالية', () {
    // U+06DE is a mark, U+0628 and U+062C are single letters
    expect(units('\u06DE \u0628 \u06D6 \u062C'), ['\u06DE \u0628 \u06D6', '\u062C']);
  });

  test('search على كل حالات المتجه', () {
    for (final v in _list(vectors['search'])) {
      final result = search(v['q'] as String, kSurahNames);
      expect(result.page, v['page'], reason: 'q=${v['q']}');
      expect(result.surahs, v['surahs'], reason: 'q=${v['q']}');
    }
  });

  test('toggle على كل حالات المتجه', () {
    List<Bookmark> read(dynamic value) => [
          for (final m in _list(value))
            Bookmark(surah: m['surah'] as int, ayah: m['ayah'] as int, at: m['at'] as String),
        ];
    for (final v in _list(vectors['bookmarks'])) {
      final result = toggle(read(v['start']), v['surah'] as int, v['ayah'] as int, v['at'] as String);
      expect(_marks(result), _marks(read(v['result'])));
    }
  });
}
