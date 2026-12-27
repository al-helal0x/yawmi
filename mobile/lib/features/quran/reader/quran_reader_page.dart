// OWNER: Member 5. Route /quran/read (contracts/mushaf.md): index (surahs, juz, bookmarks), one mushaf page per view as flowing
// text (it does not imitate printed lines), turned by swiping. A tap shows or hides the tools, a long press on an
// ayah opens its options, and the page can be recited with its words hidden. Works offline.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/quran_data.dart';
import '../../../shared/theme.dart';
import '../library/quran_library_logic.dart' show surahName;
import 'mushaf_ayah_sheet.dart';
import 'mushaf_index.dart';
import 'mushaf_logic.dart';
import 'mushaf_marks.dart';
import 'mushaf_page_view.dart';
import 'mushaf_tools.dart';
import 'mushaf_pages.dart';
import 'mushaf_recite.dart';
import 'mushaf_recite_bars.dart';
import 'quran_reader_prefs.dart';
import 'quran_reader_strings.dart';
import 'quran_text.dart';

final Mushaf _mushaf = buildMushaf(kQuranRows);

class QuranReaderPage extends StatefulWidget {
  const QuranReaderPage({super.key, this.initialPage});

  /// From `?page=N`. Null opens the index.
  final int? initialPage;

  @override
  State<QuranReaderPage> createState() => _QuranReaderPageState();
}

class _QuranReaderPageState extends State<QuranReaderPage> {
  /// null while the index is shown.
  int? _page;
  int? _saved;
  bool _tools = false;
  double _font = kFontDefault;
  ReaderTheme? _theme;

  /// null until read from the device, so that nothing is written over the saved ones.
  List<Bookmark>? _marks;

  /// The ayah whose options are open.
  AyahRef? _selected;

  /// null while reading.
  ReciteSession? _recite;
  PageController? _controller;
  late Future<QuranText> _text = loadQuranText();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPage;
    if (initial != null) _show(_mushaf.clampPage(initial));
    _restore();
  }

  @override
  void didUpdateWidget(QuranReaderPage old) {
    super.didUpdateWidget(old);
    final next = widget.initialPage;
    if (next != null && next != old.initialPage) _open(next);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    final prefs = await loadReaderPrefs();
    final marks = await loadMarks();
    if (!mounted) return;
    setState(() {
      _saved ??= prefs.page;
      _font = prefs.font;
      _theme ??= prefs.theme;
      _marks = marks;
    });
  }

  /// Shows a page with a fresh controller (used when the PageView is not on screen yet).
  void _show(int page) {
    _controller?.dispose();
    _controller = PageController(initialPage: page - 1);
    _page = page;
    _saved = page;
    _tools = false;
    _recite = null;
    saveReaderPage(page);
  }

  void _open(int number) {
    final page = _mushaf.clampPage(number);
    if (_page == null || _controller == null || !_controller!.hasClients) {
      setState(() => _show(page));
    } else {
      _controller!.jumpToPage(page - 1);
    }
  }

  void _onPageChanged(int index) {
    setState(() {
      _page = index + 1;
      _recite = null;
      _saved = index + 1;
    });
    saveReaderPage(index + 1);
  }

  void _setFont(double font) {
    setState(() => _font = font);
    saveReaderFont(font);
  }

  void _setTheme(ReaderTheme theme) {
    setState(() => _theme = theme);
    saveReaderTheme(theme);
  }

  void _showIndex() => setState(() {
        _page = null;
        _recite = null;
      });

  Future<void> _startRecite(int number, [AyahRef? from]) async {
    try {
      final text = await _text;
      if (!mounted || _page != number) return;
      final session = startRecite(_mushaf.page(number), text, from);
      setState(() {
        _recite = session;
        _tools = false;
      });
    } catch (_) {
      // without the text the page already says so
    }
  }

  Future<void> _ayahOptions(AyahRef ref, MushafPalette palette) async {
    final number = _page;
    if (number == null) return;
    setState(() => _selected = ref);
    final action = await showAyahSheet(
      context,
      palette: palette,
      title: QuranReaderStrings.markTitle(surahName(ref.surah), ref.ayah),
      marked: _isMarked(ref.surah, ref.ayah),
    );
    if (!mounted) return;
    setState(() => _selected = null);
    if (action == null) return;
    switch (action) {
      case AyahAction.mark:
        _toggleMark(ref.surah, ref.ayah);
      case AyahAction.recite:
        await _startRecite(number, ref);
      case AyahAction.copy:
        await _copyAyah(ref);
    }
  }

  /// The ayah exactly as in the file, then the surah name and the ayah number.
  Future<void> _copyAyah(AyahRef ref) async {
    final ayah = (await _text).ayat(ref.surah, ref.ayah, ref.ayah).single;
    final where = QuranReaderStrings.markTitle(surahName(ref.surah), ref.ayah);
    await Clipboard.setData(ClipboardData(text: '$ayah\n$where'));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(QuranReaderStrings.ayahCopied)));
  }

  bool _isMarked(int surah, int ayah) => (_marks ?? <Bookmark>[]).any((m) => m.surah == surah && m.ayah == ayah);

  void _toggleMark(int surah, int ayah) {
    final marks = _marks;
    if (marks == null) return;
    final next = toggle(marks, surah, ayah, DateTime.now().toUtc().toIso8601String());
    setState(() => _marks = next);
    saveMarks(next);
  }

  /// Leaves the mushaf: back to the screen it was opened from, or to the Quran tab.
  void _leave() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      GoRouter.maybeOf(context)?.go('/quran');
    }
  }

  void _openAbout() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (c) => _AboutPage(text: _text)));
  }

  @override
  Widget build(BuildContext context) {
    final appDark = Theme.of(context).brightness == Brightness.dark;
    final theme = _theme ?? (appDark ? ReaderTheme.night : ReaderTheme.paper);
    final page = _page;
    return Theme(
      data: buildTheme(theme == ReaderTheme.night ? Brightness.dark : Brightness.light),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: page == null ? _buildIndex(theme) : _buildReader(page, theme),
      ),
    );
  }

  // ---------------------------------------------------------------- index

  Widget _buildIndex(ReaderTheme theme) {
    return MushafIndex(
      mushaf: _mushaf,
      theme: theme,
      saved: _saved,
      marks: _marks ?? const <Bookmark>[],
      onOpen: _open,
      onDelete: (mark) => _toggleMark(mark.surah, mark.ayah),
      onAbout: _openAbout,
      onBack: _leave,
    );
  }

  // ---------------------------------------------------------------- one page

  Widget _buildReader(int number, ReaderTheme theme) {
    final palette = MushafPalette.of(theme);
    final reciting = _recite != null;
    // the system back button ends the recitation first
    return PopScope(
      canPop: !reciting,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) setState(() => _recite = null);
      },
      child: Scaffold(
        backgroundColor: palette.paper,
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (_recite == null) setState(() => _tools = !_tools);
                  },
                  child: FutureBuilder<QuranText>(
                    future: _text,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) return _view(number, palette, placeholder: _unavailable());
                      final text = snapshot.data;
                      if (text == null) return _view(number, palette, placeholder: const CircularProgressIndicator());
                      // Under RTL the next page is on the left: swiping to the right turns to it, like a printed mushaf.
                      return PageView.builder(
                        controller: _controller,
                        // the page does not turn under a recitation
                        physics: reciting ? const NeverScrollableScrollPhysics() : null,
                        itemCount: _mushaf.pages.length,
                        onPageChanged: _onPageChanged,
                        itemBuilder: (c, i) => _view(i + 1, palette, text: text, key: ValueKey(i)),
                      );
                    },
                  ),
                ),
              ),
              // above the page: a touch on the bars does not reach it
              if (_tools)
                Positioned.fill(
                  child: MushafTools(
                    page: _mushaf.page(number),
                    pageCount: _mushaf.pages.length,
                    pageAt: _mushaf.page,
                    theme: theme,
                    font: _font,
                    onBack: _showIndex,
                    onIndex: _showIndex,
                    onPage: _open,
                    onFont: _setFont,
                    onTheme: _setTheme,
                    onRecite: _startRecite,
                    onBookmark: _marks == null ? null : _toggleMark,
                    bookmarked:
                        _isMarked(_mushaf.page(number).groups.first.surah, _mushaf.page(number).groups.first.ayahFrom),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _view(int number, MushafPalette palette, {QuranText? text, Widget? placeholder, Key? key}) {
    final session = _recite?.page == number ? _recite : null;
    return MushafPageView(
      key: key,
      page: _mushaf.page(number),
      palette: palette,
      font: _font,
      pageCount: _mushaf.pages.length,
      text: text,
      placeholder: placeholder,
      selected: _selected,
      onAyahLongPress: _recite == null ? (ref) => _ayahOptions(ref, palette) : null,
      recite: session,
      onReveal: (ref, unit) => setState(() => _recite?.reveal(ref, unit)),
      banner: session == null ? null : ReciteBanner(session: session, palette: palette),
      bottom: session == null
          ? null
          : ReciteButtons(
              palette: palette,
              onShowAyah: session.current == null ? null : () => setState(() => _recite?.revealCurrent()),
              onDone: () => setState(() => _recite = null),
            ),
    );
  }

  Widget _unavailable() {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text(QuranReaderStrings.textUnavailable),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => setState(() {
            _text = loadQuranText();
          }),
          child: const Text(QuranReaderStrings.retry),
        ),
      ]),
    );
  }
}

class _AboutPage extends StatelessWidget {
  const _AboutPage({required this.text});
  final Future<QuranText> text;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(QuranReaderStrings.about)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          const Text(QuranReaderStrings.sourceName),
          const SizedBox(height: 8),
          const SelectableText(QuranReaderStrings.sourceLink, textDirection: TextDirection.ltr),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text(QuranReaderStrings.copyLink),
              onPressed: () async {
                await Clipboard.setData(const ClipboardData(text: QuranReaderStrings.sourceLink));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(QuranReaderStrings.copied)));
              },
            ),
          ),
          const SizedBox(height: 12),
          const Text(QuranReaderStrings.noticeTitle),
          const SizedBox(height: 8),
          FutureBuilder<QuranText>(
            future: text,
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text(QuranReaderStrings.textUnavailable);
              final data = snapshot.data;
              if (data == null) return const Center(child: CircularProgressIndicator());
              return SelectableText(data.noticeLines.join('\n'), textDirection: TextDirection.ltr);
            },
          ),
        ],
      ),
    );
  }
}
