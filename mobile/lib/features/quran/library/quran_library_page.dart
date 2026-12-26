// OWNER: Member 5. Route /quran ("محفوظي"): today's ward, the juz map, surahs by need, then add and settings
// (contracts/quran_reader.md section 3, quran_ui.md sections 2 and 3). No Quran text here. Works offline.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/models/models.dart';
import '../../../shared/quran_data.dart';
import '../../../shared/repo.dart';
import '../../../shared/theme.dart';
import '../../../shared/time_utils.dart';
import '../../settings/settings_providers.dart';
import '../engine/quran_engine.dart' show QuranSettings;
import 'quran_library_logic.dart';
import 'quran_library_providers.dart';
import 'quran_library_strings.dart';
import 'quran_strength.dart';
import 'quran_strength_ui.dart';
import '../ward/quran_ward_logic.dart' show WardDay, WardItem, buildWardDay, doneCount;
import '../ward/quran_ward_providers.dart' show QuranTodayState;
import '../reader/quran_reader_strings.dart';

void _snack(BuildContext context, String m) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));
}

class QuranLibraryPage extends ConsumerStatefulWidget {
  const QuranLibraryPage({super.key});

  @override
  ConsumerState<QuranLibraryPage> createState() => _QuranLibraryPageState();
}

class _QuranLibraryPageState extends ConsumerState<QuranLibraryPage> with QuranTodayState {
  @override
  Widget build(BuildContext context) {
    final quran = ref.watch(userSettingsProvider).valueOrNull?.quran;
    // the title of design 08 is part of the page; the buttons stay at the bottom
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              children: [
                Row(children: [
                  const Expanded(child: Text(QuranLibraryStrings.title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
                  // Reading does not depend on the memorization switch.
                  IconButton(
                    tooltip: QuranReaderStrings.title,
                    icon: const Icon(Icons.auto_stories_outlined),
                    onPressed: () => context.push('/quran/read'),
                  ),
                ]),
                const SizedBox(height: 12),
                if (quran == null) const _OffCard() else ..._enabled(quran),
              ],
            ),
          ),
          if (quran != null) _buttons(context),
        ]),
      ),
    );
  }

  Widget _buttons(BuildContext context) {
    final theme = Theme.of(context);
    final style = OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      backgroundColor: theme.brightness == Brightness.light ? Colors.white : null,
      foregroundColor: theme.colorScheme.onSurface,
      side: BorderSide(color: theme.colorScheme.outlineVariant),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Row(children: [
        Expanded(
          flex: 2,
          child: OutlinedButton.icon(
            style: style,
            icon: const Icon(Icons.add),
            label: const Text(QuranLibraryStrings.addTitle),
            onPressed: () => _open(const _AddPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            style: style,
            onPressed: () => _open(const _SettingsPage()),
            child: const Text(QuranLibraryStrings.settingsTitle),
          ),
        ),
      ]),
    );
  }

  /// Order (contract): today's ward, the thirty juz, then the surahs.
  List<Widget> _enabled(Map<String, dynamic> quran) {
    final segments = ref.watch(quranSegmentsProvider);
    final tests = ref.watch(quranLibraryTestsProvider);
    final rows = segments.valueOrNull;
    final history = tests.valueOrNull;
    if (rows == null || history == null) {
      return [
        if (segments.hasError || tests.hasError)
          const Text(QuranLibraryStrings.unreadable)
        else
          const Center(child: CircularProgressIndicator()),
      ];
    }
    final strengths = segmentStrengths(rows, history, today, quran);
    return [
      _WardSummary(
        day: buildWardDay(rows, history, quran, today),
        onAdd: () => _open(const _AddPage()),
      ),
      const SizedBox(height: 12),
      _JuzMap(juzStrengths(strengths)),
      const SizedBox(height: 12),
      _SurahList(surahStrengths(strengths), strengths),
    ];
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (c) => Directionality(textDirection: TextDirection.rtl, child: page),
    ));
  }
}

// ------------------------------------------------------------------ today's ward

class _WardSummary extends StatelessWidget {
  const _WardSummary({required this.day, required this.onAdd});
  final WardDay day;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final sections = <(String, List<WardItem>)>[
      (QuranLibraryStrings.wardNear, day.near),
      (QuranLibraryStrings.wardBlock, day.block),
      (QuranLibraryStrings.wardPrompts, day.prompts),
    ];
    final all = [...day.near, ...day.block, ...day.prompts];
    final done = doneCount(all);
    final open = all.where((i) => !i.done);
    final next = open.isEmpty ? null : open.first.segment;

    final String caption;
    final String headline;
    final String action;
    if (!day.hasSegments) {
      caption = QuranLibraryStrings.todayLink;
      headline = QuranLibraryStrings.wardNoSegments;
      action = QuranLibraryStrings.wardAddFirst;
    } else if (day.isListEmpty) {
      caption = QuranLibraryStrings.todayLink;
      headline = QuranLibraryStrings.wardNothing;
      action = QuranLibraryStrings.wardOpen;
    } else {
      caption = QuranLibraryStrings.wardProgress(done, all.length);
      headline = next == null ? QuranLibraryStrings.wardAllDone : QuranLibraryStrings.wardNext(surahName(next.surah), next.ayahFrom, next.ayahTo);
      action = next == null
          ? QuranLibraryStrings.wardOpen
          : (done == 0 ? QuranLibraryStrings.wardStart : QuranLibraryStrings.wardContinue);
    }
    final counts = [
      for (final s in sections)
        if (s.$2.isNotEmpty) QuranLibraryStrings.wardCount(s.$1, doneCount(s.$2), s.$2.length),
    ];

    return Card(
      margin: EdgeInsets.zero,
      color: kBrand,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(caption, style: const TextStyle(fontSize: 13, color: Colors.white)),
          const SizedBox(height: 6),
          Text(headline, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white)),
          if (counts.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(counts.join(' · '), style: const TextStyle(fontSize: 12, color: Colors.white)),
          ],
          const SizedBox(height: 10),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: kBrand,
              minimumSize: const Size.fromHeight(48),
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
            onPressed: day.hasSegments ? () => context.push('/quran/today') : onAdd,
            child: Text(action),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ the thirty juz and the surahs

class _JuzMap extends StatelessWidget {
  const _JuzMap(this.strengths);
  final Map<int, QuranStrength> strengths;

  Widget _legend(QuranStrength s) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: strengthColor(s), borderRadius: BorderRadius.circular(4))),
        const SizedBox(width: 6),
        Text(strengthName(s), style: const TextStyle(fontSize: 12)),
      ]);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(QuranLibraryStrings.juzMapTitle, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 10,
              crossAxisSpacing: 5,
              mainAxisSpacing: 5,
            ),
            itemCount: 30,
            itemBuilder: (context, i) {
              final strength = strengths[i + 1];
              // the colour is not the only sign: a long press (and a screen reader) gives the name
              return Tooltip(
                message: '${QuranReaderStrings.juz(i + 1)}: ${strengthName(strength)}',
                child: Container(
                  key: ValueKey('juz-${i + 1}'),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: strengthColor(strength), borderRadius: BorderRadius.circular(8)),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(fontSize: 12, color: strength == QuranStrength.solid ? Colors.white : kInk),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 12, runSpacing: 4, children: [
            _legend(QuranStrength.solid),
            _legend(QuranStrength.soon),
            _legend(QuranStrength.weak),
          ]),
        ]),
      ),
    );
  }
}

class _SurahList extends StatelessWidget {
  const _SurahList(this.surahs, this.segments);
  final List<SurahStrength> surahs;
  final List<SegmentStrength> segments;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(QuranLibraryStrings.surahsTitle, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted)),
      const SizedBox(height: 10),
      if (surahs.isEmpty) const Text(QuranLibraryStrings.empty),
      for (final s in surahs) _card(context, s, muted),
    ]);
  }

  Widget _card(BuildContext context, SurahStrength s, Color muted) {
    final own = [for (final x in segments) if (x.segment.surah == s.surah) x];
    final juz = juzStrengths(own).keys.toList()..sort();
    return Card(
      key: ValueKey('surah-${s.surah}'),
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/quran/surah/${s.surah}'),
        child: Semantics(
          label: '${strengthName(s.strength)} · ${QuranLibraryStrings.segmentsOfSurah(s.count)}',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(surahName(s.surah), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                if (juz.isNotEmpty)
                  Text(
                    juz.length == 1 ? QuranReaderStrings.juz(juz.first) : '${QuranReaderStrings.juz(juz.first)} – ${juz.last}',
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
              ]),
              const SizedBox(height: 8),
              StrengthBar(own),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ add and settings screens

/// Adding only: the segments are listed (and deleted) on the screen of their surah.
class _AddPage extends StatelessWidget {
  const _AddPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(QuranLibraryStrings.addTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: const [_AddCard()],
      ),
    );
  }
}

class _SettingsPage extends ConsumerWidget {
  const _SettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quran = ref.watch(userSettingsProvider).valueOrNull?.quran;
    return Scaffold(
      appBar: AppBar(title: const Text(QuranLibraryStrings.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [if (quran != null) _SettingsCard(quran: quran)],
      ),
    );
  }
}

// ------------------------------------------------------------------ off state

class _OffCard extends StatelessWidget {
  const _OffCard();

  Future<void> _enable(BuildContext context) async {
    await saveSettings({'quran': quranEnableSettings()});
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(QuranLibraryStrings.offTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          const Text(QuranLibraryStrings.offBody),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => _enable(context), child: const Text(QuranLibraryStrings.enable)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ settings

class _SettingsCard extends StatefulWidget {
  const _SettingsCard({required this.quran});
  final Map<String, dynamic> quran;
  @override
  State<_SettingsCard> createState() => _SettingsCardState();
}

class _SettingsCardState extends State<_SettingsCard> {
  late final QuranSettings _cfg = QuranSettings.fromJson(widget.quran);
  late final TextEditingController _near = TextEditingController(text: '${_cfg.nearMin}');
  late final TextEditingController _far = TextEditingController(text: '${_cfg.farMin}');
  late final TextEditingController _sec = TextEditingController(text: '${_cfg.secPerPage}');
  late List<int> _rest = [..._cfg.restDow];
  String? _error;

  @override
  void dispose() {
    _near.dispose();
    _far.dispose();
    _sec.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = parseWholeNumber(_near.text);
    final f = parseWholeNumber(_far.text);
    final s = parseWholeNumber(_sec.text);
    final bad = n == null || n < 0 || n > kNearMinMax || f == null || f < 0 || f > kFarMinMax || s == null || s < kSecPerPageMin || s > kSecPerPageMax;
    if (bad) {
      setState(() => _error = QuranLibraryStrings.numberInvalid);
      return;
    }
    setState(() => _error = null);
    final current = (await repoOf<UserSettings>().list()).where((x) => x.deletedAt == null).toList();
    final stored = current.isEmpty ? widget.quran : current.first.quran;
    await saveSettings({'quran': mergeQuranSettings(stored, nearMin: n, farMin: f, secPerPage: s, restDow: _rest)});
    if (mounted) _snack(context, QuranLibraryStrings.settingsSaved);
  }

  Future<void> _disable() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(QuranLibraryStrings.disableTitle),
        content: const Text(QuranLibraryStrings.disableBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(QuranLibraryStrings.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(QuranLibraryStrings.confirm)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    // taken before saving: this card leaves the tree as soon as the feature is off
    final navigator = Navigator.of(context);
    await saveSettings({'quran': null});
    navigator.pop();
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
      );

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: _near, keyboardType: TextInputType.number, decoration: _dec(QuranLibraryStrings.nearMin)),
          const SizedBox(height: 8),
          TextField(controller: _far, keyboardType: TextInputType.number, decoration: _dec(QuranLibraryStrings.farMin)),
          const SizedBox(height: 8),
          TextField(controller: _sec, keyboardType: TextInputType.number, decoration: _dec(QuranLibraryStrings.secPerPage)),
          const SizedBox(height: 12),
          const Text(QuranLibraryStrings.restDays),
          Wrap(spacing: 6, children: [
            for (var d = 1; d <= 7; d++)
              FilterChip(
                label: Text(QuranLibraryStrings.weekdays[d - 1]),
                selected: _rest.contains(d),
                onSelected: (on) => setState(() => _rest = on ? ([..._rest, d]..sort()) : [for (final x in _rest) if (x != d) x]),
              ),
          ]),
          if (_error != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: _save, child: const Text(QuranLibraryStrings.saveSettings)),
            TextButton(onPressed: _disable, child: const Text(QuranLibraryStrings.disable)),
          ]),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ add

class _AddCard extends ConsumerStatefulWidget {
  const _AddCard();
  @override
  ConsumerState<_AddCard> createState() => _AddCardState();
}

class _AddCardState extends ConsumerState<_AddCard> {
  int _surahFrom = 1;
  int _surahTo = 1;
  final _ayahFrom = TextEditingController();
  final _ayahTo = TextEditingController();
  double _rating = 7;
  bool _isNew = false;

  @override
  void dispose() {
    _ayahFrom.dispose();
    _ayahTo.dispose();
    super.dispose();
  }

  AddPlan? _plan(List<QuranSegmentRow> existing) {
    final af = parseWholeNumber(_ayahFrom.text);
    final at = parseWholeNumber(_ayahTo.text);
    if (af == null || at == null) return null;
    return prepareAdd(
      rows: kQuranRows,
      existing: existing,
      surahFrom: _surahFrom,
      ayahFrom: af,
      surahTo: _surahTo,
      ayahTo: at,
      rating: _rating.round(),
      isNew: _isNew,
      today: toIsoDate(DateTime.now()),
    );
  }

  Future<void> _add(List<QuranSegmentRow> existing) async {
    final plan = _plan(existing);
    if (plan == null || plan.status != AddStatus.ok || plan.toAdd.isEmpty) return;
    for (final s in plan.toAdd) {
      await repoOf<QuranSegmentRow>().upsert(s);
    }
    if (!mounted) return;
    _snack(context, QuranLibraryStrings.added(plan.toAdd.length));
  }

  Future<void> _pickSurah(int current, ValueChanged<int> onChanged) async {
    final v = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (c) => ListView.builder(
        itemCount: 114,
        itemBuilder: (c, i) {
          final surah = i + 1;
          return ListTile(
            dense: true,
            selected: surah == current,
            title: Text('$surah. ${surahName(surah)}'),
            onTap: () => Navigator.pop(c, surah),
          );
        },
      ),
    );
    if (v != null) onChanged(v);
  }

  Widget _surahPicker(int value, ValueChanged<int> onChanged) {
    return OutlinedButton.icon(
      onPressed: () => _pickSurah(value, onChanged),
      icon: const Icon(Icons.menu_book_outlined),
      label: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text('${QuranLibraryStrings.surahLabel}: $value. ${surahName(value)}', overflow: TextOverflow.ellipsis),
      ),
    );
  }

  Widget _ayahField(TextEditingController c) {
    return TextField(
      controller: c,
      keyboardType: TextInputType.number,
      onChanged: (_) => setState(() {}),
      decoration: const InputDecoration(
        labelText: QuranLibraryStrings.ayahLabel,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = ref.watch(quranSegmentsProvider).valueOrNull ?? const <QuranSegmentRow>[];
    final plan = _plan(existing);
    String preview;
    if (plan == null) {
      preview = QuranLibraryStrings.previewEmpty;
    } else if (plan.status != AddStatus.ok) {
      preview = QuranLibraryStrings.rangeInvalid;
    } else if (plan.toAdd.isEmpty) {
      preview = QuranLibraryStrings.allExist;
    } else {
      preview = QuranLibraryStrings.preview(plan.toAdd.length, plan.skipped);
    }
    final canAdd = plan != null && plan.status == AddStatus.ok && plan.toAdd.isNotEmpty;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(QuranLibraryStrings.addTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          const Text(QuranLibraryStrings.fromLabel),
          const SizedBox(height: 4),
          _surahPicker(_surahFrom, (v) => setState(() {
                _surahFrom = v;
                if (_surahTo < v) _surahTo = v;
              })),
          const SizedBox(height: 8),
          _ayahField(_ayahFrom),
          const SizedBox(height: 12),
          const Text(QuranLibraryStrings.toLabel),
          const SizedBox(height: 4),
          _surahPicker(_surahTo, (v) => setState(() => _surahTo = v)),
          const SizedBox(height: 8),
          _ayahField(_ayahTo),
          const SizedBox(height: 12),
          Text('${QuranLibraryStrings.ratingLabel}: ${QuranLibraryStrings.ratingValue(_rating.round())}'),
          Slider(value: _rating, min: 0, max: 10, divisions: 10, label: '${_rating.round()}', onChanged: (v) => setState(() => _rating = v)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(QuranLibraryStrings.isNew),
            subtitle: const Text(QuranLibraryStrings.isNewHint),
            value: _isNew,
            onChanged: (v) => setState(() => _isNew = v),
          ),
          const SizedBox(height: 4),
          Text(preview, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          FilledButton(onPressed: canAdd ? () => _add(existing) : null, child: const Text(QuranLibraryStrings.add)),
        ]),
      ),
    );
  }
}
