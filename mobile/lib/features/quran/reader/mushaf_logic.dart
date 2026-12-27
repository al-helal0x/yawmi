// OWNER: Member 5. Pure functions of contracts/mushaf.md section 2 (reference: tools/mushaf_reference.py).
// Pure Dart. No Quran text here: the text is always passed in and returned as written.

final RegExp _letter = RegExp(r'[\u0621-\u064a\u0671-\u06d3]');
final RegExp _tashkeel = RegExp(r'[\u064b-\u065f\u0670\u0640]');
final RegExp _surahWord = RegExp(r'^(سورة|سوره)\s+');
final RegExp _alefForms = RegExp('[أإآٱ]');
final RegExp _digitsOnly = RegExp(r'^[0-9]+$');

class BasmalaSplit {
  const BasmalaSplit(this.basmala, this.rest);

  /// null when the ayah does not open with a separate basmala line.
  final String? basmala;
  final String rest;
}

/// In ayah 1 of every surah except 1 and 9 the basmala is the first four words.
BasmalaSplit splitBasmala(int surah, int ayah, String text) {
  if (ayah != 1 || surah == 1 || surah == 9) return BasmalaSplit(null, text);
  final words = text.split(' ');
  return BasmalaSplit(words.take(4).join(' '), words.skip(4).join(' '));
}

/// Display words. A token without a letter (a pause or section mark) joins the word before it,
/// or the next one when it comes first. Joining the units with a space gives [text] back.
List<String> units(String text) {
  final out = <String>[];
  final lead = <String>[];
  for (final token in text.split(' ')) {
    if (_letter.hasMatch(token)) {
      out.add(<String>[...lead, token].join(' '));
      lead.clear();
    } else if (out.isNotEmpty) {
      out[out.length - 1] = '${out.last} $token';
    } else {
      lead.add(token);
    }
  }
  return out;
}

class ReciteUnit {
  const ReciteUnit(this.text, this.hidden);
  final String text;
  final bool hidden;
}

List<ReciteUnit> reciteUnits(String text, [int visible = 2]) {
  final all = units(text);
  return <ReciteUnit>[for (var i = 0; i < all.length; i++) ReciteUnit(all[i], i >= visible)];
}

class MushafSearch {
  const MushafSearch(this.page, this.surahs);
  final int? page;
  final List<int> surahs;
}

String _normalize(String s) {
  return s
      .replaceAll(_tashkeel, '')
      .trim()
      .replaceFirst(_surahWord, '')
      .replaceAll(_alefForms, 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');
}

String _latinDigits(String s) {
  var out = s;
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < arabic.length; i++) {
    out = out.replaceAll(arabic[i], '$i');
  }
  return out;
}

/// [names] holds the 114 surah names, surah 1 first.
MushafSearch search(String query, List<String> names) {
  final q = _normalize(query);
  if (q.isEmpty) return MushafSearch(null, <int>[for (var s = 1; s <= 114; s++) s]);
  final digits = _latinDigits(q);
  if (_digitsOnly.hasMatch(digits)) {
    // A number too long for an int is out of both ranges.
    final n = int.tryParse(digits) ?? 0;
    return MushafSearch(n >= 1 && n <= 604 ? n : null, <int>[if (n >= 1 && n <= 114) n]);
  }
  return MushafSearch(null, <int>[
    for (var i = 0; i < names.length; i++)
      if (_normalize(names[i]).contains(q)) i + 1,
  ]);
}

class Bookmark {
  const Bookmark({required this.surah, required this.ayah, required this.at});
  final int surah;
  final int ayah;
  final String at;
}

/// Newest first. Marking a marked ayah removes it. [marks] is not changed.
List<Bookmark> toggle(List<Bookmark> marks, int surah, int ayah, String at) {
  bool same(Bookmark m) => m.surah == surah && m.ayah == ayah;
  if (marks.any(same)) return marks.where((m) => !same(m)).toList();
  return <Bookmark>[Bookmark(surah: surah, ayah: ayah, at: at), ...marks];
}
