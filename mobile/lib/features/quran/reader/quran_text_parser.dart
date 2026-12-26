// OWNER: Member 5. Parser of the bundled Tanzil file (contracts/quran_reader.md section 1). Pure Dart.
// The text of an ayah is returned exactly as written: no normalization, no trimming, no cutting.

/// The parsed file: ayahs by surah, and the notice carried by the '#' lines.
class QuranText {
  const QuranText(this._surahs, this.noticeLines);
  final Map<int, Map<int, String>> _surahs;
  final List<String> noticeLines;

  /// Ayahs [from]..[to] of [surah]. Empty when the request itself makes no sense (surah outside 1..114,
  /// from < 1, or to < from). Throws [StateError] when the text does not hold one of the asked ayahs,
  /// so that a caller never gets a shorter list whose indexes are shifted.
  List<String> ayat(int surah, int from, int to) {
    if (surah < 1 || surah > 114 || from < 1 || to < from) return <String>[];
    final out = <String>[];
    for (var a = from; a <= to; a++) {
      final text = _surahs[surah]?[a];
      if (text == null) throw StateError('quran text: missing $surah:$a');
      out.add(text);
    }
    return out;
  }
}

/// Reads lines of the form `surah|ayah|text`. Empty lines and lines starting with '#' are not ayahs.
/// Throws [FormatException] for any other line, or for a file without ayahs.
QuranText parseQuranText(String raw) {
  final surahs = <int, Map<int, String>>{};
  final notice = <String>[];
  final source = raw.startsWith('\uFEFF') ? raw.substring(1) : raw;
  for (var line in source.split('\n')) {
    if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
    if (line.startsWith('#')) {
      notice.add(line);
      continue;
    }
    if (line.trim().isEmpty) continue;
    final first = line.indexOf('|');
    final second = first < 0 ? -1 : line.indexOf('|', first + 1);
    if (second < 0) throw const FormatException('quran text: bad line');
    final surah = int.parse(line.substring(0, first));
    final ayah = int.parse(line.substring(first + 1, second));
    (surahs[surah] ??= <int, String>{})[ayah] = line.substring(second + 1);
  }
  if (surahs.isEmpty) throw const FormatException('quran text: no ayahs');
  return QuranText(surahs, notice);
}
