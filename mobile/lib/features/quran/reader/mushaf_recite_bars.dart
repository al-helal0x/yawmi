// OWNER: Member 5. The bars of the recitation mode (design/screens/quran/recite.png).
import 'package:flutter/material.dart';
import '../../../shared/quran_surah_meta.dart';
import 'mushaf_page_view.dart';
import 'mushaf_recite.dart';
import 'quran_reader_strings.dart';

/// The bar colour is the paper itself in the light theme: the plain button colour keeps the bars visible.
Color _surface(MushafPalette p) => p.bar == p.paper ? p.control : p.bar;

/// Above the text: the ayah being recited.
class ReciteBanner extends StatelessWidget {
  const ReciteBanner({super.key, required this.session, required this.palette});
  final ReciteSession session;
  final MushafPalette palette;

  @override
  Widget build(BuildContext context) {
    final ayah = session.current;
    final title = ayah == null
        ? QuranReaderStrings.reciteAllShown
        : QuranReaderStrings.reciteTitle(ayah.ayah, kAyahCounts[ayah.surah - 1]);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: _surface(palette), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.ink)),
          ),
          if (ayah != null) Text(QuranReaderStrings.tapToReveal, style: TextStyle(fontSize: 13, color: palette.muted)),
        ],
      ),
    );
  }
}

/// Under the text: show the ayah, or finish.
class ReciteButtons extends StatelessWidget {
  const ReciteButtons({
    super.key,
    required this.palette,
    required this.onShowAyah,
    required this.onDone,
  });

  final MushafPalette palette;

  /// null when nothing is hidden.
  final VoidCallback? onShowAyah;
  final VoidCallback onDone;

  ButtonStyle _style(Color background, Color foreground) {
    return TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      backgroundColor: background,
      foregroundColor: foreground,
      disabledBackgroundColor: background,
      disabledForegroundColor: palette.muted,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: TextButton(
              style: _style(_surface(palette), palette.ink),
              onPressed: onShowAyah,
              child: const Text(QuranReaderStrings.showAyah),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextButton(
              style: _style(palette.primary, palette.onPrimary),
              onPressed: onDone,
              child: const Text(QuranReaderStrings.reciteDone),
            ),
          ),
        ],
      ),
    );
  }
}
