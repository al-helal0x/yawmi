// OWNER: Member 5. Route /quran ("محفوظي"): today's ward, the juz map, surahs by need, then add and settings
// (contracts/quran_reader.md section 3, quran_ui.md sections 2 and 3). No Quran text here. Works offline.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/models/models.dart';
import '../../../shared/quran_data.dart';
import '../../../shared/repo.dart';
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
    return Scaffold(
      appBar: AppBar(
        title: const Text(QuranLibraryStrings.title),
        actions: [
          // Reading does not depend on the memorization switch.
          IconButton(
            tooltip: QuranReaderStrings.title,
            icon: const Icon(Icons.auto_stories_outlined),
            onPressed: () => context.push('/quran/read'),
          ),
        ],
      ),
      body: ListView(
        // room for the shell's floating button
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: quran == null ? const [_OffCard()] : _enabled(quran),
      ),
    );
  }

  /// Order (contract): today's ward, the thirty juz, the surahs, then add and settings.
  List<Widget> _enabled(Map<String, dynamic> quran) {
    final segments = ref.watch(quranSegmentsProvider);
    final tests = ref.watch(quranLibraryTestsProvider);
    final buttons = Wrap(spacing: 8, runSpacing: 8, children: [
      FilledButton.icon(
        icon: const Icon(Icons.add),
        label: const Text(QuranLibraryStrings.addTitle),
        onPressed: () => _open(const _AddPage()),
      ),
      OutlinedButton.icon(
        icon: const Icon(Icons.settings_outlined),
        label: const Text(QuranLibraryStrings.settingsTitle),
        onPressed: () => _open(const _SettingsPage()),
      ),
    ]);
    final rows = segments.valueOrNull;
    final history = tests.valueOrNull;
    if (rows == null || history == null) {
      return [
        if (segments.hasError || tests.hasError)
          const Text(QuranLibraryStrings.unreadable)
        else
          const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 12),
        buttons,
      ];
    }
    final strengths = segmentStrengths(rows, history, today, quran);
    return [
      _WardSummary(
        day: buildWardDay(rows, history, quran, today),
        onAdd: () => _open(const _AddPage()),
      ),
      const SizedBox(height: 8),
      _JuzMap(juzStrengths(strengths)),
      const SizedBox(height: 8),
      _SurahList(surahStrengths(strengths)),
      const SizedBox(height: 12),
      buttons,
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
    final Widget detail;
    if (!day.hasSegments) {
      detail = const Text(QuranLibraryStrings.wardNoSegments);
    } else if (day.isListEmpty) {
      detail = const Text(QuranLibraryStrings.wardNothing);
    } else {
      detail = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final s in sections)
          if (s.$2.isNotEmpty) Text(QuranLibraryStrings.wardCount(s.$1, doneCount(s.$2), s.$2.length)),
      ]);
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.today_outlined),
        title: const Text(QuranLibraryStrings.todayLink),
        subtitle: detail,
        trailing: const Icon(Icons.chevron_left),
        onTap: day.hasSegments ? () => context.push('/quran/today') : onAdd,
      ),
    );
  }
}

// ------------------------------------------------------------------ the thirty juz and the surahs

class _JuzMap extends StatelessWidget {
  const _JuzMap(this.strengths);
  final Map<int, QuranStrength> strengths;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(QuranLibraryStrings.juzMapTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisExtent: 60,
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
            ),
            itemCount: 30,
            itemBuilder: (context, i) {
              final strength = strengths[i + 1];
              final color = strengthColor(strength);
              return Container(
                key: ValueKey('juz-${i + 1}'),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: color.withAlpha(48),
                  border: Border.all(color: color),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(QuranReaderStrings.juz(i + 1)),
                    Text(strengthName(strength), style: Theme.of(context).textTheme.bodySmall),
                  ]),
                ),
              );
            },
          ),
        ]),
      ),
    );
  }
}

class _SurahList extends StatelessWidget {
  const _SurahList(this.surahs);
  final List<SurahStrength> surahs;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(QuranLibraryStrings.surahsTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          if (surahs.isEmpty) const Text(QuranLibraryStrings.empty),
          for (final s in surahs)
            ListTile(
              key: ValueKey('surah-${s.surah}'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(Icons.circle, size: 14, color: strengthColor(s.strength)),
              title: Text(surahName(s.surah)),
              subtitle: Text('${strengthName(s.strength)} · ${QuranLibraryStrings.segmentsOfSurah(s.count)}'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => context.push('/quran/surah/${s.surah}'),
            ),
        ]),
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
