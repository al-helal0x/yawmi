// OWNER: Member 4. One segment of the session. The text stays hidden until "اكشف للتصحيح".
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/models.dart';
import 'ayat_loader.dart';
import 'quran_ward_logic.dart';
import 'quran_ward_strings.dart';

typedef RecordResult = Future<void> Function({int? errors, String? start, required bool other, required Set<int> ayat});

class ReciteCard extends ConsumerStatefulWidget {
  const ReciteCard({super.key, required this.segment, required this.prompt, required this.onRecord});
  final QuranSegmentRow segment;
  final bool prompt;
  final RecordResult onRecord;

  @override
  ConsumerState<ReciteCard> createState() => _ReciteCardState();
}

class _ReciteCardState extends ConsumerState<ReciteCard> {
  final _errors = TextEditingController();
  final Set<int> _ayat = {};
  Future<List<String>>? _text; // null = hidden
  bool _more = false;
  bool _other = false;
  bool _saving = false;
  String? _inputError;

  @override
  void dispose() {
    _errors.dispose();
    super.dispose();
  }

  void _reveal() {
    final s = widget.segment;
    final load = ref.read(ayatLoaderProvider);
    setState(() {
      _text = Future<List<String>>.sync(() => load(s.surah, s.ayahFrom, s.ayahTo));
    });
  }

  /// A marked ayah fills the number of errors; the number stays editable.
  void _mark(int ayah) {
    setState(() {
      if (!_ayat.remove(ayah)) _ayat.add(ayah);
      _errors.text = _ayat.isEmpty ? '' : '${_ayat.length}';
      _inputError = null;
    });
  }

  Future<void> _record({int? errors, String? start}) async {
    if (_saving) return; // one tap, one row
    setState(() {
      _saving = true;
      _inputError = null;
    });
    await widget.onRecord(errors: errors, start: start, other: _other, ayat: {..._ayat});
    if (mounted) setState(() => _saving = false);
  }

  void _recordTyped() {
    final n = parseErrorCount(_errors.text);
    if (n == null) {
      setState(() => _inputError = QuranWardStrings.errorsRange);
      return;
    }
    _record(errors: n);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.segment;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(QuranWardStrings.surah(s.surah), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(widget.prompt ? QuranWardStrings.promptStart(s.ayahFrom) : QuranWardStrings.range(s.page, s.ayahFrom, s.ayahTo, s.halves)),
          const SizedBox(height: 12),
          if (widget.prompt) _startButtons() else ...[_textArea(), const SizedBox(height: 12), _errorButtons()],
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(QuranWardStrings.other),
            value: _other,
            onChanged: (v) => setState(() => _other = v ?? false),
          ),
        ]),
      ),
    );
  }

  Widget _textArea() {
    final text = _text;
    if (text == null) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: _reveal,
        icon: const Icon(Icons.visibility_outlined),
        label: const Text(QuranWardStrings.reveal),
      );
    }
    return FutureBuilder<List<String>>(
      future: text,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        final ayat = snap.data;
        // without the text the numbers still work: errors can be marked by ayah number
        if (snap.hasError || ayat == null || ayat.isEmpty) return _numbersOnly();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(QuranWardStrings.tapAyah, style: Theme.of(context).textTheme.bodySmall),
          for (var i = 0; i < ayat.length; i++) _ayahTile(widget.segment.ayahFrom + i, ayat[i]),
        ]);
      },
    );
  }

  Widget _ayahTile(int number, String text) {
    final marked = _ayat.contains(number);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: marked,
      child: InkWell(
        onTap: () => _mark(number),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          color: marked ? scheme.errorContainer : null,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$number', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(width: 8),
            // the text is shown exactly as the reader returns it
            Expanded(child: Text(text, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 24, height: 2))),
          ]),
        ),
      ),
    );
  }

  Widget _numbersOnly() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text(QuranWardStrings.textUnavailable),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final a in segmentAyat(widget.segment)) FilterChip(label: Text('$a'), selected: _ayat.contains(a), onSelected: (_) => _mark(a)),
        ]),
      ]);

  Widget _startButtons() {
    Widget button(String value, String label) => FilledButton.tonal(onPressed: _saving ? null : () => _record(start: value), child: Text(label));
    return Wrap(spacing: 8, runSpacing: 8, children: [
      button('direct', QuranWardStrings.startDirect),
      button('cued', QuranWardStrings.startCued),
      button('none', QuranWardStrings.startNone),
    ]);
  }

  Widget _errorButtons() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text(QuranWardStrings.errorsLabel),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (var n = 0; n <= 3; n++) FilledButton.tonal(onPressed: _saving ? null : () => _record(errors: n), child: Text('$n')),
        OutlinedButton(onPressed: () => setState(() => _more = true), child: const Text(QuranWardStrings.more)),
        OutlinedButton(onPressed: _saving ? null : () => _record(errors: kCouldNotContinue), child: const Text(QuranWardStrings.couldNotContinue)),
      ]),
      if (_more || _ayat.isNotEmpty) ...[
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: _errors,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _recordTyped(),
              decoration: InputDecoration(labelText: QuranWardStrings.errorsLabel, errorText: _inputError, isDense: true, border: const OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: _saving ? null : _recordTyped, child: const Text(QuranWardStrings.record)),
        ]),
      ],
    ]);
  }
}
