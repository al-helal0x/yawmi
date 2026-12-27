// OWNER: Member 5. Recitation on the page (contracts/mushaf.md section 6). Pure Dart, lives in memory only:
// nothing is written anywhere. No Quran text here: it is read from the parsed file.
import 'mushaf_logic.dart';
import 'mushaf_pages.dart';
import 'quran_text_parser.dart';

class AyahRef {
  const AyahRef(this.surah, this.ayah);
  final int surah;
  final int ayah;

  @override
  bool operator ==(Object other) => other is AyahRef && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);
}

class ReciteSession {
  ReciteSession._(this.page, this._units, this._hidden);

  /// The page being recited.
  final int page;

  /// In page order: the ayahs being recited and their display units.
  final Map<AyahRef, List<String>> _units;

  /// The indexes of the units still hidden.
  final Map<AyahRef, Set<int>> _hidden;

  /// The units of an ayah. null when the ayah is not part of the session (shown as when reading).
  List<String>? unitsOf(AyahRef ayah) => _units[ayah];

  bool isHidden(AyahRef ayah, int unit) => _hidden[ayah]?.contains(unit) ?? false;

  /// The first ayah with something hidden. null when everything is shown.
  AyahRef? get current {
    for (final ayah in _units.keys) {
      if (_hidden[ayah]!.isNotEmpty) return ayah;
    }
    return null;
  }

  void reveal(AyahRef ayah, int unit) => _hidden[ayah]?.remove(unit);

  /// Shows the whole of [current].
  void revealCurrent() {
    final ayah = current;
    if (ayah != null) _hidden[ayah]!.clear();
  }
}

/// Recitation of [page] from [from] (or from its first ayah) to its end.
/// Throws [StateError] when the text lacks an ayah of the page.
ReciteSession startRecite(MushafPage page, QuranText text, [AyahRef? from]) {
  final units = <AyahRef, List<String>>{};
  final hidden = <AyahRef, Set<int>>{};
  var started = from == null;
  for (final g in page.groups) {
    final ayat = text.ayat(g.surah, g.ayahFrom, g.ayahTo);
    for (var i = 0; i < ayat.length; i++) {
      final ref = AyahRef(g.surah, g.ayahFrom + i);
      if (ref == from) started = true;
      if (!started) continue;
      // the basmala has its own line and is not recited here
      final words = reciteUnits(splitBasmala(ref.surah, ref.ayah, ayat[i]).rest);
      units[ref] = <String>[for (final w in words) w.text];
      hidden[ref] = <int>{
        for (var w = 0; w < words.length; w++)
          if (words[w].hidden) w,
      };
    }
  }
  return ReciteSession._(page.number, units, hidden);
}
