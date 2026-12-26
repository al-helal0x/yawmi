// OWNER: Member 4. Shared form for /onboarding (first run) and the field pages of /settings/* (same fields as web).
// On a settings page it shows, validates and writes the fields of its group only.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/ui/leave_guard.dart';
import '../../core/ui/picker_field.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/theme.dart';
import '../prayer/prayer_providers.dart';
import '../schedule/schedule_reminders.dart';
import 'settings_groups.dart';
import 'settings_logic.dart';
import 'settings_providers.dart';
import 'settings_strings.dart';

class SettingsForm extends ConsumerStatefulWidget {
  const SettingsForm({super.key, required this.initial, this.onboarding = false, this.group, required this.onSaved, this.header, this.beforeSave})
      : assert(onboarding || group != null);
  final UserSettings initial;
  final bool onboarding;

  /// The settings page this form is on; null on onboarding.
  final SettingsGroup? group;

  /// Shown above the fields (the location notice).
  final Widget? header;

  /// Pages whose «حفظ» stays at the bottom of the screen (screen 07). The account page has its sign-out below.
  static bool pinsSave(SettingsGroup group) => group != SettingsGroup.account && kGroupKeys.containsKey(group);

  /// Shown between the fields and the save button (the prayer timing section on /settings/location).
  final Widget? beforeSave;
  final VoidCallback onSaved;

  @override
  ConsumerState<SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<SettingsForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _city;
  late final TextEditingController _lat;
  late final TextEditingController _lng;
  late final TextEditingController _afterIsha;
  late final TextEditingController _margin;
  late final TextEditingController _bedTol;
  late final TextEditingController _wakeTol;
  late final TextEditingController _bedOffset;
  late final TextEditingController _wakeOffset;
  late final TextEditingController _tripMargin;
  PrayerName? _bedPrayer; // phase 3: anchored sleep targets (null = the fixed time)
  PrayerName? _wakePrayer;
  String? _bedtime; // 'HH:MM' or null
  String? _wake;
  late int _method;
  late String _timezone;
  late int _weekStart;
  late ThemePref _theme;
  bool _locating = false;
  bool _saving = false;
  String? _locationError;

  /// The draft as last loaded or saved.
  late String _clean;

  String _draft() => [
        for (final c in [_name, _city, _lat, _lng, _afterIsha, _margin, _bedTol, _wakeTol, _bedOffset, _wakeOffset, _tripMargin]) c.text,
        _method, _timezone, _weekStart, _theme, _bedtime, _wake, _bedPrayer, _wakePrayer,
      ].join('\u0001');

  bool _isDirty() => _draft() != _clean;

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    _name = TextEditingController(text: s.displayName ?? '');
    _city = TextEditingController(text: s.city ?? '');
    _lat = TextEditingController(text: s.latitude?.toString() ?? '');
    _lng = TextEditingController(text: s.longitude?.toString() ?? '');
    _afterIsha = TextEditingController(text: '${s.bedtimeAfterIshaMin}');
    _margin = TextEditingController(text: '${s.safetyMarginPct}');
    _bedTol = TextEditingController(text: '${s.bedtimeToleranceMin}');
    _wakeTol = TextEditingController(text: '${s.wakeToleranceMin}');
    _bedOffset = TextEditingController(text: '${s.bedtimeOffsetMin}');
    _wakeOffset = TextEditingController(text: '${s.wakeOffsetMin}');
    _tripMargin = TextEditingController(text: '${s.tripMarginMin}');
    _bedPrayer = s.bedtimePrayer;
    _wakePrayer = s.wakePrayer;
    _bedtime = s.targetBedtime;
    _wake = s.targetWakeTime;
    _method = SettingsStrings.prayerMethods.containsKey(s.prayerMethod) ? s.prayerMethod : 3;
    _timezone = s.timezone == 'UTC' && widget.onboarding ? guessTimezone() : s.timezone;
    if (!SettingsStrings.timezones.contains(_timezone)) _timezone = 'UTC';
    _weekStart = s.weekStartDay;
    _theme = s.theme;
    _clean = _draft();
    if (!widget.onboarding) unsavedChecks.add(_isDirty);
  }

  @override
  void dispose() {
    unsavedChecks.remove(_isDirty);
    for (final c in [_name, _city, _lat, _lng, _afterIsha, _margin, _bedTol, _wakeTol, _bedOffset, _wakeOffset, _tripMargin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _useMyLocation() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (mounted) setState(() => _locationError = SettingsStrings.locationDenied);
        return;
      }
      final pos = await Geolocator.getCurrentPosition().timeout(const Duration(seconds: 20));
      if (!mounted) return;
      setState(() {
        _lat.text = pos.latitude.toStringAsFixed(4);
        _lng.text = pos.longitude.toStringAsFixed(4);
      });
    } catch (_) {
      if (mounted) setState(() => _locationError = SettingsStrings.locationFailed);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    // the page may be rebuilt as soon as the row changes: take what is needed from the context now
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final draft = _draft();
    try {
      final all = <String, dynamic>{
        'display_name': _name.text.trim().isEmpty ? null : _name.text.trim(),
        'city': _city.text.trim().isEmpty ? null : _city.text.trim(),
        'latitude': parseBounded(_lat.text, min: -90, max: 90),
        'longitude': parseBounded(_lng.text, min: -180, max: 180),
        'prayer_method': _method,
        'timezone': _timezone,
        'week_start_day': _weekStart,
        'bedtime_after_isha_min': parseIntBounded(_afterIsha.text, min: 0, max: 600) ?? 90,
        'safety_margin_pct': parseIntBounded(_margin.text, min: 0, max: 90) ?? 10,
        'theme': _theme.wire,
        'target_bedtime': _bedtime,
        'bedtime_tolerance_min': parseIntBounded(_bedTol.text, min: 5, max: 180) ?? 30,
        'target_wake_time': _wake,
        'wake_tolerance_min': parseIntBounded(_wakeTol.text, min: 5, max: 180) ?? 30,
        'bedtime_prayer': _bedPrayer?.wire,
        'bedtime_offset_min': parseIntBounded(_bedOffset.text, min: -600, max: 600) ?? 0,
        'wake_prayer': _wakePrayer?.wire,
        'wake_offset_min': parseIntBounded(_wakeOffset.text, min: -600, max: 600) ?? 0,
        'trip_margin_min': parseIntBounded(_tripMargin.text, min: 0, max: 120) ?? 15,
      };
      final group = widget.group;
      await saveSettings(group == null ? all : patchForGroup(all, group));
      _clean = draft;
      container.invalidate(reminderSyncProvider);
      container.invalidate(prayerDayProvider);
      if (!widget.onboarding) messenger.showSnackBar(const SnackBar(content: Text(SettingsStrings.saved)));
      if (!mounted) return;
      widget.onSaved();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickTime(bool bed) async {
    final cur = (bed ? _bedtime : _wake) ?? (bed ? '23:00' : '05:30');
    final p = cur.split(':');
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.tryParse(p[0]) ?? 23, minute: int.tryParse(p.length > 1 ? p[1] : '0') ?? 0));
    if (t == null) return;
    final v = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() => bed ? _bedtime = v : _wake = v);
  }

  Widget _timeRow(String label, String? value, bool bed) => InputDecorator(
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        child: Row(children: [
          Expanded(child: Text(value ?? SettingsStrings.notSet, textDirection: TextDirection.ltr, textAlign: TextAlign.start)),
          TextButton(onPressed: () => _pickTime(bed), child: const Text(SettingsStrings.setTime)),
          if (value != null) IconButton(tooltip: SettingsStrings.clearTime, icon: const Icon(Icons.clear), onPressed: () => setState(() => bed ? _bedtime = null : _wake = null)),
        ]),
      );

  Widget _anchorRow(String label, PrayerName? value, TextEditingController offset, void Function(PrayerName?) onChanged) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PickerField<PrayerName?>(
            label: label,
            value: value,
            options: [null, ...PrayerName.values],
            labelOf: (p) => p == null ? SettingsStrings.fixedTimeOption : p.labelAr,
            onChanged: (p) => setState(() => onChanged(p)),
            icon: Icons.mosque_outlined,
          ),
          if (value != null) ...[
            const SizedBox(height: 10),
            TextFormField(
              controller: offset,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: const InputDecoration(labelText: SettingsStrings.anchorOffset, border: OutlineInputBorder()),
              validator: (v) => parseIntBounded(v, min: -600, max: 600) == null ? SettingsStrings.invalidNumber : null,
            ),
          ],
        ],
      );

  String? _tolerance(String? v) => parseIntBounded(v, min: 5, max: 180) == null ? SettingsStrings.toleranceRange : null;

  String? _coord(String? v, double min, double max) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return widget.onboarding ? SettingsStrings.locationRequired : null;
    return parseBounded(t, min: min, max: max) == null ? SettingsStrings.invalidNumber : null;
  }

  /// Screen 07: the label above a white box.
  Widget _labelled(String label, Widget field) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        field,
      ]);

  InputDecoration _box() {
    final theme = Theme.of(context);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(kButtonRadius), borderSide: BorderSide(color: color, width: width));
    return InputDecoration(
      filled: true,
      fillColor: theme.brightness == Brightness.light ? Colors.white : theme.colorScheme.surfaceContainer,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      border: border(theme.colorScheme.outlineVariant),
      enabledBorder: border(theme.colorScheme.outlineVariant),
      focusedBorder: border(theme.colorScheme.primary, 2),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    final account = widget.onboarding || widget.group == SettingsGroup.account;
    final location = widget.onboarding || widget.group == SettingsGroup.location;
    final day = widget.group == SettingsGroup.day;
    final appearance = widget.group == SettingsGroup.appearance;
    final fields = <Widget>[
          if (widget.header != null) widget.header!,
          if (account) ...[
            _section(SettingsStrings.profile),
            TextFormField(controller: _name, decoration: const InputDecoration(labelText: SettingsStrings.displayName, border: OutlineInputBorder())),
          ],
          if (location) ...[
            // a settings page has one title (in the bar); onboarding keeps its headings
            if (widget.onboarding) _section(SettingsStrings.location),
            _labelled(SettingsStrings.city, TextFormField(controller: _city, style: const TextStyle(fontSize: 15), decoration: _box())),
            gap,
            PickerField<String>(
              label: SettingsStrings.timezone,
              value: _timezone,
              options: SettingsStrings.timezones,
              onChanged: (v) => setState(() => _timezone = v),
              labelAbove: true,
            ),
            gap,
            PickerField<int>(
              label: SettingsStrings.prayerMethod,
              value: _method,
              options: SettingsStrings.prayerMethods.keys.toList(),
              labelOf: (m) => SettingsStrings.prayerMethods[m] ?? '$m',
              onChanged: (v) => setState(() => _method = v),
              labelAbove: true,
            ),
            gap,
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: Theme.of(context).colorScheme.primary,
                side: BorderSide(color: Theme.of(context).colorScheme.primary),
              ),
              onPressed: _locating ? null : _useMyLocation,
              child: _locating
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text(SettingsStrings.useMyLocation),
            ),
            if (_locationError != null)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(_locationError!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            gap,
            // filled by the button above, or typed by hand
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: _labelled(
                  SettingsStrings.latitude,
                  TextFormField(
                    controller: _lat,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 15),
                    decoration: _box(),
                    validator: (v) => _coord(v, -90, 90),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _labelled(
                  SettingsStrings.longitude,
                  TextFormField(
                    controller: _lng,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 15),
                    decoration: _box(),
                    validator: (v) => _coord(v, -180, 180),
                  ),
                ),
              ),
            ]),
          ],
          if (day) ...[
            _section(SettingsStrings.schedule),
            PickerField<int>(
              label: SettingsStrings.weekStartDay,
              value: _weekStart,
              options: const [1, 2, 3, 4, 5, 6, 7],
              labelOf: (d) => SettingsStrings.weekDays[d - 1],
              onChanged: (v) => setState(() => _weekStart = v),
              icon: Icons.calendar_view_week,
            ),
            gap,
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _afterIsha,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: SettingsStrings.bedtimeAfterIsha, border: OutlineInputBorder()),
                  validator: (v) => parseIntBounded(v, min: 0, max: 600) == null ? SettingsStrings.invalidNumber : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _margin,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: SettingsStrings.safetyMargin, border: OutlineInputBorder()),
                  validator: (v) => parseIntBounded(v, min: 0, max: 90) == null ? SettingsStrings.invalidNumber : null,
                ),
              ),
            ]),
            gap,
            TextFormField(
              controller: _tripMargin,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: SettingsStrings.tripMargin, helperText: SettingsStrings.tripMarginHint, border: OutlineInputBorder()),
              validator: (v) => parseIntBounded(v, min: 0, max: 120) == null ? SettingsStrings.invalidNumber : null,
            ),
            _section(SettingsStrings.sleep),
            Text(SettingsStrings.sleepHint, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 10),
            _timeRow(SettingsStrings.targetBedtime, _bedtime, true),
            const SizedBox(height: 10),
            _anchorRow(SettingsStrings.bedtimeAnchor, _bedPrayer, _bedOffset, (p) => _bedPrayer = p),
            gap,
            TextFormField(
              controller: _bedTol,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: SettingsStrings.bedtimeTolerance, border: OutlineInputBorder()),
              validator: _tolerance,
            ),
            gap,
            _timeRow(SettingsStrings.targetWake, _wake, false),
            const SizedBox(height: 10),
            _anchorRow(SettingsStrings.wakeAnchor, _wakePrayer, _wakeOffset, (p) => _wakePrayer = p),
            gap,
            TextFormField(
              controller: _wakeTol,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: SettingsStrings.wakeTolerance, border: OutlineInputBorder()),
              validator: _tolerance,
            ),
          ],
          if (appearance) ...[
            SegmentedButton<ThemePref>(
              segments: const [
                ButtonSegment(value: ThemePref.light, label: Text(SettingsStrings.themeLight), icon: Icon(Icons.light_mode_outlined)),
                ButtonSegment(value: ThemePref.system, label: Text(SettingsStrings.themeSystem), icon: Icon(Icons.brightness_auto_outlined)),
                ButtonSegment(value: ThemePref.dark, label: Text(SettingsStrings.themeDark), icon: Icon(Icons.dark_mode_outlined)),
              ],
              selected: {_theme},
              onSelectionChanged: (s) => setState(() => _theme = s.first),
            ),
          ],
          if (widget.beforeSave != null) widget.beforeSave!,
    ];

    final button = FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      onPressed: _saving ? null : _save,
      child: _saving
          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(widget.onboarding ? SettingsStrings.start : SettingsStrings.save),
    );

    final group = widget.group;
    return Form(
      key: _form,
      child: group != null && SettingsForm.pinsSave(group)
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                // not a lazy list: a field scrolled out of view must keep what was typed in it
                child: SingleChildScrollView(
                  key: PageStorageKey('settings-form-${group.slug}'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: fields),
                ),
              ),
              SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), child: button)),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...fields, const SizedBox(height: 24), button]),
    );
  }
}
