// OWNER: Member 4. The glue of field mode (contract §3): items from the real day engine, the events, the sleep logs and the settings.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/compute_gaps.dart';
import 'package:yawmi/features/schedule/engine/prayer_blocks.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/features/schedule/field/field_items.dart';
import 'package:yawmi/features/schedule/field/field_logic.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-11-01T00:00:00Z';
const _times = {'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20'};

Map<String, dynamic> _row(Map<String, dynamic> j) => {'created_at': _stamp, 'updated_at': _stamp, ...j};

PrayerDay _prayer(String date) => PrayerDay.fromJson(_row({'id': 'p-$date', 'date': date, 'latitude': 0, 'longitude': 0, 'method': 3, ..._times}));

UserSettings _settings({Object? prayerSettings, String? wake = '06:30', bool fieldMode = true, Map<String, dynamic> fieldState = const {}}) =>
    UserSettings.fromJson(_row({
      'id': 's',
      'trip_margin_min': 15,
      'safety_margin_pct': 10,
      'target_bedtime': '22:30',
      'target_wake_time': wake,
      'prayer_settings': prayerSettings,
      'field_mode': fieldMode,
      'field_state': fieldState,
    }));

Routine _routine(String id, String kind, String start, String end, {int mask = 3}) => Routine.fromJson(_row({
      'id': id,
      'title': 'روتين $id',
      'kind': kind,
      'sort_order': 1,
      'day_of_week': 1,
      'days_mask': mask,
      'day_overrides': <String, dynamic>{},
      'start_mode': 'fixed',
      'start_time': start,
      'end_mode': 'fixed',
      'end_time': end,
      'duration_min': null,
      'active': true,
      'learn': false,
    }));

CalEvent _event(Map<String, dynamic> j) => CalEvent.fromJson(_row({'title': 'حدث', 'kind': 'other', ...j}));

final DateTime _today = DateTime(2026, 11, 17); // a Tuesday
final DateTime _yesterday = DateTime(2026, 11, 16);

FieldSnapshot _snapshot({
  List<Routine> routines = const [],
  List<CalEvent> events = const [],
  List<SleepLog> sleep = const [],
  UserSettings? settings,
}) {
  final s = settings ?? _settings();
  final prayerToday = _prayer('2026-11-17');
  final prayerYesterday = _prayer('2026-11-16');
  final todayBlocks = resolveDay(_today, routines, events, prayerToday, s);
  final yesterdayBlocks = resolveDay(_yesterday, routines, events, prayerYesterday, s);
  final w = dayBounds(_today, prayerToday, s);
  final explicit = [for (final b in todayBlocks) if (b is! GeneratedPrayerBlock) b];
  final generated = s.prayerSettings == null
      ? null
      : computePrayerBlocks(date: _today, prayer: prayerToday, explicit: explicit, windowStart: w.start, windowEnd: w.end, prayerSettings: s.prayerSettings);
  return buildFieldSnapshot(
    today: _today,
    todayBlocks: todayBlocks,
    yesterdayBlocks: yesterdayBlocks,
    routines: routines,
    events: events,
    generated: generated,
    prayerToday: prayerToday,
    prayerYesterday: prayerYesterday,
    settings: s,
    sleepLogs: sleep,
    windowEnd: w.end,
  );
}

FieldItem _item(FieldSnapshot s, String ref) => s.items.firstWhere((i) => i.ref == ref);

void main() {
  group('blocks', () {
    test('an occurrence of a routine of an asked kind, today and yesterday; the ref and the end minute', () {
      final s = _snapshot(routines: [_routine('r1', 'university', '09:00', '10:30')]);
      final today = _item(s, 'r1:2026-11-17');
      expect([today.kind, today.blockKind, today.endMin, today.state], ['block', 'university', 630, 'open']);
      final y = _item(s, 'r1:2026-11-16');
      expect(y.endMin, 630 - 1440); // yesterday is negative
      expect(s.contexts['r1:2026-11-17']!.routine!.id, 'r1');
    });

    test('commute, prayer and sleep routines are never items; every asked kind is', () {
      final s = _snapshot(routines: [
        _routine('c', 'commute', '07:00', '07:30'),
        _routine('p', 'prayer', '13:30', '13:45'),
        _routine('s', 'sleep', '23:00', '23:50'),
        _routine('a', 'university', '08:00', '09:00'),
        _routine('b', 'course', '09:00', '10:00'),
        _routine('c2', 'work', '10:00', '11:00'),
        _routine('d', 'other', '11:00', '11:30'),
      ]);
      final refs = [for (final i in s.items) if (i.kind == 'block' && i.ref.endsWith('11-17')) i.ref.split(':').first]..sort();
      expect(refs, ['a', 'b', 'c2', 'd']);
    });

    test('answered when an occurrence event of that routine and date is done or skipped; planned stays open', () {
      final r = [_routine('r1', 'university', '09:00', '10:30')];
      FieldSnapshot withStatus(String st) => _snapshot(routines: r, events: [
            _event({'id': 'e1', 'routine_id': 'r1', 'is_exception': true, 'status': st, 'starts_at': '2026-11-17T09:00:00', 'ends_at': '2026-11-17T10:30:00'})
          ]);
      // a skipped occurrence hides the block, a done one shows it: both are answered, a planned one is not
      expect(_item(withStatus('done'), 'r1:2026-11-17').state, 'answered');
      expect(withStatus('skipped').items.any((i) => i.ref == 'r1:2026-11-17'), false);
      expect(_item(withStatus('planned'), 'r1:2026-11-17').state, 'open');
    });

    test('the end is the end the plan shows (an actual end wins)', () {
      final s = _snapshot(routines: [_routine('r1', 'university', '09:00', '10:30')], events: [
        _event({
          'id': 'e1',
          'routine_id': 'r1',
          'is_exception': true,
          'status': 'done',
          'starts_at': '2026-11-17T09:00:00',
          'ends_at': '2026-11-17T10:30:00',
          'actual_start_at': '2026-11-17T09:00:00',
          'actual_end_at': '2026-11-17T10:10:00',
        })
      ]);
      expect(_item(s, 'r1:2026-11-17').endMin, 610);
    });
  });

  group('prayers', () {
    test('generated blocks give one item each, with the planned minutes of the block', () {
      final s = _snapshot(settings: _settings(prayerSettings: <String, dynamic>{}));
      final p = [for (final i in s.items) if (i.kind == 'prayer') i];
      // fajr (05:17) is before the day's window (wake 06:30): its block is not shown, so it is not asked either
      expect([for (final i in p) i.ref], ['2026-11-17:dhuhr', '2026-11-17:asr', '2026-11-17:maghrib', '2026-11-17:isha']);
      final maghrib = _item(s, '2026-11-17:maghrib');
      expect([maghrib.startMin, maghrib.endMin, maghrib.state], [1015, 1045, 'none']); // 16:55 - 17:25
      expect(s.prayerEndMin['maghrib'], 1045);
      expect(s.contexts['2026-11-17:maghrib']!.adhan, DateTime(2026, 11, 17, 16, 55));
    });

    test('prayer settings off: no generated item', () {
      expect(_snapshot().items.where((i) => i.kind == 'prayer'), isEmpty);
    });

    CalEvent prayerEvent(Map<String, dynamic> extra) => _event({
          'id': 'pe',
          'kind': 'prayer',
          'title': 'صلاة الظهر',
          'starts_at': '2026-11-17T11:47:00',
          'ends_at': '2026-11-17T12:20:00',
          ...extra,
        });

    test('an explicit prayer event replaces the generated block: planned / departed / answered', () {
      final on = _settings(prayerSettings: <String, dynamic>{});
      expect(_item(_snapshot(settings: on, events: [prayerEvent({})]), '2026-11-17:dhuhr').state, 'none');
      expect(_item(_snapshot(settings: on, events: [prayerEvent({'actual_start_at': '2026-11-17T11:50:00'})]), '2026-11-17:dhuhr').state, 'departed');
      expect(_item(_snapshot(settings: on, events: [prayerEvent({'actual_start_at': '2026-11-17T11:50:00', 'actual_end_at': '2026-11-17T12:25:00'})]), '2026-11-17:dhuhr').state, 'answered');
      // "prayed at home": done with no actual times
      expect(_item(_snapshot(settings: on, events: [prayerEvent({'status': 'done'})]), '2026-11-17:dhuhr').state, 'answered');
      // never two items for one prayer
      final s = _snapshot(settings: on, events: [prayerEvent({})]);
      expect(s.items.where((i) => i.ref == '2026-11-17:dhuhr').length, 1);
    });

    test('tasks of the moment: the end of an answered prayer is its real end', () {
      final s = _snapshot(settings: _settings(prayerSettings: <String, dynamic>{}), events: [prayerEvent({'actual_start_at': '2026-11-17T11:50:00', 'actual_end_at': '2026-11-17T12:25:00'})]);
      expect(s.prayerEndMin['dhuhr'], 745);
    });

    test('the measurement: the venue and its current times; none for home or Friday dhuhr', () {
      final s = _snapshot(settings: _settings(prayerSettings: <String, dynamic>{}));
      final m = s.contexts['2026-11-17:dhuhr']!.measure!;
      expect([m.venue, m.walkMin, m.prayerMin, m.returnMin], ['mosque_home', 8, 12, 8]);
      final home = _snapshot(settings: _settings(prayerSettings: {
        'venue_overrides': [
          {'days': [2], 'prayers': ['asr'], 'venue': 'home'}
        ]
      }));
      expect(home.contexts['2026-11-17:asr']!.measure, isNull);
      expect(home.contexts['2026-11-17:dhuhr']!.measure, isNotNull);
    });
  });

  group('wake', () {
    test('the planned wake minute; answered once a sleep log ends that day', () {
      final open = _snapshot();
      final w = _item(open, '2026-11-17');
      expect([w.kind, w.wakeMin, w.state], ['wake', 390, 'open']);
      final log = SleepLog.fromJson(_row({'id': 'l1', 'sleep_start': '2026-11-16T22:30:00', 'sleep_end': '2026-11-17T06:40:00', 'source': 'manual'}));
      expect(_item(_snapshot(sleep: [log]), '2026-11-17').state, 'answered');
      final yesterdayLog = SleepLog.fromJson(_row({'id': 'l0', 'sleep_start': '2026-11-15T22:30:00', 'sleep_end': '2026-11-16T06:40:00', 'source': 'manual'}));
      expect(_item(_snapshot(sleep: [yesterdayLog]), '2026-11-17').state, 'open');
    });

    test('no wake target: no item', () => expect(_snapshot(settings: _settings(wake: null)).items.where((i) => i.kind == 'wake'), isEmpty));

    test('the planned bedtime of the previous night is remembered for the sleep log', () {
      expect(_snapshot().contexts['2026-11-17']!.plannedBedtime, DateTime(2026, 11, 16, 22, 30));
    });
  });

  group('the whole path', () {
    test('field mode off: the same items give no question at all', () {
      final s = _snapshot(settings: _settings(prayerSettings: <String, dynamic>{}, fieldMode: false), routines: [_routine('r1', 'university', '09:00', '10:30')]);
      expect(s.items, isNotEmpty);
      expect(pendingQuestions(fieldMode: false, skipped: const {}, nowMin: 700, items: s.items).now, isEmpty);
    });

    test('a block that ended asks "what did you do?"; a skipped ref is not asked', () {
      final s = _snapshot(routines: [_routine('r1', 'university', '09:00', '10:30')]);
      final q = pendingQuestions(fieldMode: true, skipped: const {}, nowMin: 640, items: s.items).now;
      expect([for (final x in q) x.type], ['block']); // the wake window (06:30 + 4 h) is over
      expect(pendingQuestions(fieldMode: true, skipped: const {'r1:2026-11-17'}, nowMin: 640, items: s.items).now.where((x) => x.type == 'block'), isEmpty);
    });

    test('skipped refs come from field_state.skipped; anything else is ignored', () {
      expect(skippedRefs(_settings(fieldState: {'skipped': {'a': '2026-11-17T00:00:00Z', 'b': 'x'}})), {'a', 'b'});
      expect(skippedRefs(_settings(fieldState: {'skipped': 5})), isEmpty);
      expect(skippedRefs(_settings()), isEmpty);
    });

    test('tasks of the moment: only open tasks of today tied to a prayer', () {
      Idea idea(String id, Map<String, dynamic> j) => Idea.fromJson(_row({'id': id, 'title': 't$id', 'kind': 'task', 'status': 'active', 'priority': 0, 'remind_date': '2026-11-17', 'remind_prayer': 'dhuhr', ...j}));
      final out = momentTasksOf([
        idea('a', {}),
        idea('b', {'status': 'done'}),
        idea('c', {'remind_date': '2026-11-18'}),
        idea('d', {'remind_prayer': null}),
        idea('e', {'status': 'inbox', 'priority': 3, 'group_name': 'مشتريات'}),
        idea('f', {'kind': 'project'}),
      ], _today);
      expect([for (final t in out) t.id]..sort(), ['a', 'e']);
      expect(out.firstWhere((t) => t.id == 'e').group, 'مشتريات');
    });
  });
}
