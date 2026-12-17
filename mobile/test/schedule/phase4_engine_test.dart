// OWNER: Member 4. Phase 4 engine against contracts/test_vectors/{prayer_blocks,free_gaps_with_prayer,now_and_next}.json
// plus a few edge cases (Friday, explicit prayer / fixed appointment, null vs {}).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/notifications/notification_ids.dart';
import 'package:yawmi/features/schedule/engine/compute_gaps.dart';
import 'package:yawmi/features/schedule/engine/ledger.dart';
import 'package:yawmi/features/schedule/engine/now_and_next.dart';
import 'package:yawmi/features/schedule/engine/prayer_blocks.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-11-01T00:00:00Z';

Map<String, dynamic> _load(String name) =>
    jsonDecode(File('../contracts/test_vectors/$name').readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _map(Object? o) => Map<String, dynamic>.from(o as Map);
List<Map<String, dynamic>> _maps(Object? o) => [for (final x in o as List) _map(x)];

Map<String, dynamic> _row(Map<String, dynamic> j) => {'created_at': _stamp, 'updated_at': _stamp, ...j};

PrayerDay _prayer(Map<String, dynamic> times, String date) =>
    PrayerDay.fromJson(_row({'id': 'p-$date', 'date': date, 'latitude': 0, 'longitude': 0, 'method': 3, ...times}));

UserSettings _settings(Map<String, dynamic> s, Object? prayerSettings) =>
    UserSettings.fromJson(_row({'id': 's', ...s, 'prayer_settings': prayerSettings}));

String _hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class _Day {
  _Day(this.date, this.settings, this.prayer, this.routines, this.events)
      : blocks = resolveDay(date, routines, events, prayer, settings),
        window = dayBounds(date, prayer, settings);
  final DateTime date;
  final UserSettings settings;
  final PrayerDay prayer;
  final List<Routine> routines;
  final List<CalEvent> events;
  final List<ResolvedBlock> blocks;
  final ({DateTime start, DateTime end}) window;

  List<ResolvedBlock> get explicit => [for (final b in blocks) if (b is! GeneratedPrayerBlock) b];

  PrayerBlocksResult get prayers => computePrayerBlocks(
      date: date,
      prayer: prayer,
      explicit: explicit,
      windowStart: window.start,
      windowEnd: window.end,
      prayerSettings: settings.prayerSettings);

  int? _marginOf(ResolvedBlock b) => routines.where((r) => r.id == b.routineId).map((r) => r.marginMin).firstOrNull;

  LedgerResult get ledger => computeLedger(blocks, window.start, window.end,
      tripMarginMin: settings.tripMarginMin, safetyMarginPct: settings.safetyMarginPct, marginMinOf: _marginOf);

  Map<String, dynamic> nowJson(DateTime now) => nowAndNext(
          now: now,
          blocks: blocks,
          windowStart: window.start,
          windowEnd: window.end,
          tripMarginMin: settings.tripMarginMin,
          safetyMarginPct: settings.safetyMarginPct,
          marginMinOf: _marginOf)
      .toJson();
}

_Day _dayOf(String date, Map<String, dynamic> times, Map<String, dynamic> settings, Object? prayerSettings,
        {List<Map<String, dynamic>> routines = const [], List<Map<String, dynamic>> events = const []}) =>
    _Day(
      DateTime.parse(date),
      _settings(settings, prayerSettings),
      _prayer(times, date),
      [for (final r in routines) Routine.fromJson(_row(r))],
      [for (final e in events) CalEvent.fromJson(_row(e))],
    );

List<Map<String, dynamic>> _gapsJson(List<Gap> gaps) =>
    [for (final g in gaps) {'start': _hm(g.start), 'end': _hm(g.end), 'minutes': g.minutes, 'usable_min': g.usableMinutes}];

Map<String, dynamic> _ledgerJson(LedgerResult l) =>
    {'accounts': l.accounts, 'free_min': l.freeMin, 'crumbs_min': l.crumbsMin, 'window_min': l.windowMin, 'balanced': l.balanced};

void main() {
  final blocksDoc = _load('prayer_blocks.json');
  final times = _map(blocksDoc['prayer_times']);
  final st = _map(blocksDoc['settings']);
  final scenarios = _maps(blocksDoc['scenarios']);

  _Day scenario(String name, {Object? off}) {
    final s = scenarios.firstWhere((x) => x['name'] == name);
    return _dayOf(s['date'] as String, times, st, off ?? s['prayer_settings'],
        routines: _maps(s['routines']), events: _maps(s['events']));
  }

  group('prayer_blocks.json', () {
    for (final s in scenarios) {
      final name = s['name'] as String;
      test(name, () {
        final d = scenario(name);
        expect([_hm(d.window.start), _hm(d.window.end)], s['window']);

        final explicit = [...d.explicit]..sort((a, b) {
            final c = a.start.compareTo(b.start);
            return c != 0 ? c : a.end.compareTo(b.end);
          });
        expect([for (final b in explicit) [b.title, _hm(b.start), _hm(b.end)]], s['explicit']);

        final got = d.prayers;
        expect([
          for (final g in got.generated)
            {
              'prayer': g.prayer,
              'jama': _hm(g.jama),
              'start': _hm(g.start),
              'end': _hm(g.end),
              'overlap': g.overlap,
              'visible': [for (final v in g.visible) [_hm(v.start), _hm(v.end)]],
            }
        ], s['generated']);
        expect(got.suppressed, s['suppressed']);

        // the day's blocks carry exactly the visible segments, marked as generated
        final gen = d.blocks.whereType<GeneratedPrayerBlock>().toList();
        expect(gen.length, got.generated.fold<int>(0, (n, g) => n + g.visible.length));
        expect(gen.every((b) => b.kind == BlockKind.prayer && b.source == kSourceGenerated), true);

        expect(_ledgerJson(d.ledger), s['ledger']);
        expect(_gapsJson(d.ledger.gaps), s['gaps']);
      });
    }
  });

  group('free_gaps_with_prayer.json', () {
    final doc = _load('free_gaps_with_prayer.json');
    const off = {'enabled': {'fajr': false, 'dhuhr': false, 'asr': false, 'maghrib': false, 'isha': false}};
    for (final c in _maps(doc['cases'])) {
      final name = c['scenario'] as String;
      test(name, () {
        final without = scenario(name, off: off);
        final withPrayer = scenario(name);
        for (final pair in [(without, 'without_prayer'), (withPrayer, 'with_prayer')]) {
          final want = _map(c[pair.$2]);
          expect(_gapsJson(pair.$1.ledger.gaps), want['gaps']);
          expect(_ledgerJson(pair.$1.ledger), want['ledger']);
        }
      });
    }
  });

  group('now_and_next.json', () {
    final doc = _load('now_and_next.json');
    final date = doc['date'] as String;
    final day = _dayOf(date, _map(doc['prayer_times']), _map(doc['settings']), <String, dynamic>{},
        routines: _maps(doc['routines']));

    test('window', () => expect([_hm(day.window.start), _hm(day.window.end)], doc['window']));

    for (final c in _maps(doc['cases'])) {
      final at = c['now'] as String;
      test('now $at', () {
        final p = [for (final x in at.split(':')) int.parse(x)];
        final base = DateTime.parse(date);
        final now = DateTime(base.year, base.month, base.day, p[0], p[1], p.length > 2 ? p[2] : 0);
        final want = Map<String, dynamic>.of(c)..remove('now');
        expect(day.nowJson(now), want);
      });
    }
  });

  group('edge cases', () {
    // 2026-11-17 is a Tuesday, 2026-11-20 a Friday.
    test('prayer_settings null = off (old behaviour), {} = on with the defaults', () {
      final off = _dayOf('2026-11-17', times, st, null);
      expect(off.blocks, isEmpty);
      expect(off.prayers.generated, isEmpty);
      expect(off.prayers.suppressed, isEmpty);
      final on = _dayOf('2026-11-17', times, st, <String, dynamic>{});
      expect(on.blocks.length, 5);
      expect(on.ledger.accounts, {'prayer': 159});
    });

    test('Friday: only dhuhr uses jumuah, and a partial override keeps the other values', () {
      final d = _dayOf('2026-11-20', times, st, {
        'jumuah': {'prayer_min': 45}
      });
      final dhuhr = d.prayers.generated.firstWhere((g) => g.prayer == 'dhuhr');
      expect([_hm(dhuhr.start), _hm(dhuhr.jama), _hm(dhuhr.end)], ['11:40', '11:55', '12:48']);
      final asr = d.prayers.generated.firstWhere((g) => g.prayer == 'asr');
      expect([_hm(asr.start), _hm(asr.end)], ['14:37', '15:10']);
    });

    test('a fixed appointment takes the whole prayer: no segment, overlap, not suppressed, balanced ledger', () {
      final d = scenario('fully_cut_by_fixed_appointment');
      expect(d.prayers.suppressed, isEmpty);
      expect(d.blocks.whereType<GeneratedPrayerBlock>().any((b) => b.prayer == 'dhuhr'), false);
      expect(d.ledger.balanced, true);
    });

    test('an appointment in the middle splits a prayer into two segments', () {
      final d = _dayOf('2026-11-17', times, st, <String, dynamic>{}, events: [
        {'id': 'e1', 'title': 'موعد', 'kind': 'other', 'starts_at': '2026-11-17T11:50:00', 'ends_at': '2026-11-17T12:00:00'}
      ]);
      final dhuhr = d.prayers.generated.firstWhere((g) => g.prayer == 'dhuhr');
      expect(dhuhr.overlap, true);
      expect([for (final v in dhuhr.visible) '${_hm(v.start)}-${_hm(v.end)}'], ['11:47-11:50', '12:00-12:20']);
      expect(d.ledger.balanced, true);
    });

    test('explicit prayer suppresses when it STARTS in [adhan, boundary), not at the boundary itself', () {
      List<String> suppressedAt(String start) => _dayOf('2026-11-17', times, st, <String, dynamic>{}, events: [
            {'id': 'e1', 'title': 'صلاة', 'kind': 'prayer', 'starts_at': '2026-11-17T$start:00', 'ends_at': '2026-11-17T23:00:00'}
          ]).prayers.suppressed;
      expect(suppressedAt('11:40'), ['dhuhr']);
      expect(suppressedAt('14:29'), ['dhuhr']);
      expect(suppressedAt('14:30'), ['asr']);
    });

    test('a disabled prayer is neither generated nor listed as suppressed', () {
      final d = _dayOf('2026-11-17', times, st, {
        'enabled': {'asr': false}
      });
      expect(d.prayers.generated.map((g) => g.prayer).toList(), ['fajr', 'dhuhr', 'maghrib', 'isha']);
      expect(d.prayers.suppressed, isEmpty);
    });

    test('computeGaps agrees with the ledger on a day without trips', () {
      final d = scenario('home_day');
      expect(_gapsJson(computeGaps(d.blocks, d.window.start, d.window.end, 10)), _gapsJson(d.ledger.gaps));
    });

    test('a window past midnight is labelled 24:30 like the reference', () {
      expect(dayClock(DateTime(2026, 11, 17), DateTime(2026, 11, 18, 0, 30)), '24:30');
    });

    test('a heads-up that would fire inside a generated prayer moves before it, with the real lead time', () {
      final lecture = ResolvedBlock(
          title: 'محاضرة', kind: BlockKind.university, start: DateTime(2026, 11, 17, 12, 30), end: DateTime(2026, 11, 17, 13, 30));
      final out = planBlockReminders([lecture], DateTime(2026, 11, 17, 8),
          quiet: [(start: DateTime(2026, 11, 17, 11, 42), end: DateTime(2026, 11, 17, 12, 15))]);
      expect(_hm(out.single.at), '11:41');
      expect(out.single.body, contains('49 دقيقة'));
    });
  });
}
