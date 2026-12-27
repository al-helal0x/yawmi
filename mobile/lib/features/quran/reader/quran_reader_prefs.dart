// OWNER: Member 5. What the reader remembers on this device only: last page, font size, theme.
import 'package:shared_preferences/shared_preferences.dart';

const double kFontMin = 18;
const double kFontMax = 48;
const double kFontStep = 2;
const double kFontDefault = 23;

const _pageKey = 'quran_reader_page';
const _fontKey = 'quran_reader_font';
const _themeKey = 'quran_reader_theme';

/// The dark switch of the earlier reader: read once no theme was chosen yet, never written.
const _darkKey = 'quran_reader_dark';

enum ReaderTheme { light, paper, night }

class QuranReaderPrefs {
  const QuranReaderPrefs({this.page, this.font = kFontDefault, this.theme});
  final int? page;
  final double font;

  /// null = nothing chosen: paper, or night when the app itself is dark.
  final ReaderTheme? theme;
}

ReaderTheme? _readTheme(SharedPreferences p) {
  final name = p.getString(_themeKey);
  for (final theme in ReaderTheme.values) {
    if (theme.name == name) return theme;
  }
  final dark = p.getBool(_darkKey);
  if (dark == null) return null;
  return dark ? ReaderTheme.night : ReaderTheme.paper;
}

Future<QuranReaderPrefs> loadReaderPrefs() async {
  final p = await SharedPreferences.getInstance();
  final font = p.getDouble(_fontKey) ?? kFontDefault;
  return QuranReaderPrefs(
      page: p.getInt(_pageKey), font: font.clamp(kFontMin, kFontMax).toDouble(), theme: _readTheme(p));
}

Future<void> saveReaderPage(int page) async {
  await (await SharedPreferences.getInstance()).setInt(_pageKey, page);
}

Future<void> saveReaderFont(double font) async {
  await (await SharedPreferences.getInstance()).setDouble(_fontKey, font);
}

Future<void> saveReaderTheme(ReaderTheme theme) async {
  await (await SharedPreferences.getInstance()).setString(_themeKey, theme.name);
}
