// OWNER: Member 4. Pure conversion and validation behind the "الصلاة" settings section (contract §8.2).
// No Flutter imports.
import 'dart:convert';

import '../../shared/models/models.dart';
import '../../shared/phase4.dart';
import 'settings_logic.dart' show normalizeDigits;

/// The four editable times of a venue (and of Jumuah), as JSON keys.
const List<String> kPrayerTimeFields = ['prep_min', 'walk_min', 'prayer_min', 'return_min'];

class PrayerBounds {
  const PrayerBounds(this.min, this.max);
  final int min;
  final int max;
}

/// Field keys: `venues.<venue>.<time>`, `iqama.<prayer>`, `jumuah.<time>`, `jumuah.iqama_offset_min`.
PrayerBounds prayerBoundsOf(String key) {
  if (key.startsWith('iqama.') || key.endsWith('iqama_offset_min')) return const PrayerBounds(0, 90);
  if (key.endsWith('prayer_min')) return key.startsWith('jumuah.') ? const PrayerBounds(1, 120) : const PrayerBounds(1, 90);
  return const PrayerBounds(0, 60); // prep, walk, return
}

/// A whole number inside [bounds] (Arabic-Indic digits accepted), or null.
int? parsePrayerNumber(String text, PrayerBounds bounds) {
  final t = normalizeDigits(text);
  if (!RegExp(r'^[0-9]{1,4}$').hasMatch(t)) return null;
  final v = int.parse(t);
  return v < bounds.min || v > bounds.max ? null : v;
}

/// One row of `venue_overrides` while it is edited.
class OverrideDraft {
  OverrideDraft({required this.days, required this.prayers, required this.venue});
  final Set<int> days;
  final Set<String> prayers;
  String venue;
  bool get complete => days.isNotEmpty && prayers.isNotEmpty;
}

/// The editable copy of a `prayer_settings` object. It always holds valid (or previously stored) values.
class PrayerForm {
  PrayerForm._(this.values, this.enabled, this.overrides);

  /// Field key -> minutes.
  final Map<String, int> values;
  final Map<String, bool> enabled;
  final List<OverrideDraft> overrides;

  /// Missing sections and keys show the defaults (same merge as the engine).
  factory PrayerForm.fromStored(Map<String, dynamic>? stored) {
    final ps = mergedPrayerSettings(stored);
    final values = <String, int>{};
    for (final venue in kPrayerVenues) {
      final json = ps.venues[venue]!.toJson();
      for (final f in kPrayerTimeFields) {
        values['venues.$venue.$f'] = json[f] as int;
      }
    }
    final jumuah = ps.jumuah.times.toJson();
    for (final f in kPrayerTimeFields) {
      values['jumuah.$f'] = jumuah[f] as int;
    }
    values['jumuah.iqama_offset_min'] = ps.jumuah.iqamaOffsetMin;
    for (final p in kPrayerKeys) {
      values['iqama.$p'] = ps.iqamaOffsetMin[p]!;
    }
    return PrayerForm._(
      values,
      {for (final p in kPrayerKeys) p: ps.enabled[p] != false},
      [for (final o in ps.venueOverrides) OverrideDraft(days: o.days.toSet(), prayers: o.prayers.toSet(), venue: o.venue)],
    );
  }

  /// Takes an entry of field [key]. False = not accepted, the previous value stays.
  bool commit(String key, String text) {
    final previous = values[key];
    if (previous == null) return false;
    if (normalizeDigits(text) == '$previous') return true; // untouched (even if it was stored outside the bounds)
    final v = parsePrayerNumber(text, prayerBoundsOf(key));
    if (v == null) return false;
    values[key] = v;
    return true;
  }

  bool get overridesComplete => overrides.every((o) => o.complete);

  VenueTimes _times(String prefix) => VenueTimes(
        prepMin: values['$prefix.prep_min']!,
        walkMin: values['$prefix.walk_min']!,
        prayerMin: values['$prefix.prayer_min']!,
        returnMin: values['$prefix.return_min']!,
      );

  /// The whole `prayer_settings` object.
  Map<String, dynamic> toStored() => PrayerSettings(
        venues: {for (final v in kPrayerVenues) v: _times('venues.$v')},
        iqamaOffsetMin: {for (final p in kPrayerKeys) p: values['iqama.$p']!},
        jumuah: JumuahTimes(times: _times('jumuah'), iqamaOffsetMin: values['jumuah.iqama_offset_min']!),
        enabled: {for (final p in kPrayerKeys) p: enabled[p] ?? true},
        venueOverrides: [
          for (final o in overrides)
            PrayerOverride(days: o.days.toList()..sort(), prayers: [for (final p in kPrayerKeys) if (o.prayers.contains(p)) p], venue: o.venue)
        ],
      ).toJson();
}

/// The object written when the switch is turned on: every default, in full.
Map<String, dynamic> defaultPrayerObject() => mergedPrayerSettings(null).toJson();

/// Same text for two stored objects with the same meaning (key order does not matter); null = off.
String? prayerSignature(Map<String, dynamic>? stored) => stored == null ? null : jsonEncode(PrayerForm.fromStored(stored).toStored());

/// Decides when the field editor must be rebuilt from the stored values. Only a CHANGE of the stored row rebuilds it:
/// while a save is on its way the row still holds the old values and the editor must keep the new ones.
class PrayerEditorSync {
  String? _seen; // signature of the stored row last observed
  String? _own; // signature written by this screen and not yet observed

  /// A new number means: build a new editor.
  int generation = 0;

  /// Unsaved edits: a change coming from sync does not replace them.
  bool dirty = false;

  void observe(String? signature) {
    if (signature == _seen) return;
    _seen = signature;
    final own = signature == _own;
    _own = null;
    if (signature == null || (!own && !dirty)) {
      generation++;
      dirty = false;
    }
  }

  void saving(String? signature) {
    _own = signature;
    dirty = false;
  }

  void saveNotDone() {
    _own = null;
    dirty = true;
  }
}

/// The newest live settings row, or null.
UserSettings? newestSettings(Iterable<UserSettings> rows) {
  UserSettings? best;
  for (final r in rows) {
    if (r.deletedAt != null) continue;
    if (best == null || r.updatedAt.isAfter(best.updatedAt)) best = r;
  }
  return best;
}

/// The row to write: the newest one with `prayer_settings` replaced (null = off).
UserSettings withPrayerSettings(Iterable<UserSettings> rows, Map<String, dynamic>? value) =>
    (newestSettings(rows) ?? UserSettings.create()).copyWithJson({'prayer_settings': value});
