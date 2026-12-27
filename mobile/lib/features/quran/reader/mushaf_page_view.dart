// OWNER: Member 5. One mushaf page (contracts/mushaf.md section 3, design/screens/quran/page.png):
// surah name and juz on top, the surah frame and basmala where a surah starts, flowing text,
// then the position bar and the page number. No buttons.
import 'package:flutter/material.dart';
import '../../../shared/quran_surah_meta.dart';
import '../../../shared/theme.dart';
import '../library/quran_library_logic.dart' show surahName;
import 'mushaf_ayat.dart';
import 'mushaf_logic.dart';
import 'mushaf_pages.dart';
import 'mushaf_recite.dart';
import 'quran_reader_prefs.dart';
import 'quran_reader_strings.dart';
import 'quran_text.dart';

/// Colours of the page (contracts/mushaf.md section 4).
class MushafPalette {
  const MushafPalette({
    required this.paper,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.frameFill,
    required this.frameInk,
    required this.track,
    required this.bar,
    required this.control,
    required this.segment,
    required this.primary,
    required this.onPrimary,
    required this.highlight,
  });

  final Color paper;
  final Color ink;
  final Color muted;

  /// Ayah numbers and the outer line of the surah frame.
  final Color accent;
  final Color frameFill;
  final Color frameInk;
  final Color track;

  /// The tools: their background, plain buttons, the theme switch and the filled button.
  final Color bar;
  final Color control;
  final Color segment;
  final Color primary;
  final Color onPrimary;

  /// Behind the chosen ayah.
  final Color highlight;

  static MushafPalette of(ReaderTheme theme) {
    switch (theme) {
      case ReaderTheme.light:
        return light;
      case ReaderTheme.paper:
        return warm;
      case ReaderTheme.night:
        return night;
    }
  }

  static const light = MushafPalette(
    paper: Colors.white,
    ink: kInk,
    muted: kMuted,
    accent: kBrand,
    frameFill: kBrandLight,
    frameInk: kBrandDark,
    track: kTrack,
    bar: Colors.white,
    control: kFill,
    segment: kTrack,
    primary: kBrand,
    onPrimary: Colors.white,
    highlight: kBrandLight,
  );

  static const warm = MushafPalette(
    paper: Color(0xFFFBF8EF),
    ink: kInk,
    muted: kMuted,
    accent: kBrand,
    frameFill: kBrandLight,
    frameInk: kBrandDark,
    track: kTrack,
    bar: Colors.white,
    control: kFill,
    segment: kTrack,
    primary: kBrand,
    onPrimary: Colors.white,
    highlight: kBrandLight,
  );

  static const night = MushafPalette(
    paper: Color(0xFF0F1716),
    ink: Color(0xFFE8EFED),
    muted: Color(0xFF9AA8A5),
    accent: kBrandMid,
    frameFill: Color(0xFF1A2625),
    frameInk: Color(0xFFE8EFED),
    track: Color(0xFF1A2625),
    bar: Color(0xFF1A2625),
    control: Color(0xFF223130),
    segment: Color(0xFF0F1716),
    primary: kBrandMid,
    onPrimary: Color(0xFF0F1716),
    highlight: Color(0xFF123B3B),
  );
}

class MushafPageView extends StatelessWidget {
  const MushafPageView({
    super.key,
    required this.page,
    required this.palette,
    required this.font,
    required this.pageCount,
    this.text,
    this.placeholder,
    this.selected,
    this.onAyahLongPress,
    this.recite,
    this.onReveal,
    this.banner,
    this.bottom,
  });

  final MushafPage page;
  final MushafPalette palette;
  final double font;
  final int pageCount;

  /// null while the text is loading or unavailable: [placeholder] is shown instead.
  final QuranText? text;
  final Widget? placeholder;

  /// The ayah whose options are open.
  final AyahRef? selected;
  final ValueChanged<AyahRef>? onAyahLongPress;

  /// null while reading.
  final ReciteSession? recite;
  final void Function(AyahRef ayah, int unit)? onReveal;

  /// Fixed under the header.
  final Widget? banner;

  /// Takes the place of the position bar and page number.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        if (banner != null) banner!,
        // keyed: the recitation bars come and go around it, and the scroll position must stay
        Expanded(key: const ValueKey('mushaf-body'), child: _body()),
        bottom ?? _footer(),
      ],
    );
  }

  Widget _header() {
    final names = page.groups.map((g) => surahName(g.surah)).join('، ');
    final style = TextStyle(fontSize: 12, color: palette.muted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Row(
        children: [
          Expanded(child: Text(QuranReaderStrings.surah(names), style: style, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 12),
          Text(QuranReaderStrings.juzHeader(page.juzFrom, page.juzTo), style: style),
        ],
      ),
    );
  }

  Widget _body() {
    final data = text;
    if (data == null) return Center(child: placeholder);
    final children = <Widget>[];
    try {
      for (final g in page.groups) {
        final ayat = data.ayat(g.surah, g.ayahFrom, g.ayahTo);
        if (g.ayahFrom == 1) {
          final split = splitBasmala(g.surah, 1, ayat[0]);
          ayat[0] = split.rest;
          children.add(_SurahFrame(surah: g.surah, palette: palette));
          final basmala = split.basmala;
          if (basmala != null) children.add(_basmala(basmala));
        }
        children.add(_ayat(g.surah, g.ayahFrom, ayat));
      }
    } on StateError {
      return const Center(child: Text(QuranReaderStrings.textUnavailable));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  Widget _basmala(String basmala) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 4),
      child: Text(
        basmala,
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: TextStyle(fontFamily: 'AmiriQuran', fontSize: font, height: 2.0, color: palette.ink),
      ),
    );
  }

  Widget _ayat(int surah, int first, List<String> ayat) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: MushafAyat(
        key: ValueKey(surah),
        surah: surah,
        first: first,
        ayat: ayat,
        palette: palette,
        font: font,
        selected: selected,
        onLongPress: onAyahLongPress,
        recite: recite,
        onReveal: onReveal,
      ),
    );
  }

  Widget _footer() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: Container(
              height: 3,
              color: palette.track,
              // fills from the right, as the mushaf is read
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: page.number / pageCount,
                heightFactor: 1,
                child: const ColoredBox(color: kBrandMid),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(arabicDigits(page.number), style: TextStyle(fontSize: 13, color: palette.muted)),
        ],
      ),
    );
  }
}

/// The ornamented frame at the start of a surah: name, where it was revealed, number of ayahs.
class _SurahFrame extends StatelessWidget {
  const _SurahFrame({required this.surah, required this.palette});
  final int surah;
  final MushafPalette palette;

  @override
  Widget build(BuildContext context) {
    final small = TextStyle(fontSize: 11, color: palette.frameInk);
    final medinan = kMedinanSurahs.contains(surah);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        border: Border.all(color: palette.accent),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        decoration: BoxDecoration(
          color: palette.frameFill,
          border: Border.all(color: kBrandMid),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          children: [
            Text(medinan ? QuranReaderStrings.medinan : QuranReaderStrings.meccan, style: small),
            Expanded(
              child: Text(
                QuranReaderStrings.frameTitle(surahName(surah)),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 21, color: palette.frameInk),
              ),
            ),
            Text(QuranReaderStrings.ayahCount(kAyahCounts[surah - 1]), style: small),
          ],
        ),
      ),
    );
  }
}
