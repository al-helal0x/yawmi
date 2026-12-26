// OWNER: Member 5. Page / surah / juz index of the mushaf, built from the static rows
// [surah, ayah, page, juz, hizb, rub]. Numbers only. Pure Dart: the rows are passed in.

/// The ayahs of one surah that sit on one page.
class MushafGroup {
  MushafGroup(this.surah, this.ayahFrom, this.ayahTo);
  final int surah;
  final int ayahFrom;
  int ayahTo;
}

class MushafPage {
  MushafPage(this.number, this.juzFrom) : juzTo = juzFrom;
  final int number;
  final int juzFrom;
  int juzTo;
  final List<MushafGroup> groups = <MushafGroup>[];
}

class Mushaf {
  const Mushaf(this.pages, this.surahStart, this.juzStart);

  /// pages[0] is page 1.
  final List<MushafPage> pages;

  /// Surah number / juz number -> the page where it starts.
  final Map<int, int> surahStart;
  final Map<int, int> juzStart;

  MushafPage page(int number) => pages[number - 1];

  int clampPage(int number) => number < 1 ? 1 : (number > pages.length ? pages.length : number);
}

/// [rows] must be in mushaf order.
Mushaf buildMushaf(List<List<int>> rows) {
  final pages = <MushafPage>[];
  final surahStart = <int, int>{};
  final juzStart = <int, int>{};
  for (final r in rows) {
    final surah = r[0];
    final ayah = r[1];
    final number = r[2];
    final juz = r[3];
    surahStart.putIfAbsent(surah, () => number);
    juzStart.putIfAbsent(juz, () => number);
    if (pages.isEmpty || pages.last.number != number) pages.add(MushafPage(number, juz));
    final page = pages.last;
    page.juzTo = juz;
    if (page.groups.isEmpty || page.groups.last.surah != surah) {
      page.groups.add(MushafGroup(surah, ayah, ayah));
    } else {
      page.groups.last.ayahTo = ayah;
    }
  }
  return Mushaf(pages, surahStart, juzStart);
}

/// 123 -> ١٢٣
String arabicDigits(int n) {
  const digits = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => digits[int.parse(c)]).join();
}
