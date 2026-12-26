// OWNER: Member 5. Route /quran/read (contracts/quran_reader.md section 2): surah and juz index, one mushaf page per
// view as flowing text (it does not imitate printed lines), font size, dark mode, resume. Works offline.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../shared/quran_data.dart';
import '../../../shared/theme.dart';
import '../library/quran_library_logic.dart' show parseWholeNumber, surahName;
import 'mushaf_pages.dart';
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
  double _font = kFontDefault;
  bool? _dark;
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
    if (!mounted) return;
    setState(() {
      _saved ??= prefs.page;
      _font = prefs.font;
      _dark = prefs.dark;
    });
  }

  /// Shows a page with a fresh controller (used when the PageView is not on screen yet).
  void _show(int page) {
    _controller?.dispose();
    _controller = PageController(initialPage: page - 1);
    _page = page;
    _saved = page;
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
      _saved = index + 1;
    });
    saveReaderPage(index + 1);
  }

  void _setFont(double value) {
    final font = value.clamp(kFontMin, kFontMax).toDouble();
    setState(() => _font = font);
    saveReaderFont(font);
  }

  void _setDark(bool value) {
    setState(() => _dark = value);
    saveReaderDark(value);
  }

  Future<void> _askPage() async {
    final page = await showDialog<int>(context: context, builder: (c) => const _PageDialog());
    if (page != null && mounted) _open(page);
  }

  void _openAbout() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (c) => _AboutPage(text: _text)));
  }

  @override
  Widget build(BuildContext context) {
    final dark = _dark ?? Theme.of(context).brightness == Brightness.dark;
    final page = _page;
    return Theme(
      data: buildTheme(dark ? Brightness.dark : Brightness.light),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: page == null ? _buildIndex() : _buildReader(page, dark),
      ),
    );
  }

  // ---------------------------------------------------------------- index

  Widget _buildIndex() {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(QuranReaderStrings.title),
          actions: [
            IconButton(tooltip: QuranReaderStrings.goToPage, icon: const Icon(Icons.pin_outlined), onPressed: _askPage),
            IconButton(tooltip: QuranReaderStrings.about, icon: const Icon(Icons.info_outline), onPressed: _openAbout),
          ],
          bottom: const TabBar(tabs: [Tab(text: QuranReaderStrings.surahsTab), Tab(text: QuranReaderStrings.juzTab)]),
        ),
        body: Column(children: [
          if (_saved != null)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: ListTile(
                leading: const Icon(Icons.bookmark_outline),
                title: const Text(QuranReaderStrings.resume),
                subtitle: Text(QuranReaderStrings.page(_saved!)),
                onTap: () => _open(_saved!),
              ),
            ),
          Expanded(
            child: TabBarView(children: [
              ListView.builder(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: _mushaf.surahStart.length,
                itemBuilder: (c, i) {
                  final surah = i + 1;
                  final start = _mushaf.surahStart[surah]!;
                  return ListTile(
                    title: Text('$surah. ${surahName(surah)}'),
                    trailing: Text(QuranReaderStrings.page(start)),
                    onTap: () => _open(start),
                  );
                },
              ),
              ListView.builder(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: _mushaf.juzStart.length,
                itemBuilder: (c, i) {
                  final juz = i + 1;
                  final start = _mushaf.juzStart[juz]!;
                  return ListTile(
                    title: Text(QuranReaderStrings.juz(juz)),
                    trailing: Text(QuranReaderStrings.page(start)),
                    onTap: () => _open(start),
                  );
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  // ---------------------------------------------------------------- one page

  Widget _buildReader(int number, bool dark) {
    final page = _mushaf.page(number);
    final names = page.groups.map((g) => surahName(g.surah)).join('، ');
    final info = '${QuranReaderStrings.juzRange(page.juzFrom, page.juzTo)} · ${QuranReaderStrings.page(number)}';
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(names, style: const TextStyle(fontSize: 18), overflow: TextOverflow.ellipsis),
          Text(info, style: const TextStyle(fontSize: 13)),
        ]),
        actions: [
          IconButton(tooltip: QuranReaderStrings.index, icon: const Icon(Icons.list), onPressed: () => setState(() => _page = null)),
          IconButton(tooltip: QuranReaderStrings.goToPage, icon: const Icon(Icons.pin_outlined), onPressed: _askPage),
        ],
        // The controls are at the top: the shell's floating button covers the bottom corner.
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton(
              tooltip: QuranReaderStrings.previousPage,
              icon: const Icon(Icons.arrow_back),
              onPressed: number > 1 ? () => _open(number - 1) : null,
            ),
            IconButton(
              tooltip: QuranReaderStrings.smaller,
              icon: const Icon(Icons.text_decrease),
              onPressed: _font > kFontMin ? () => _setFont(_font - kFontStep) : null,
            ),
            IconButton(
              tooltip: dark ? QuranReaderStrings.lightMode : QuranReaderStrings.darkMode,
              icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
              onPressed: () => _setDark(!dark),
            ),
            IconButton(
              tooltip: QuranReaderStrings.bigger,
              icon: const Icon(Icons.text_increase),
              onPressed: _font < kFontMax ? () => _setFont(_font + kFontStep) : null,
            ),
            IconButton(
              tooltip: QuranReaderStrings.nextPage,
              icon: const Icon(Icons.arrow_forward),
              onPressed: number < _mushaf.pages.length ? () => _open(number + 1) : null,
            ),
          ]),
        ),
      ),
      body: FutureBuilder<QuranText>(
        future: _text,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _unavailable();
          final text = snapshot.data;
          if (text == null) return const Center(child: CircularProgressIndicator());
          // Under RTL the PageView advances like a printed mushaf.
          return PageView.builder(
            controller: _controller,
            itemCount: _mushaf.pages.length,
            onPageChanged: _onPageChanged,
            itemBuilder: (c, i) => _PageBody(key: ValueKey(i), page: _mushaf.pages[i], text: text, font: _font),
          );
        },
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

class _PageBody extends StatelessWidget {
  const _PageBody({super.key, required this.page, required this.text, required this.font});
  final MushafPage page;
  final QuranText text;
  final double font;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontFamily: 'AmiriQuran', fontSize: font, height: 2.0);
    final children = <Widget>[];
    try {
      for (final g in page.groups) {
        if (g.ayahFrom == 1) {
          children.add(Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(QuranReaderStrings.surah(surahName(g.surah)), textAlign: TextAlign.center),
            ),
          ));
        }
        final ayat = text.ayat(g.surah, g.ayahFrom, g.ayahTo);
        children.add(Text.rich(
          TextSpan(children: [
            for (var i = 0; i < ayat.length; i++) ...[
              TextSpan(text: ayat[i]),
              // end-of-ayah sign with the number: a separate span, the ayah itself is untouched
              TextSpan(text: ' \u06DD${arabicDigits(g.ayahFrom + i)} '),
            ],
          ]),
          style: style,
          textAlign: TextAlign.justify,
          textDirection: TextDirection.rtl,
        ));
      }
    } on StateError {
      return const Center(child: Text(QuranReaderStrings.textUnavailable));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _PageDialog extends StatefulWidget {
  const _PageDialog();
  @override
  State<_PageDialog> createState() => _PageDialogState();
}

class _PageDialogState extends State<_PageDialog> {
  final _field = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _submit() {
    final n = parseWholeNumber(_field.text);
    if (n == null || n < 1 || n > _mushaf.pages.length) {
      setState(() => _error = QuranReaderStrings.pageInvalid);
      return;
    }
    Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(QuranReaderStrings.goToPage),
      content: TextField(
        controller: _field,
        autofocus: true,
        keyboardType: TextInputType.number,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(labelText: QuranReaderStrings.pageField, errorText: _error),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text(QuranReaderStrings.cancel)),
        FilledButton(onPressed: _submit, child: const Text(QuranReaderStrings.go)),
      ],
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
