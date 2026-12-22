// OWNER: Member 4. What the answers write: events, activities, sleep logs, the skip list and the local measurement log.
// Every write is idempotent (the same answer twice leaves the same rows).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/prayer/prayer_calibration.dart';
import 'package:yawmi/features/prayer/prayer_observation_log.dart';
import 'package:yawmi/features/schedule/engine/compute_gaps.dart';
import 'package:yawmi/features/schedule/engine/ledger.dart';
import 'package:yawmi/features/schedule/engine/prayer_blocks.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/features/schedule/field/field_items.dart';
import 'package:yawmi/features/schedule/field/field_logic.dart';
import 'package:yawmi/features/schedule/field/field_writer.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

const _stamp = '2026-11-01T00:00:00Z';
const _times = {'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20'};

Map<String, dynamic> _row(Map<String, dynamic> j) => {'created_at': _stamp, 'updated_at': _stamp, ...j};

class MemObsStore implements ObservationStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
}

PrayerDay _prayer(String date) => PrayerDay.fromJson(_row({'id': 'p-$date', 'date': date, 'latitude': 0, 'longitude': 0, 'method': 3, ..._times}));

Routine _routine() => Routine.fromJson(_row({
      'id': 'r1',
      'title': 'محاضرة',
      'kind': 'university',
      'sort_order': 1,
      'day_of_week': 1,
      'days_mask': 2,
      'day_overrides': <String, dynamic>{},
      'start_mode': 'fixed',
      'start_time': '09:00',
      'end_mode': 'fixed',
      'end_time': '10:30',
      'duration_min': null,
      'active': true,
      'learn': false,
    }));

late InMemoryRepo<CalEvent> events;
late InMemoryRepo<Activity> activities;
late InMemoryRepo<SleepLog> sleepLogs;
late InMemoryRepo<UserSettings> settings;
late MemObsStore obsStore;
late DateTime now;

FieldWriter writer() => FieldWriter(
      events: events,
      activities: activities,
      sleepLogs: sleepLogs,
      settings: settings,
      observations: PrayerObservationLog(obsStore, clock: () => now),
      clock: () => now,
    );

DateTime _day(int d) => DateTime(2026, 11, d); // 17 = Tuesday, 20 = Friday

Future<UserSettings> _seed({Object? prayerSettings = const <String, dynamic>{}, Map<String, dynamic> extra = const {}}) =>
    settings.upsert(UserSettings.fromJson(_row({
      'id': 's',
      'trip_margin_min': 15,
      'safety_margin_pct': 10,
      'target_bedtime': '22:30',
      'target_wake_time': '06:30',
      'prayer_settings': prayerSettings,
      'field_mode': true,
      ...extra,
    })));

FieldContext _blockCtx() => FieldContext(
      ref: 'r1:2026-11-17',
      kind: kItemBlock,
      title: 'محاضرة',
      date: _day(17),
      routine: _routine(),
      plannedStart: DateTime(2026, 11, 17, 9),
      plannedEnd: DateTime(2026, 11, 17, 10, 30),
    );

Future<FieldSnapshot> _snapshot(DateTime day, {List<Routine> routines = const []}) async {
  final s = (await settings.list()).first;
  final evs = await events.list();
  final prayer = _prayer('2026-11-${day.day}');
  final blocks = resolveDay(day, routines, evs, prayer, s);
  final w = dayBounds(day, prayer, s);
  final explicit = [for (final b in blocks) if (b is! GeneratedPrayerBlock) b];
  final gen = s.prayerSettings == null
      ? null
      : computePrayerBlocks(date: day, prayer: prayer, explicit: explicit, windowStart: w.start, windowEnd: w.end, prayerSettings: s.prayerSettings);
  return buildFieldSnapshot(
    today: day,
    todayBlocks: blocks,
    yesterdayBlocks: const [],
    routines: routines,
    events: evs,
    generated: gen,
    prayerToday: prayer,
    prayerYesterday: null,
    settings: s,
    sleepLogs: await sleepLogs.list(),
    windowEnd: w.end,
  );
}

void main() {
  setUp(() {
    events = InMemoryRepo<CalEvent>(CalEvent.fromJson);
    activities = InMemoryRepo<Activity>(Activity.fromJson);
    sleepLogs = InMemoryRepo<SleepLog>(SleepLog.fromJson);
    settings = InMemoryRepo<UserSettings>(UserSettings.fromJson);
    obsStore = MemObsStore();
    now = DateTime(2026, 11, 17, 10, 40);
  });

  group('"what did you do?"', () {
    test('what was planned, ending as planned: one done event with the actual times', () async {
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.planned, endChoice: EndChoice.plannedEnd, prayerOfDate: _prayer('2026-11-17'));
      final e = (await events.list()).single;
      expect([e.status, e.isException, e.routineId, e.actualStartAt!.toLocal(), e.actualEndAt!.toLocal()],
          [EventStatus.done, true, 'r1', DateTime(2026, 11, 17, 9), DateTime(2026, 11, 17, 10, 30)]);
      expect(await activities.list(), isEmpty);
    });

    test('ending now', () async {
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.planned, endChoice: EndChoice.now, prayerOfDate: _prayer('2026-11-17'));
      expect((await events.list()).single.actualEndAt!.toLocal(), DateTime(2026, 11, 17, 10, 40));
    });

    test('a time chosen by the person', () async {
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.planned, endChoice: EndChoice.at, atEndMin: 10 * 60 + 5, prayerOfDate: _prayer('2026-11-17'));
      expect((await events.list()).single.actualEndAt!.toLocal(), DateTime(2026, 11, 17, 10, 5));
    });

    test('the same answer twice leaves ONE event', () async {
      for (var i = 0; i < 3; i++) {
        await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.planned, endChoice: EndChoice.plannedEnd, prayerOfDate: _prayer('2026-11-17'));
      }
      expect((await events.list()).length, 1);
    });

    test('an existing exception event of that day is updated, never doubled', () async {
      await events.upsert(CalEvent.create(
          title: 'محاضرة', kind: BlockKind.university, startsAt: DateTime(2026, 11, 17, 9), endsAt: DateTime(2026, 11, 17, 10, 30), routineId: 'r1', isException: true));
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.planned, endChoice: EndChoice.now, prayerOfDate: _prayer('2026-11-17'));
      final all = await events.list();
      expect(all.length, 1);
      expect(all.single.status, EventStatus.done);
    });

    test('something else that exists: the occurrence is skipped and ONE linked activity of the goal is written', () async {
      final goal = Goal.fromJson(_row({'id': 'g1', 'title': 'قراءة', 'domain': 'reading', 'weekly_target_min': 120, 'active': true}));
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.other, endChoice: EndChoice.plannedEnd, goal: goal, prayerOfDate: _prayer('2026-11-17'));
      final e = (await events.list()).single;
      expect([e.status, e.actualStartAt, e.actualEndAt], [EventStatus.skipped, null, null]);
      final a = (await activities.list()).single;
      expect([a.goalId, a.title, a.domain, a.durationMin, a.status, a.eventId, a.startedAt.toLocal()],
          ['g1', 'قراءة', GoalDomain.reading, 90, ActivityStatus.done, e.id, DateTime(2026, 11, 17, 9)]);
      // again, with another end: the same activity is updated
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.other, endChoice: EndChoice.now, goal: goal, prayerOfDate: _prayer('2026-11-17'));
      expect((await activities.list()).single.durationMin, 100);
      expect((await events.list()).length, 1);
    });

    test('outside every routine: the typed title and domain; an empty interval writes no activity', () async {
      await writer().answerBlock(
          ctx: _blockCtx(), answer: BlockAnswerKind.outside, endChoice: EndChoice.now, title: 'مراجعة', domain: GoalDomain.study, prayerOfDate: _prayer('2026-11-17'));
      final a = (await activities.list()).single;
      expect([a.title, a.domain, a.goalId, a.durationMin], ['مراجعة', GoalDomain.study, null, 100]);

      now = DateTime(2026, 11, 17, 9); // "now" = the start: an empty interval
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.outside, endChoice: EndChoice.now, title: 'مراجعة', prayerOfDate: _prayer('2026-11-17'));
      expect(await activities.list(), isEmpty); // the earlier one is replaced by the latest answer
    });

    test('changing the answer to "what was planned" removes the activity of the earlier answer', () async {
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.outside, endChoice: EndChoice.now, title: 'x', prayerOfDate: _prayer('2026-11-17'));
      expect((await activities.list()).length, 1);
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.planned, endChoice: EndChoice.plannedEnd, prayerOfDate: _prayer('2026-11-17'));
      expect(await activities.list(), isEmpty);
      expect((await events.list()).single.status, EventStatus.done);
    });

    test('free time is recomputed from the real end (the rule that already exists)', () async {
      await _seed(prayerSettings: null);
      final r = _routine();
      Future<int> freeMin() async {
        final s = (await settings.list()).first;
        final prayer = _prayer('2026-11-17');
        final blocks = resolveDay(_day(17), [r], await events.list(), prayer, s);
        final w = dayBounds(_day(17), prayer, s);
        return computeLedger(blocks, w.start, w.end, tripMarginMin: 15, safetyMarginPct: 10).freeMin;
      }

      final before = await freeMin();
      now = DateTime(2026, 11, 17, 10, 0);
      await writer().answerBlock(ctx: _blockCtx(), answer: BlockAnswerKind.planned, endChoice: EndChoice.now, prayerOfDate: _prayer('2026-11-17'));
      expect(await freeMin() - before, 30); // it ended 30 minutes early
    });
  });

  group('prayer', () {
    Future<FieldContext> ctxOf(DateTime day, String p) async {
      await _seed();
      return (await _snapshot(day)).contexts['${toIso(day)}:$p']!;
    }

    test('departure: an explicit event with the SAME planned times replaces the generated block, nothing moves', () async {
      final ctx = await ctxOf(_day(17), 'dhuhr');
      await writer().prayerDepart(ctx: ctx, departAt: DateTime(2026, 11, 17, 11, 50));
      final e = (await events.list()).single;
      expect([e.kind, e.startsAt.toLocal(), e.endsAt.toLocal(), e.actualStartAt!.toLocal(), e.status],
          [BlockKind.prayer, DateTime(2026, 11, 17, 11, 47), DateTime(2026, 11, 17, 12, 20), DateTime(2026, 11, 17, 11, 50), EventStatus.planned]);
      final s = await _snapshot(_day(17));
      expect(_state(s, '2026-11-17:dhuhr'), 'departed');
      expect(s.items.where((i) => i.ref == '2026-11-17:dhuhr').length, 1);
    });

    test('never before the adhan', () async {
      final ctx = await ctxOf(_day(17), 'maghrib');
      await writer().prayerDepart(ctx: ctx, departAt: DateTime(2026, 11, 17, 16, 40));
      expect((await events.list()).single.actualStartAt!.toLocal(), DateTime(2026, 11, 17, 16, 55));
    });

    test('the same departure twice leaves one event', () async {
      final ctx = await ctxOf(_day(17), 'dhuhr');
      for (var i = 0; i < 3; i++) {
        await writer().prayerDepart(ctx: ctx, departAt: DateTime(2026, 11, 17, 11, 50));
      }
      expect((await events.list()).length, 1);
    });

    test('done: the end is written and the three parts go to the local log (walk 8 / prayer 12 / return 8, 28 -> 35 min)', () async {
      final ctx = await ctxOf(_day(17), 'dhuhr');
      await writer().prayerDepart(ctx: ctx, departAt: DateTime(2026, 11, 17, 11, 50));
      final split = await writer().prayerDone(ctx: ctx, doneAt: DateTime(2026, 11, 17, 12, 25));
      expect(split!.toJson(), {'walk_min': 10, 'prayer_min': 15, 'return_min': 10});
      final e = (await events.list()).single;
      expect([e.actualEndAt!.toLocal(), e.status], [DateTime(2026, 11, 17, 12, 25), EventStatus.done]);
      final log = PrayerObservationLog(obsStore);
      expect([for (final o in await log.observations()) '${o.kind}:${o.venue}:${o.minutes}'], ['walk:mosque_home:10', 'prayer:mosque_home:15', 'return:mosque_home:10']);
      expect(_state(await _snapshot(_day(17)), '2026-11-17:dhuhr'), 'answered');
    });

    test('done twice: one event, the measurement is logged once', () async {
      final ctx = await ctxOf(_day(17), 'dhuhr');
      await writer().prayerDepart(ctx: ctx, departAt: DateTime(2026, 11, 17, 11, 50));
      for (var i = 0; i < 3; i++) {
        await writer().prayerDone(ctx: ctx, doneAt: DateTime(2026, 11, 17, 12, 25));
      }
      expect((await events.list()).length, 1);
      expect(await PrayerObservationLog(obsStore).count(), 3);
    });

    test('the log feeds rule C unchanged: five trips are enough for a suggestion', () async {
      final log = PrayerObservationLog(obsStore);
      for (var i = 0; i < 5; i++) {
        await log.addTrip(ref: 'd$i:dhuhr', venue: 'mosque_home', walkMin: 12, prayerMin: 12, returnMin: 8);
      }
      final r = suggestPrayerSettings(await log.observations(), null);
      expect([for (final g in r.suggestions) g.group], ['mosque_home.walk_min']);
      expect(r.suggestions.single.median, 12);
    });

    test('prayed at home: an event done with NO actual times, nothing measured', () async {
      final ctx = await ctxOf(_day(17), 'asr');
      await writer().prayerDepart(ctx: ctx, home: true);
      final e = (await events.list()).single;
      expect([e.status, e.actualStartAt, e.actualEndAt], [EventStatus.done, null, null]);
      expect(await PrayerObservationLog(obsStore).count(), 0);
      expect(_state(await _snapshot(_day(17)), '2026-11-17:asr'), 'answered');
    });

    test('skipped, or done without a departure: nothing is inferred', () async {
      final ctx = await ctxOf(_day(17), 'asr');
      await writer().skip(ctx.ref);
      expect(await PrayerObservationLog(obsStore).count(), 0);
      expect(await events.list(), isEmpty);
      final split = await writer().prayerDone(ctx: ctx, doneAt: DateTime(2026, 11, 17, 15, 20));
      expect(split, isNull);
      expect(await PrayerObservationLog(obsStore).count(), 0);
    });

    test('Friday dhuhr and a home venue are not measured', () async {
      final fri = await ctxOf(_day(20), 'dhuhr');
      await writer().prayerDepart(ctx: fri, departAt: DateTime(2026, 11, 20, 11, 45));
      expect(await writer().prayerDone(ctx: fri, doneAt: DateTime(2026, 11, 20, 12, 40)), isNull);
      expect(await PrayerObservationLog(obsStore).count(), 0);
    });

    test('a done time before the departure is clamped to it (no negative trip)', () async {
      final ctx = await ctxOf(_day(17), 'dhuhr');
      await writer().prayerDepart(ctx: ctx, departAt: DateTime(2026, 11, 17, 11, 50));
      expect(await writer().prayerDone(ctx: ctx, doneAt: DateTime(2026, 11, 17, 11, 40)), isNull);
      expect((await events.list()).single.actualEndAt!.toLocal(), DateTime(2026, 11, 17, 11, 50));
    });

    test('the log keeps the newest entries only and survives a damaged value', () async {
      final log = PrayerObservationLog(obsStore, capacity: 6);
      for (var i = 0; i < 4; i++) {
        await log.addTrip(ref: 'r$i', venue: 'mosque_home', walkMin: i, prayerMin: 10, returnMin: 8);
      }
      expect(await log.count(), 6);
      obsStore.value = 'not json';
      expect(await PrayerObservationLog(obsStore).observations(), isEmpty);
    });
  });

  group('wake', () {
    test('a manual sleep log from the planned bedtime to the wake time', () async {
      await _seed();
      final ctx = (await _snapshot(_day(17))).contexts['2026-11-17']!;
      now = DateTime(2026, 11, 17, 6, 40);
      await writer().wake(ctx: ctx);
      final l = (await sleepLogs.list()).single;
      expect([l.sleepStart.toLocal(), l.sleepEnd.toLocal(), l.source], [DateTime(2026, 11, 16, 22, 30), DateTime(2026, 11, 17, 6, 40), SleepSource.manual]);
    });

    test('unknown bedtime: eight hours before the wake time', () async {
      await _seed();
      final base = (await _snapshot(_day(17))).contexts['2026-11-17']!;
      final ctx = FieldContext(ref: base.ref, kind: base.kind, title: '', date: base.date);
      await writer().wake(ctx: ctx, wakeAt: DateTime(2026, 11, 17, 7));
      expect((await sleepLogs.list()).single.sleepStart.toLocal(), DateTime(2026, 11, 16, 23));
    });

    test('twice: one log; a log that already ends that day is left alone', () async {
      await _seed();
      final ctx = (await _snapshot(_day(17))).contexts['2026-11-17']!;
      for (var i = 0; i < 3; i++) {
        await writer().wake(ctx: ctx, wakeAt: DateTime(2026, 11, 17, 6, 40));
      }
      expect((await sleepLogs.list()).length, 1);
    });
  });

  group('skip and the field-mode switch', () {
    test('skip writes the ref, once, and drops entries older than 14 days', () async {
      await _seed(extra: {
        'field_state': {
          'skipped': {'old': '2026-10-01T00:00:00Z', 'recent': '2026-11-10T00:00:00Z', 'broken': 5}
        }
      });
      for (var i = 0; i < 2; i++) {
        await writer().skip('r1:2026-11-17');
      }
      final s = (await settings.list()).single;
      expect((s.fieldState['skipped'] as Map).keys.toSet(), {'recent', 'r1:2026-11-17'});
      expect(skippedRefs(s), {'recent', 'r1:2026-11-17'});
    });

    test('skip keeps the other settings and works without a settings row', () async {
      await _seed();
      await writer().skip('x');
      expect((await settings.list()).single.fieldMode, true);
      final fresh = InMemoryRepo<UserSettings>(UserSettings.fromJson);
      await FieldWriter(events: events, activities: activities, sleepLogs: sleepLogs, settings: fresh, clock: () => now).skip('y');
      expect(skippedRefs((await fresh.list()).single), {'y'});
    });

    test('the switch writes field_mode on the newest row and keeps everything else', () async {
      final s = await _seed(prayerSettings: <String, dynamic>{}, extra: {'field_mode': false});
      final on = withFieldMode([s], true);
      expect([on.fieldMode, on.id, on.prayerSettings], [true, s.id, isEmpty]);
      expect(withFieldMode([on], false).fieldMode, false);
    });
  });
}

String _state(FieldSnapshot s, String ref) => s.items.firstWhere((i) => i.ref == ref).state;

String toIso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
