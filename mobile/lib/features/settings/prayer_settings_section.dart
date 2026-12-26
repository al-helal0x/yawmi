// OWNER: Member 4. The "الصلاة" section of the settings screen (contracts/phase4_prayer.md §8.2).
// Conversion and validation live in prayer_settings_logic.dart.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/leave_guard.dart';
import '../../core/ui/picker_field.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/phase4.dart';
import '../../shared/repo.dart';
import '../schedule/schedule_reminders.dart';
import '../schedule/schedule_strings.dart';
import 'prayer_settings_logic.dart';
import 'settings_prayer_strings.dart';
import 'settings_providers.dart';

class PrayerSettingsSection extends ConsumerStatefulWidget {
  const PrayerSettingsSection({super.key});

  @override
  ConsumerState<PrayerSettingsSection> createState() => _PrayerSettingsSectionState();
}

class _PrayerSettingsSectionState extends ConsumerState<PrayerSettingsSection> with AutomaticKeepAliveClientMixin {
  final PrayerEditorSync _sync = PrayerEditorSync();
  bool _confirmOff = false;
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

  bool _isDirty() => _sync.dirty;

  @override
  void initState() {
    super.initState();
    unsavedChecks.add(_isDirty);
  }

  @override
  void dispose() {
    unsavedChecks.remove(_isDirty);
    super.dispose();
  }

  /// Reads the newest row, then writes the whole `prayer_settings` object (null = off).
  Future<bool> _write(Map<String, dynamic>? value) async {
    setState(() => _busy = true);
    try {
      final repo = repoOf<UserSettings>();
      await repo.upsert(withPrayerSettings(await repo.list(), value));
      ref.invalidate(reminderSyncProvider);
      return true;
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(SettingsPrayerStrings.saveRetry)));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _turnOn() async {
    _sync.dirty = false;
    await _write(defaultPrayerObject());
  }

  Future<void> _turnOff() async {
    if (!await _write(null) || !mounted) return;
    setState(() => _confirmOff = false);
  }

  Future<void> _save(Map<String, dynamic> value) async {
    _sync.saving(prayerSignature(value));
    if (!await _write(value)) {
      _sync.saveNotDone();
      return;
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(SettingsPrayerStrings.saved)));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final row = ref.watch(userSettingsProvider).valueOrNull;
    final stored = row?.prayerSettings;
    _sync.observe(prayerSignature(stored));
    final on = stored != null;
    final theme = Theme.of(context);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 6),
        child: Text(SettingsPrayerStrings.section, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text(SettingsPrayerStrings.enable),
        subtitle: const Text(SettingsPrayerStrings.enableHint),
        value: on,
        onChanged: _busy
            ? null
            : (v) {
                if (!v) {
                  setState(() => _confirmOff = true); // the switch stays on until confirmed
                } else if (on) {
                  setState(() => _confirmOff = false);
                } else {
                  _turnOn();
                }
              },
      ),
      if (on && _confirmOff) ...[
        const Text(SettingsPrayerStrings.offNote),
        Wrap(spacing: 8, children: [
          FilledButton.tonal(onPressed: _busy ? null : _turnOff, child: const Text(SettingsPrayerStrings.offConfirm)),
          TextButton(onPressed: () => setState(() => _confirmOff = false), child: const Text(SettingsPrayerStrings.cancel)),
        ]),
      ],
      if (on) _PrayerEditor(key: ValueKey(_sync.generation), stored: stored, busy: _busy, onEdited: () => _sync.dirty = true, onSave: _save),
    ]);
  }
}

/// The fields. Built once per stored value: it owns the draft and the text controllers.
class _PrayerEditor extends StatefulWidget {
  const _PrayerEditor({super.key, required this.stored, required this.busy, required this.onEdited, required this.onSave});
  final Map<String, dynamic> stored;
  final bool busy;
  final VoidCallback onEdited;
  final Future<void> Function(Map<String, dynamic> value) onSave;

  @override
  State<_PrayerEditor> createState() => _PrayerEditorState();
}

class _PrayerEditorState extends State<_PrayerEditor> {
  late final PrayerForm _form;
  final Map<String, TextEditingController> _controllers = {};
  final Set<String> _hints = {}; // fields whose last entry was not accepted
  bool _showIncomplete = false;

  @override
  void initState() {
    super.initState();
    _form = PrayerForm.fromStored(widget.stored);
    for (final e in _form.values.entries) {
      _controllers[e.key] = TextEditingController(text: '${e.value}');
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _edit(VoidCallback change) {
    widget.onEdited();
    setState(change);
  }

  /// Takes the text of a field into the draft, or puts the previous value back and shows the hint.
  void _commit(String key) {
    final controller = _controllers[key]!;
    final accepted = _form.commit(key, controller.text);
    final text = '${_form.values[key]}';
    if (controller.text != text) controller.text = text;
    setState(() {
      if (accepted) {
        _hints.remove(key);
      } else {
        _hints.add(key);
      }
    });
  }

  Future<void> _save() async {
    for (final key in _controllers.keys) {
      // a field that was already put back keeps its hint until it is edited again
      if (_controllers[key]!.text != '${_form.values[key]}') _commit(key);
    }
    if (!_form.overridesComplete) {
      setState(() => _showIncomplete = true);
      return;
    }
    setState(() => _showIncomplete = false);
    await widget.onSave(_form.toStored());
  }

  Widget _number(String key, String label) {
    final bounds = prayerBoundsOf(key);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (!focused && mounted && _controllers[key]!.text != '${_form.values[key]}') _commit(key);
      },
      child: TextField(
        controller: _controllers[key],
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.next,
        onChanged: (_) => _edit(() => _hints.remove(key)),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          helperText: _hints.contains(key) ? SettingsPrayerStrings.range(bounds.min, bounds.max) : null,
          helperMaxLines: 2,
        ),
      ),
    );
  }

  Widget _pair(Widget a, Widget b) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]),
      );

  List<Widget> _times(String prefix) => [
        _pair(_number('$prefix.prep_min', SettingsPrayerStrings.prep), _number('$prefix.walk_min', SettingsPrayerStrings.walk)),
        _pair(_number('$prefix.prayer_min', SettingsPrayerStrings.prayerLength), _number('$prefix.return_min', SettingsPrayerStrings.back)),
      ];

  Widget _group(String title, List<Widget> children) => ExpansionTile(
        title: Text(title),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        maintainState: true,
        shape: const Border(),
        collapsedShape: const Border(),
        children: children,
      );

  String _prayerName(String key) => PrayerName.fromWire(key).labelAr;

  Widget _override(OverrideDraft o) => Card(
        key: ObjectKey(o),
        margin: const EdgeInsets.only(top: 10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text(SettingsPrayerStrings.overrideDays),
            Wrap(spacing: 6, children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  label: Text(ScheduleStrings.weekDays[d - 1]),
                  selected: o.days.contains(d),
                  onSelected: (v) => _edit(() => v ? o.days.add(d) : o.days.remove(d)),
                ),
            ]),
            const SizedBox(height: 8),
            const Text(SettingsPrayerStrings.overridePrayers),
            Wrap(spacing: 6, children: [
              for (final p in kPrayerKeys)
                FilterChip(
                  label: Text(_prayerName(p)),
                  selected: o.prayers.contains(p),
                  onSelected: (v) => _edit(() => v ? o.prayers.add(p) : o.prayers.remove(p)),
                ),
            ]),
            const SizedBox(height: 12),
            PickerField<String>(
              label: SettingsPrayerStrings.overrideVenue,
              value: o.venue,
              options: kPrayerVenues,
              labelOf: (v) => SettingsPrayerStrings.venueNames[v] ?? v,
              onChanged: (v) => _edit(() => o.venue = v),
              icon: Icons.mosque_outlined,
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => _edit(() => _form.overrides.remove(o)),
                icon: const Icon(Icons.close),
                label: const Text(SettingsPrayerStrings.overrideRemove),
              ),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _group(SettingsPrayerStrings.venuesTitle, [
        for (final venue in kPrayerVenues) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(SettingsPrayerStrings.venueNames[venue]!, style: theme.textTheme.titleSmall),
          ),
          ..._times('venues.$venue'),
        ],
      ]),
      _group(SettingsPrayerStrings.iqamaTitle, [
        for (final p in kPrayerKeys) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(SettingsPrayerStrings.enablePrayer(_prayerName(p))),
            value: _form.enabled[p] ?? true,
            onChanged: (v) => _edit(() => _form.enabled[p] = v),
          ),
          Padding(padding: const EdgeInsets.only(top: 6), child: _number('iqama.$p', SettingsPrayerStrings.iqamaOf(_prayerName(p)))),
        ],
      ]),
      _group(SettingsPrayerStrings.jumuahTitle, [
        ..._times('jumuah'),
        Padding(padding: const EdgeInsets.only(top: 10), child: _number('jumuah.iqama_offset_min', SettingsPrayerStrings.iqama)),
      ]),
      _group(SettingsPrayerStrings.overridesTitle, [
        Text(SettingsPrayerStrings.overridesHint, style: theme.textTheme.bodySmall),
        for (final o in _form.overrides) _override(o),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => _edit(() => _form.overrides.add(OverrideDraft(days: <int>{}, prayers: <String>{}, venue: 'mosque_home'))),
            icon: const Icon(Icons.add),
            label: const Text(SettingsPrayerStrings.overrideAdd),
          ),
        ),
      ]),
      if (_showIncomplete && !_form.overridesComplete) const Padding(padding: EdgeInsets.only(top: 8), child: Text(SettingsPrayerStrings.overrideIncomplete)),
      const SizedBox(height: 12),
      FilledButton(onPressed: widget.busy ? null : _save, child: const Text(SettingsPrayerStrings.save)),
    ]);
  }
}
