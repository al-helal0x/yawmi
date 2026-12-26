// OWNER: Member 5. What the reader remembers on this device only: last page, font size, dark mode.
import 'package:shared_preferences/shared_preferences.dart';

const double kFontMin = 18;
const double kFontMax = 48;
const double kFontStep = 2;
const double kFontDefault = 28;

const _pageKey = 'quran_reader_page';
const _fontKey = 'quran_reader_font';
const _darkKey = 'quran_reader_dark';

class QuranReaderPrefs {
  const QuranReaderPrefs({this.page, this.font = kFontDefault, this.dark});
  final int? page;
  final double font;

  /// null = follow the app theme.
  final bool? dark;
}

Future<QuranReaderPrefs> loadReaderPrefs() async {
  final p = await SharedPreferences.getInstance();
  final font = p.getDouble(_fontKey) ?? kFontDefault;
  return QuranReaderPrefs(page: p.getInt(_pageKey), font: font.clamp(kFontMin, kFontMax).toDouble(), dark: p.getBool(_darkKey));
}

Future<void> saveReaderPage(int page) async {
  await (await SharedPreferences.getInstance()).setInt(_pageKey, page);
}

Future<void> saveReaderFont(double font) async {
  await (await SharedPreferences.getInstance()).setDouble(_fontKey, font);
}

Future<void> saveReaderDark(bool dark) async {
  await (await SharedPreferences.getInstance()).setBool(_darkKey, dark);
}
