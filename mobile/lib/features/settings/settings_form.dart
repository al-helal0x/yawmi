// OWNER: Member 4. Shared form for /onboarding (first run) and /settings (same fields as the web version).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/ui/picker_field.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../prayer/prayer_providers.dart';
import '../schedule/schedule_reminders.dart';
import 'settings_logic.dart';
import 'settings_providers.dart';
import 'settings_strings.dart';

class SettingsForm extends ConsumerStatefulWidget {
  const SettingsForm({super.key, required this.initial, required this.onboarding, required this.onSaved});
  final UserSettings initial;
  final bool onboarding;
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
  late final TextEditingController _bedtime;
  late final TextEditingController _margin;
  late int _method;
  late String _timezone;
  late int _weekStart;
  late ThemePref _theme;
  bool _locating = false;
  bool _saving = false;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    _name = TextEditingController(text: s.displayName ?? '');
    _city = TextEditingController(text: s.city ?? '');
    _lat = TextEditingController(text: s.latitude?.toString() ?? '');
    _lng = TextEditingController(text: s.longitude?.toString() ?? '');
    _bedtime = TextEditingController(text: '${s.bedtimeAfterIshaMin}');
    _margin = TextEditingController(text: '${s.safetyMarginPct}');
    _method = SettingsStrings.prayerMethods.containsKey(s.prayerMethod) ? s.prayerMethod : 3;
    _timezone = s.timezone == 'UTC' && widget.onboarding ? guessTimezone() : s.timezone;
    if (!SettingsStrings.timezones.contains(_timezone)) _timezone = 'UTC';
    _weekStart = s.weekStartDay;
    _theme = s.theme;
  }

  @override
  void dispose() {
    for (final c in [_name, _city, _lat, _lng, _bedtime, _margin]) {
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
    try {
      await saveSettings({
        'display_name': _name.text.trim().isEmpty ? null : _name.text.trim(),
        'city': _city.text.trim().isEmpty ? null : _city.text.trim(),
        'latitude': parseBounded(_lat.text, min: -90, max: 90),
        'longitude': parseBounded(_lng.text, min: -180, max: 180),
        'prayer_method': _method,
        'timezone': _timezone,
        'week_start_day': _weekStart,
        'bedtime_after_isha_min': parseIntBounded(_bedtime.text, min: 0, max: 600) ?? 90,
        'safety_margin_pct': parseIntBounded(_margin.text, min: 0, max: 90) ?? 10,
        'theme': _theme.wire,
      });
      ref.invalidate(reminderSyncProvider);
      ref.invalidate(prayerDayProvider);
      if (!mounted) return;
      if (!widget.onboarding) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(SettingsStrings.saved)));
      }
      widget.onSaved();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _coord(String? v, double min, double max) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return widget.onboarding ? SettingsStrings.locationRequired : null;
    return parseBounded(t, min: min, max: max) == null ? SettingsStrings.invalidNumber : null;
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(SettingsStrings.profile),
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: SettingsStrings.displayName, border: OutlineInputBorder())),
          _section(SettingsStrings.location),
          TextFormField(controller: _city, decoration: const InputDecoration(labelText: SettingsStrings.city, border: OutlineInputBorder())),
          gap,
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _lat,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: SettingsStrings.latitude, border: OutlineInputBorder()),
                validator: (v) => _coord(v, -90, 90),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _lng,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: SettingsStrings.longitude, border: OutlineInputBorder()),
                validator: (v) => _coord(v, -180, 180),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: _locating ? null : _useMyLocation,
              icon: _locating ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.my_location),
              label: const Text(SettingsStrings.useMyLocation),
            ),
          ),
          if (_locationError != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(_locationError!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          _section(SettingsStrings.prayer),
          PickerField<int>(
            label: SettingsStrings.prayerMethod,
            value: _method,
            options: SettingsStrings.prayerMethods.keys.toList(),
            labelOf: (m) => SettingsStrings.prayerMethods[m] ?? '$m',
            onChanged: (v) => setState(() => _method = v),
            icon: Icons.calculate_outlined,
          ),
          gap,
          PickerField<String>(
            label: SettingsStrings.timezone,
            value: _timezone,
            options: SettingsStrings.timezones,
            onChanged: (v) => setState(() => _timezone = v),
            icon: Icons.public,
          ),
          if (!widget.onboarding) ...[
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
                  controller: _bedtime,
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
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(widget.onboarding ? SettingsStrings.start : SettingsStrings.save),
          ),
        ],
      ),
    );
  }
}
