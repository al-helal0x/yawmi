// OWNER: Member 5. The tools shown over the page after a tap (contracts/mushaf.md section 4,
// design/screens/quran/tools.png): a top bar and a bottom sheet. Lay it in a Stack above the page.
import 'package:flutter/material.dart';
import '../library/quran_library_logic.dart' show surahName;
import 'mushaf_page_view.dart';
import 'mushaf_pages.dart';
import 'quran_reader_prefs.dart';
import 'quran_reader_strings.dart';

class MushafTools extends StatefulWidget {
  const MushafTools({
    super.key,
    required this.page,
    required this.pageCount,
    required this.pageAt,
    required this.theme,
    required this.font,
    required this.onBack,
    required this.onIndex,
    required this.onPage,
    required this.onFont,
    required this.onTheme,
    this.onBookmark,
    this.bookmarked = false,
    this.onRecite,
  });

  final MushafPage page;
  final int pageCount;

  /// Names the surah under the thumb while the slider is dragged.
  final MushafPage Function(int number) pageAt;
  final ReaderTheme theme;
  final double font;

  final VoidCallback onBack;
  final VoidCallback onIndex;

  /// The slider was released on another page.
  final ValueChanged<int> onPage;
  final ValueChanged<double> onFont;
  final ValueChanged<ReaderTheme> onTheme;

  /// Gets the first ayah of the page. null shows the button disabled.
  final void Function(int surah, int ayah)? onBookmark;

  /// The first ayah of the page is marked: the button is filled, and pressing it removes the mark.
  final bool bookmarked;

  /// Gets the page number. null shows the button disabled.
  final ValueChanged<int>? onRecite;

  @override
  State<MushafTools> createState() => _MushafToolsState();
}

class _MushafToolsState extends State<MushafTools> {
  /// The slider position while it is being dragged.
  int? _drag;

  MushafPalette get _palette => MushafPalette.of(widget.theme);

  String _names(MushafPage page) => page.groups.map((g) => surahName(g.surah)).join('، ');

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _topBar(),
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            // scrolls on a very short screen
            child: SingleChildScrollView(child: _bottomSheet()),
          ),
        ),
      ],
    );
  }

  Widget _topBar() {
    final p = _palette;
    final page = widget.page;
    final bookmark = widget.onBookmark;
    final info = '${QuranReaderStrings.juzHeader(page.juzFrom, page.juzTo)} · '
        '${QuranReaderStrings.pageArabic(page.number)}';
    return Material(
      color: p.bar,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            _Button(
              palette: p,
              tooltip: QuranReaderStrings.back,
              onPressed: widget.onBack,
              child: const Icon(Icons.arrow_back, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    QuranReaderStrings.surah(_names(page)),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.ink),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(info, style: TextStyle(fontSize: 12, color: p.muted), overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              selected: widget.bookmarked,
              child: _Button(
                palette: p,
                primary: widget.bookmarked,
                tooltip: widget.bookmarked ? QuranReaderStrings.removeMark : QuranReaderStrings.addMark,
                onPressed:
                    bookmark == null ? null : () => bookmark(page.groups.first.surah, page.groups.first.ayahFrom),
                child: const Text(QuranReaderStrings.bookmark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomSheet() {
    final p = _palette;
    final number = widget.page.number;
    final recite = widget.onRecite;
    return Material(
      color: p.bar,
      elevation: 4,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _slider(),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _fontButton(QuranReaderStrings.fontDown, QuranReaderStrings.smaller, -kFontStep)),
              const SizedBox(width: 8),
              Expanded(child: _fontButton(QuranReaderStrings.fontUp, QuranReaderStrings.bigger, kFontStep)),
            ]),
            const SizedBox(height: 12),
            _themes(),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: _Button(palette: p, onPressed: widget.onIndex, child: const Text(QuranReaderStrings.index)),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _Button(
                  palette: p,
                  primary: true,
                  onPressed: recite == null ? null : () => recite(number),
                  child: const Text(QuranReaderStrings.recitePage, textAlign: TextAlign.center),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _slider() {
    final p = _palette;
    final shown = _drag ?? widget.page.number;
    // the surah names follow the thumb
    final names = _names(widget.pageAt(shown));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Text(
              '${QuranReaderStrings.pageArabic(shown)} · $names',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.ink),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(QuranReaderStrings.ofPages(widget.pageCount), style: TextStyle(fontSize: 12, color: p.muted)),
        ]),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: p.primary,
            inactiveTrackColor: p.segment,
            thumbColor: p.primary,
            tickMarkShape: SliderTickMarkShape.noTickMark,
          ),
          child: Slider(
            min: 1,
            max: widget.pageCount.toDouble(),
            // one step is one page, also for a screen reader
            divisions: widget.pageCount - 1,
            value: shown.toDouble(),
            semanticFormatterCallback: (v) => QuranReaderStrings.pageArabic((v + 0.5).floor()),
            onChanged: (v) => setState(() => _drag = (v + 0.5).floor()),
            onChangeEnd: (v) {
              final target = (v + 0.5).floor();
              setState(() => _drag = null);
              if (target != widget.page.number) widget.onPage(target);
            },
          ),
        ),
      ],
    );
  }

  Widget _fontButton(String label, String tooltip, double step) {
    final next = (widget.font + step).clamp(kFontMin, kFontMax).toDouble();
    return _Button(
      palette: _palette,
      tooltip: tooltip,
      onPressed: next == widget.font ? null : () => widget.onFont(next),
      child: Text(label),
    );
  }

  Widget _themes() {
    final p = _palette;
    const names = <ReaderTheme, String>{
      ReaderTheme.light: QuranReaderStrings.themeLight,
      ReaderTheme.paper: QuranReaderStrings.themePaper,
      ReaderTheme.night: QuranReaderStrings.themeNight,
    };
    return Material(
      color: p.segment,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          children: [
            for (final entry in names.entries)
              Expanded(
                child: Semantics(
                  selected: entry.key == widget.theme,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      backgroundColor: entry.key == widget.theme ? p.bar : Colors.transparent,
                      foregroundColor: p.ink,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      textStyle: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontWeight: entry.key == widget.theme ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                    onPressed: () => widget.onTheme(entry.key),
                    child: Text(entry.value),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A flat rounded button, at least 44 by 44.
class _Button extends StatelessWidget {
  const _Button({
    required this.palette,
    required this.onPressed,
    required this.child,
    this.tooltip,
    this.primary = false,
  });

  final MushafPalette palette;
  final VoidCallback? onPressed;
  final Widget child;
  final String? tooltip;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final button = TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        backgroundColor: primary ? palette.primary : palette.control,
        foregroundColor: primary ? palette.onPrimary : palette.ink,
        disabledBackgroundColor: palette.control,
        disabledForegroundColor: palette.muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onPressed,
      child: child,
    );
    final message = tooltip;
    return message == null ? button : Tooltip(message: message, child: button);
  }
}
