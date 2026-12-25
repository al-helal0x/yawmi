// OWNER: Member 4. /quran/today — today's ward and the recording of recitations (contracts/quran_ui.md §4).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/models/models.dart';
import '../../../shared/repo.dart';
import '../../../shared/theme.dart';
import 'quran_ward_logic.dart';
import 'quran_ward_providers.dart';
import 'quran_ward_strings.dart';

class QuranWardPage extends ConsumerStatefulWidget {
  const QuranWardPage({super.key});

  @override
  ConsumerState<QuranWardPage> createState() => _QuranWardPageState();
}

class _QuranWardPageState extends ConsumerState<QuranWardPage> with QuranTodayState {
  @override
  Widget build(BuildContext context) {
    final day = ref.watch(quranWardProvider(today));
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(QuranWardStrings.title),
          actions: [TextButton(onPressed: () => context.go('/quran'), child: const Text(QuranWardStrings.library))],
        ),
        body: day.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: Text(QuranWardStrings.loadError)),
          data: _body,
        ),
      ),
    );
  }

  Widget _body(WardDay? day) {
    if (day == null) return const _Invite(text: QuranWardStrings.offText, button: QuranWardStrings.goEnable);
    if (!day.hasSegments) return const _Invite(text: QuranWardStrings.addMemorised, button: QuranWardStrings.library);

    // A Column (not a lazy list) so that an item keeps what was chosen on it while scrolling.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (day.assess)
          const Padding(padding: EdgeInsets.only(bottom: 8), child: Text(QuranWardStrings.assessNote)),
        ..._section(QuranWardStrings.near, day.near, prompt: false),
        ..._section(QuranWardStrings.block, day.block, prompt: false),
        ..._section(QuranWardStrings.prompts, day.prompts, prompt: true),
        if (day.isListEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text(QuranWardStrings.nothingToday)),
        _NewStatus(allowed: day.newAllowed, reason: day.newPausedReason),
      ]),
    );
  }

  List<Widget> _section(String title, List<WardItem> items, {required bool prompt}) {
    if (items.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Row(children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
          Text(QuranWardStrings.progress(doneCount(items), items.length), style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      for (final item in items) _ItemCard(key: ValueKey(item.segment.id), item: item, prompt: prompt),
    ];
  }
}

/// Shown while the feature is off or nothing has been added yet.
class _Invite extends StatelessWidget {
  const _Invite({required this.text, required this.button});
  final String text;
  final String button;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.auto_stories_outlined, size: 40, color: kBrand),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: () => context.go('/quran'), child: Text(button)),
          ]),
        ),
      );
}

class _NewStatus extends StatelessWidget {
  const _NewStatus({required this.allowed, required this.reason});
  final bool allowed;
  final String? reason;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 12),
        child: ListTile(
          leading: const Icon(Icons.add_circle_outline),
          title: const Text(QuranWardStrings.newTitle),
          subtitle: Text(allowed ? QuranWardStrings.newAllowed : QuranWardStrings.newPaused(reason)),
        ),
      );
}

/// One segment. [prompt] = recall of the beginning (only the surah and the first ayah are shown).
class _ItemCard extends StatefulWidget {
  const _ItemCard({super.key, required this.item, required this.prompt});
  final WardItem item;
  final bool prompt;

  @override
  State<_ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<_ItemCard> {
  final _errors = TextEditingController();
  final Set<int> _ayat = {};
  bool _other = false;
  bool _details = false;
  bool _again = false;
  bool _saving = false;
  String? _inputError;

  QuranSegmentRow get _segment => widget.item.segment;

  @override
  void dispose() {
    _errors.dispose();
    super.dispose();
  }

  Future<void> _record({int? errors, String? start}) async {
    if (_saving) return; // one tap, one row
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _inputError = null;
    });
    var ok = false;
    try {
      final row = buildTestRow(segment: _segment, now: DateTime.now(), errors: errors, start: start, other: _other, errorAyat: _ayat);
      await repoOf<QuranTestRow>().upsert(row);
      ok = true;
    } catch (_) {
      ok = false;
    }
    messenger.showSnackBar(SnackBar(content: Text(ok ? QuranWardStrings.saved : QuranWardStrings.saveError)));
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) {
        _errors.clear();
        _ayat.clear();
        _other = false;
        _details = false;
        _again = false;
      }
    });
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
    final test = widget.item.todayTest;
    final showControls = test == null || _again;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (test != null) ...const [Icon(Icons.check_circle, color: kBrand, size: 20), SizedBox(width: 6)],
            Expanded(child: Text(QuranWardStrings.surah(_segment.surah), style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 2),
          Text(
            widget.prompt
                ? QuranWardStrings.promptStart(_segment.ayahFrom)
                : QuranWardStrings.range(_segment.page, _segment.ayahFrom, _segment.ayahTo, _segment.halves),
            style: theme.textTheme.bodySmall,
          ),
          if (test != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(QuranWardStrings.result(test.errors, test.start))),
          if (test != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _again = !_again),
                child: Text(_again ? QuranWardStrings.cancel : QuranWardStrings.recordAgain),
              ),
            ),
          if (showControls) ...[
            const SizedBox(height: 8),
            if (widget.prompt) _startButtons() else _errorControls(),
            _detailsPanel(),
          ],
        ]),
      ),
    );
  }

  Widget _startButtons() {
    Widget button(String value, String label) =>
        FilledButton.tonal(onPressed: _saving ? null : () => _record(start: value), child: Text(label));
    return Wrap(spacing: 8, runSpacing: 8, children: [
      button('direct', QuranWardStrings.startDirect),
      button('cued', QuranWardStrings.startCued),
      button('none', QuranWardStrings.startNone),
    ]);
  }

  Widget _errorControls() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.tonal(onPressed: _saving ? null : () => _record(errors: 0), child: const Text(QuranWardStrings.zeroErrors)),
        OutlinedButton(onPressed: _saving ? null : () => _record(errors: kCouldNotContinue), child: const Text(QuranWardStrings.couldNotContinue)),
      ]),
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
        FilledButton.tonal(onPressed: _saving ? null : _recordTyped, child: const Text(QuranWardStrings.record)),
      ]),
    ]);
  }

  /// Chosen BEFORE tapping a result: the listener and the ayahs of the errors.
  Widget _detailsPanel() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextButton.icon(
        onPressed: () => setState(() => _details = !_details),
        icon: Icon(_details ? Icons.expand_less : Icons.expand_more),
        label: const Text(QuranWardStrings.details),
      ),
      if (_details) ...[
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text(QuranWardStrings.other),
          value: _other,
          onChanged: (v) => setState(() => _other = v ?? false),
        ),
        const Text(QuranWardStrings.errorAyat),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final a in segmentAyat(_segment))
            FilterChip(
              label: Text('$a'),
              selected: _ayat.contains(a),
              onSelected: (v) => setState(() {
                if (v) {
                  _ayat.add(a);
                } else {
                  _ayat.remove(a);
                }
              }),
            ),
        ]),
      ],
    ]);
  }
}
