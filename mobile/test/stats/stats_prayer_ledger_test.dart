// OWNER: Member 5. The statistics ledger (computeDayLedger/dayLedger) against contracts/test_vectors/free_gaps_with_prayer.json,
// the display label "الصلاة وما يتصل بها", and the neutral behaviour when there are no prayer minutes.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/compute_gaps.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/features/stats/stats_compute.dart';
import 'package:yawmi/features/stats/stats_prayer_strings.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-11-01T00:00:00Z';

Map<String, dynamic> _load(String name) =>
    jsonDecode(File('../contracts/test_vectors/$name').readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _map(Object? o) => Map<String, dynamic>.from(o as Map);
List<Map<String, dynamic>> _maps(Object? o) => [for (final x in o as List) _map(x)];
Map<String, dynamic> _row(Map<String, dynamic> j) => {'created_at': _stamp, 'updated_at': _stamp, ...j};

String _hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// One day resolved by the schedule engine, wrapped as the statistics module receives it.
class _Built {
  _Built(this.settings, this.engine);
  final UserSettings settings;
  final DayEngine engine;

  DayLedger get ledger => dayLedger(engine, tripMargin: settings.tripMarginMin, safetyPct: settings.safetyMarginPct);
}

_Built _build(String date, Map<String, dynamic> times, Map<String, dynamic> settingsJson, Object? prayerSettings,
    List<Map<String, dynamic>> routinesJson, List<Map<String, dynamic>> eventsJson) {
  final day = DateTime.parse(date);
  final settings = UserSettings.fromJson(_row({'id': 's', ...settingsJson, 'prayer_settings': prayerSettings}));
  final prayer = PrayerDay.fromJson(_row({'id': 'p-$date', 'date': date, 'latitude': 0, 'longitude': 0, 'method': 3, ...times}));
  final routines = [for (final r in routinesJson) Routine.fromJson(_row(r))];
  final events = [for (final e in eventsJson) CalEvent.fromJson(_row(e))];
  final blocks = resolveDay(day, routines, events, prayer, settings);
  final b = dayBounds(day, prayer, settings);
  final margins = <String, int>{for (final r in routines) if (r.deletedAt == null && r.marginMin != null) r.id: r.marginMin!};
  return _Built(settings, DayEngine(date: day, blocks: blocks, dayStart: b.start, dayEnd: b.end, routineMargins: margins));
}

List<Map<String, dynamic>> _gapsJson(List<Gap> gaps) =>
    [for (final g in gaps) {'start': _hm(g.start), 'end': _hm(g.end), 'minutes': g.minutes, 'usable_min': g.usableMinutes}];

/// The vector's `accounts` map: block kinds by wire name plus `margin`; zero accounts are absent.
Map<String, int> _accounts(DayLedger l) {
  final m = <String, int>{};
  l.kinds.forEach((k, v) {
    if (v > 0) m[k.wire] = v;
  });
  if (l.margin > 0) m['margin'] = l.margin;
  return m;
}

void main() {
  final blocksDoc = _load('prayer_blocks.json');
  final times = _map(blocksDoc['prayer_times']);
  final st = _map(blocksDoc['settings']);
  final scenarios = _maps(blocksDoc['scenarios']);

  _Built scenario(String name, {Object? prayerSettings, bool useScenarioSettings = true}) {
    final s = scenarios.firstWhere((x) => x['name'] == name);
    return _build(s['date'] as String, times, st, useScenarioSettings ? s['prayer_settings'] : prayerSettings,
        _maps(s['routines']), _maps(s['events']));
  }

  void expectCase(_Built b, Map<String, dynamic> want) {
    final l = b.ledger;
    final wantLedger = _map(want['ledger']);
    expect(_gapsJson(l.gaps), want['gaps']);
    expect(_accounts(l), wantLedger['accounts']);
    expect(l.free, wantLedger['free_min']);
    expect(l.crumbs, wantLedger['crumbs_min']);
    expect(l.windowMin, wantLedger['window_min']);
    expect(l.balanced, wantLedger['balanced']);
    // the constraint itself: sum(accounts) + free + crumbs = window length = the engine window
    expect(l.accountsMin + l.free + l.crumbs, l.windowMin);
    expect(l.windowMin, b.engine.dayEnd.difference(b.engine.dayStart).inMinutes);
  }

  group('free_gaps_with_prayer.json: the statistics ledger equals the engine ledger', () {
    final doc = _load('free_gaps_with_prayer.json');
    const allOff = {'enabled': {'fajr': false, 'dhuhr': false, 'asr': false, 'maghrib': false, 'isha': false}};
    for (final c in _maps(doc['cases'])) {
      final name = c['scenario'] as String;
      test('$name: with_prayer', () => expectCase(scenario(name), _map(c['with_prayer'])));
      test('$name: without_prayer (all prayers disabled)', () {
        expectCase(scenario(name, prayerSettings: allOff, useScenarioSettings: false), _map(c['without_prayer']));
      });
      test('$name: prayer_settings = null gives the same numbers as without_prayer', () {
        expectCase(scenario(name, prayerSettings: null, useScenarioSettings: false), _map(c['without_prayer']));
      });
      test('$name: the week ledger of that day keeps the invariant and the same minutes', () {
        final b = scenario(name);
        final l = b.ledger;
        final w = weekLedger([b.engine], tripMargin: b.settings.tripMarginMin, safetyPct: b.settings.safetyMarginPct);
        expect(w.balanced, isTrue);
        expect(w.windowMin, l.windowMin);
        expect(w.free, l.free);
        expect(w.crumbs, l.crumbs);
        expect(w.margin, l.margin);
        expect(w.kind(BlockKind.prayer), l.kinds[BlockKind.prayer] ?? 0);
      });
    }
  });

  group('التسمية: «الصلاة وما يتصل بها» تسمية عرض فقط', () {
    test('النص ثابت والحساب نفسه BlockKind.prayer', () {
      expect(StatsPrayerStrings.prayerAccountLabel, 'الصلاة وما يتصل بها');
      expect(statsAccountLabel(BlockKind.prayer), 'الصلاة وما يتصل بها');
      expect(BlockKind.prayer.wire, 'prayer');
      expect(BlockKind.prayer.labelAr, 'صلاة'); // the enum is unchanged
    });

    test('بقية الحسابات تحتفظ بتسمياتها', () {
      for (final k in BlockKind.values) {
        if (k == BlockKind.prayer) continue;
        expect(statsAccountLabel(k), k.labelAr);
      }
    });

    test('عناصر الميزان في الإحصاءات: الصلاة بالتسمية الجديدة والأرقام من المتجه', () {
      final b = scenario('university_day_explicit_prayers');
      final w = weekLedger([b.engine], tripMargin: b.settings.tripMarginMin, safetyPct: b.settings.safetyMarginPct);
      final entries = ledgerEntries(w);
      final prayer = entries.where((e) => e.kind == BlockKind.prayer).single;
      expect(prayer.label, 'الصلاة وما يتصل بها');
      expect(prayer.min, 96);
      expect(prayer.hours, '1.6 س');
      expect(entries.where((e) => e.part == LedgerPart.margin).single.min, 60);
      expect(entries.where((e) => e.part == LedgerPart.free).single.min, 275);
      expect(entries.where((e) => e.part == LedgerPart.crumbs).single.min, 24);
      // every minute of the window shows in exactly one entry
      expect(entries.fold<int>(0, (s, e) => s + e.min), w.windowMin);
    });

    test('يوم البيت: الصلاة 159 دقيقة والمجموع يساوي النافذة', () {
      final b = scenario('home_day');
      final w = weekLedger([b.engine], tripMargin: b.settings.tripMarginMin, safetyPct: b.settings.safetyMarginPct);
      final entries = ledgerEntries(w);
      expect(entries.where((e) => e.kind == BlockKind.prayer).single.min, 159);
      expect(entries.fold<int>(0, (s, e) => s + e.min), 1040);
    });
  });

  group('التقريب بالأعداد الصحيحة نصفاً لأعلى (للصلاة فقط)', () {
    test('prayerHoursText', () {
      expect(prayerHoursText(60), '1 س');
      expect(prayerHoursText(165), '2.8 س'); // 2.75 -> 2.8
      expect(prayerHoursText(96), '1.6 س');
      expect(prayerHoursText(45), '0.8 س'); // 0.75 -> 0.8
      expect(prayerHoursText(3), '0.1 س'); // 0.05 -> 0.1 (half up)
      expect(prayerHoursText(2), '0 س'); // 0.033 -> 0.0
      expect(prayerHoursText(117), '2 س'); // 1.95 -> 2.0 shown as 2
      expect(prayerHoursText(0), '0 س');
    });
  });

  group('لا رسالة ولا لون تحذير عند غياب بيانات الصلاة', () {
    test('صفر دقائق صلاة: لا عنصر للصلاة في الميزان ولا نص إضافي', () {
      final b = scenario('home_day', prayerSettings: null, useScenarioSettings: false);
      final w = weekLedger([b.engine], tripMargin: b.settings.tripMarginMin, safetyPct: b.settings.safetyMarginPct);
      expect(w.kind(BlockKind.prayer), 0);
      final entries = ledgerEntries(w);
      expect(entries.where((e) => e.kind == BlockKind.prayer), isEmpty);
      expect(entries.where((e) => e.label.contains('الصلاة')), isEmpty);
      expect(entries.map((e) => e.part).toSet(), {LedgerPart.free});
    });

    test('أسبوع بلا أيام: لا عناصر ولا أخطاء', () {
      final w = weekLedger(const <DayEngine>[], tripMargin: 15, safetyPct: 10);
      expect(ledgerEntries(w), isEmpty);
    });

    test('نقص دقائق الصلاة (كتلة متخطّاة) يبقي الميزان متوازناً بلا نص جديد', () {
      // a fixed appointment covers the whole prayer: the generated block has no visible minutes
      final b = scenario('fully_cut_by_fixed_appointment');
      final l = b.ledger;
      expect(l.balanced, isTrue);
      final w = weekLedger([b.engine], tripMargin: b.settings.tripMarginMin, safetyPct: b.settings.safetyMarginPct);
      final labels = ledgerEntries(w).map((e) => e.label).toList();
      const allowed = {'الصلاة وما يتصل بها', 'فراغ', 'فتات (أقل من 15 د)', 'هوامش الرحلات'};
      for (final t in labels) {
        if (allowed.contains(t)) continue;
        // any other label must be a plain block-kind label, never a message
        expect(BlockKind.values.map((k) => k.labelAr), contains(t));
      }
    });

    test('ملف نصوص الصلاة في الإحصاءات يحوي التسمية فقط: لا كلمة محاسبة', () {
      final src = File('lib/features/stats/stats_prayer_strings.dart').readAsStringSync();
      final literals = RegExp(r"'([^'\n]*)'").allMatches(src).map((m) => m.group(1)!).toList();
      expect(literals, ['الصلاة وما يتصل بها']);
      for (final w in ['فشل', 'تأخر', 'ضاع', 'فاتت', 'فاتك', 'تقصير', 'خسر', 'عقاب']) {
        expect(src.contains(w), isFalse);
      }
    });
  });

  test('تعطيل الصلاة لا يغيّر ميزاناً قديماً: حساب بلا صلاة مولَّدة يعطي الأرقام السابقة', () {
    final b = scenario('university_day_explicit_prayers', prayerSettings: null, useScenarioSettings: false);
    final l = b.ledger;
    expect(_accounts(l), {'commute': 295, 'course': 120, 'margin': 70, 'prayer': 45, 'university': 170});
    expect(l.free, 330);
    expect(l.crumbs, 10);
  });
}
