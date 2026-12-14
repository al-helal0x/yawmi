// OWNER: Member 4. Conversion, bounds and on / off of the prayer settings section (contract §8.2).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/settings/prayer_settings_logic.dart';
import 'package:yawmi/features/settings/settings_logic.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/phase4.dart';

UserSettings _row(String id, String updated, [Map<String, dynamic> extra = const {}]) =>
    UserSettings.fromJson({'id': id, 'created_at': '2026-12-01T00:00:00Z', 'updated_at': updated, ...extra});

void main() {
  test('turning on writes every default in full', () {
    final on = defaultPrayerObject();
    expect(on.keys.toList(), ['venues', 'iqama_offset_min', 'jumuah', 'enabled', 'venue_overrides']);
    expect((on['venues'] as Map).keys.toList(), ['mosque_home', 'mosque_campus', 'mosque_travel', 'home']);
    expect((on['venues'] as Map)['mosque_home'], {'prep_min': 5, 'walk_min': 8, 'prayer_min': 12, 'return_min': 8});
    expect(on['jumuah'], {'prep_min': 10, 'walk_min': 8, 'prayer_min': 30, 'return_min': 8, 'iqama_offset_min': 15});
    expect(PrayerForm.fromStored(null).toStored(), on);
    expect(PrayerForm.fromStored(<String, dynamic>{}).toStored(), on);
  });

  test('turning off writes null and keeps the other settings', () {
    final row = _row('a', '2026-12-02T00:00:00Z', {'city': 'x', 'prayer_settings': defaultPrayerObject()});
    final off = withPrayerSettings([row], null);
    expect(off.prayerSettings, isNull);
    expect(off.city, 'x');
    expect(off.id, 'a');
  });

  test('the newest live row is the one written', () {
    final old = _row('old', '2026-12-01T00:00:00Z');
    final newer = _row('new', '2026-12-05T00:00:00Z', {'city': 'y'});
    final deleted = _row('del', '2026-12-09T00:00:00Z', {'deleted_at': '2026-12-09T00:00:00Z'});
    expect(newestSettings([newer, old, deleted])!.id, 'new');
    expect(withPrayerSettings([old, newer], defaultPrayerObject()).city, 'y');
    expect(newestSettings(const []), isNull);
  });

  test('bounds of every field', () {
    String b(String key) => '${prayerBoundsOf(key).min}-${prayerBoundsOf(key).max}';
    expect(b('venues.home.prep_min'), '0-60');
    expect(b('venues.home.walk_min'), '0-60');
    expect(b('venues.home.prayer_min'), '1-90');
    expect(b('venues.home.return_min'), '0-60');
    expect(b('iqama.fajr'), '0-90');
    expect(b('jumuah.prep_min'), '0-60');
    expect(b('jumuah.prayer_min'), '1-120');
    expect(b('jumuah.iqama_offset_min'), '0-90');
  });

  test('an accepted entry changes the value (Arabic digits too)', () {
    final f = PrayerForm.fromStored(null);
    expect(f.commit('venues.mosque_home.walk_min', ' 60 '), true);
    expect(f.commit('jumuah.prayer_min', '١٢٠'), true);
    expect(f.values['venues.mosque_home.walk_min'], 60);
    expect(f.values['jumuah.prayer_min'], 120);
  });

  test('out of range or not a whole number keeps the previous value', () {
    final f = PrayerForm.fromStored(null);
    for (final bad in ['', 'abc', '61', '-1', '1.5', '0x1A', '5,5']) {
      expect(f.commit('venues.mosque_home.walk_min', bad), false, reason: bad);
      expect(f.values['venues.mosque_home.walk_min'], 8);
    }
    expect(f.commit('venues.mosque_home.prayer_min', '0'), false);
    expect(f.commit('iqama.isha', '91'), false);
  });

  test('a stored value outside the bounds is not an entry: it stays', () {
    final f = PrayerForm.fromStored({
      'venues': {
        'home': {'prayer_min': 200}
      }
    });
    expect(f.commit('venues.home.prayer_min', '200'), true);
    expect(f.values['venues.home.prayer_min'], 200);
  });

  test('enable switches and overrides survive the conversion, in order', () {
    final f = PrayerForm.fromStored({
      'enabled': {'asr': false},
      'venue_overrides': [
        {
          'days': [3, 1],
          'prayers': ['asr', 'dhuhr'],
          'venue': 'mosque_campus'
        }
      ]
    });
    expect(f.enabled['asr'], false);
    f.overrides.add(OverrideDraft(days: {5}, prayers: {'maghrib'}, venue: 'home'));
    final out = mergedPrayerSettings(f.toStored());
    expect(out.enabled['asr'], false);
    expect(out.venueOverrides.map((o) => o.venue).toList(), ['mosque_campus', 'home']);
    expect(out.venueOverrides.first.days, [1, 3]);
    expect(out.venueOverrides.first.prayers, ['dhuhr', 'asr']);
    expect(venueFor(5, 'maghrib', out), 'home');
  });

  test('an override without days or prayers is incomplete', () {
    final f = PrayerForm.fromStored(null);
    expect(f.overridesComplete, true);
    f.overrides.add(OverrideDraft(days: <int>{}, prayers: {'asr'}, venue: 'home'));
    expect(f.overridesComplete, false);
  });

  test('the signature ignores key order and tells off from on', () {
    expect(prayerSignature(null), isNull);
    expect(prayerSignature(<String, dynamic>{}), prayerSignature(defaultPrayerObject()));
    final reversed = Map<String, dynamic>.fromEntries(defaultPrayerObject().entries.toList().reversed);
    expect(prayerSignature(reversed), prayerSignature(defaultPrayerObject()));
  });

  group('when the editor is rebuilt', () {
    test('a stored value that arrives or changes builds a new editor, the same one does not', () {
      final s = PrayerEditorSync()..observe('a');
      final g = s.generation;
      s.observe('a');
      expect(s.generation, g);
      s.observe('b');
      expect(s.generation, g + 1);
    });

    test('while saving, the old row does not bring the old values back; our own write keeps the editor', () {
      final s = PrayerEditorSync()..observe('old');
      final g = s.generation;
      s.dirty = true;
      s.saving('new');
      s.observe('old'); // rebuild of the screen before the stream emits
      s.observe('new');
      expect(s.generation, g);
    });

    test('unsaved edits survive a sync; turning off always resets', () {
      final s = PrayerEditorSync()..observe('a');
      final g = s.generation;
      s.dirty = true;
      s.observe('b');
      expect(s.generation, g);
      s.observe(null);
      expect(s.dirty, false);
      s.observe('c');
      expect(s.generation, g + 2);
    });

    test('a save that did not complete keeps the draft', () {
      final s = PrayerEditorSync()..observe('a');
      final g = s.generation;
      s.saving('b');
      s.saveNotDone();
      s.observe('c');
      expect(s.generation, g);
    });
  });

  test('saving the prayer section does not rebuild the main settings form', () {
    final a = _row('a', '2026-12-01T00:00:00Z', {'city': 'x'});
    final b = _row('a', '2026-12-02T00:00:00Z', {'city': 'x', 'prayer_settings': defaultPrayerObject()});
    final c = _row('a', '2026-12-02T00:00:00Z', {'city': 'z'});
    expect(settingsFormKey(a), settingsFormKey(b));
    expect(settingsFormKey(a) == settingsFormKey(c), false);
  });
}
