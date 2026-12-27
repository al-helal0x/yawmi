// OWNER: Member 5. Bookmarks, kept on this device only (contracts/mushaf.md sections 0 and 5),
// and the page of an ayah from the static rows. Numbers only.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../../../shared/quran_data.dart';
import '../../../shared/quran_surah_meta.dart';
import 'mushaf_logic.dart';

const _marksKey = 'quran_reader_marks';

bool _exists(int surah, int ayah) => surah >= 1 && surah <= 114 && ayah >= 1 && ayah <= kAyahCounts[surah - 1];

/// The page holding an ayah that exists. The rows are the 6236 ayahs in mushaf order.
int pageOfAyah(int surah, int ayah) {
  var index = ayah - 1;
  for (var s = 1; s < surah; s++) {
    index += kAyahCounts[s - 1];
  }
  return kQuranRows[index][2];
}

/// Newest first, as saved. An entry that cannot be read is left out.
Future<List<Bookmark>> loadMarks() async {
  final raw = (await SharedPreferences.getInstance()).getString(_marksKey);
  final out = <Bookmark>[];
  if (raw == null) return out;
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return out;
  }
  if (decoded is! List) return out;
  for (final item in decoded) {
    if (item is! Map) continue;
    final surah = item['surah'];
    final ayah = item['ayah'];
    final at = item['at'];
    if (surah is int && ayah is int && at is String && _exists(surah, ayah)) {
      out.add(Bookmark(surah: surah, ayah: ayah, at: at));
    }
  }
  return out;
}

Future<void> saveMarks(List<Bookmark> marks) async {
  final data = [
    for (final m in marks) {'surah': m.surah, 'ayah': m.ayah, 'at': m.at},
  ];
  await (await SharedPreferences.getInstance()).setString(_marksKey, jsonEncode(data));
}
