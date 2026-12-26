// OWNER: Member 5. Loads the bundled Quran text (contracts/quran_reader.md sections 1 and 5). Works offline.
// Used by the reader and by the recitation session (member 4): import this file and call loadAyat.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'quran_text_parser.dart';

export 'quran_text_parser.dart';

const String kQuranTextAsset = 'assets/quran/quran-uthmani.txt';

Future<String> _fromAsset() => rootBundle.loadString(kQuranTextAsset, cache: false);

Future<String> Function() _source = _fromAsset;
Future<QuranText>? _cached;

/// The whole parsed text, read once. A failed load is not kept, so the next call tries again.
Future<QuranText> loadQuranText() => _cached ??= _load();

Future<QuranText> _load() async {
  try {
    return parseQuranText(await _source());
  } catch (_) {
    _cached = null;
    rethrow;
  }
}

/// Ayahs [from]..[to] (inclusive) of [surah], verbatim. See [QuranText.ayat] for the edge cases.
/// Completes with an error when the file cannot be loaded.
Future<List<String>> loadAyat(int surah, int from, int to) async => (await loadQuranText()).ayat(surah, from, to);

/// Tests: replaces the file with a fake source (null restores the asset) and forgets what was read.
@visibleForTesting
void setQuranTextSourceForTest(Future<String> Function()? source) {
  _source = source ?? _fromAsset;
  _cached = null;
}
