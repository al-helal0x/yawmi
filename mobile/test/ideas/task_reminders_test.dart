// OWNER: Member 5. Task reminders: reminder_instants, normalize_group and the lead-time cleanup against
// contracts/test_vectors/task_reminders.json (every case), plus the plan a task gets and its notification ids.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/ideas/task_reminders.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

Map<String, dynamic> _vector() {
  for (final p in ['../contracts/test_vectors/task_reminders.json', 'contracts/test_vectors/task_reminders.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('task_reminders.json not found (run flutter test from mobile/)');
}

String _two(int n) => n.toString().padLeft(2, '0');
String _fmt(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}T${_two(d.hour)}:${_two(d.minute)}';

Idea _task({
  String id = 't1',
  DateTime? at,
  PrayerName? prayer,
  int offset = 0,
  String? date,
  List<int> before = const [],
  IdeaStatus status = IdeaStatus.active,
  DateTime? deleted,
}) =>
    Idea.create(title: 'مهمة', kind: IdeaKind.task, status: status, remindAt: at, remindPrayer: prayer, remindOffsetMin: offset, remindDate: date, remindBeforeMin: before)
        .copyWithJson({'id': id, if (deleted != null) 'deleted_at': deleted.toUtc().toIso8601String()});

void main() {
  final doc = _vector();

  test('الثوابت كما في المتجه', () {
    final c = Map<String, dynamic>.from(doc['constants'] as Map);
    expect(kDefaultAllDayReminderMin, c['default_allday_reminder_min']);
    expect(kBeforeMin, c['before_min']);
    expect(kBeforeMax, c['before_max']);
    expect(kBeforeCount, c['before_count']);
  });

  group('reminder_instants (task_reminders.json)', () {
    for (final r in (doc['reminders'] as List)) {
      final m = Map<String, dynamic>.from(r as Map);
      test(m['name'] as String, () {
        final got = reminderInstants(
          kind: m['kind'] as String,
          date: m['date'] as String,
          minute: m['minute'] as int,
          offsetMin: m['offset_min'] as int,
          beforeMin: [for (final b in (m['before_min'] as List)) b as int],
          nowDate: m['now_date'] as String,
          nowMin: m['now_min'] as int,
        );
        final want = [
          for (final x in (m['instants'] as List)) {'at': (x as Map)['at'], 'before_min': x['before_min']},
        ];
        expect([for (final x in got) {'at': _fmt(x.at), 'before_min': x.beforeMin}], want);
      });
    }
  });

  group('normalize_group (task_reminders.json)', () {
    for (final g in (doc['groups'] as List)) {
      final m = Map<String, dynamic>.from(g as Map);
      test(m['name'] as String, () => expect(normalizeGroup(m['group'] as String?), m['normalized']));
    }
  });

  group('sanitizeBefore', () {
    test('الصالح فقط، بلا تكرار، الأكبر خمسة، تصاعدياً', () {
      expect(sanitizeBefore([0, -5, 50000, 60, 60, 120, 240, 480, 960, 1440]), [120, 240, 480, 960, 1440]);
    });
    test('الحدّان 1 و43200 صالحان', () {
      expect(sanitizeBefore([43200, 1, 43201, 0]), [1, 43200]);
    });
    test('فارغ', () => expect(sanitizeBefore(const []), isEmpty));
  });

  group('planTaskReminders: ما تحتاجه مهمة مفتوحة', () {
    final now = DateTime(2026, 12, 20, 10);

    test('معرّف الإشعار <id>:r<before>', () {
      expect(taskNotifId('abc', 0), 'abc:r0');
      expect(taskNotifId('abc', 60), 'abc:r60');
    });

    test('وقت محدد مع «قبل»: إشعاران بمعرّفيهما', () {
      final t = _task(at: DateTime(2026, 12, 21, 15), before: [10]);
      final plan = planTaskReminders(t, prayerMinute: null, now: now);
      expect([for (final p in plan) p.id], ['t1:r10', 't1:r0']);
      expect([for (final p in plan) _fmt(p.at)], ['2026-12-21T14:50', '2026-12-21T15:00']);
    });

    test('بعد صلاة بإزاحة سالبة', () {
      final t = _task(prayer: PrayerName.fajr, offset: -30, date: '2026-12-21', before: [10]);
      final plan = planTaskReminders(t, prayerMinute: 300, now: now);
      expect([for (final p in plan) _fmt(p.at)], ['2026-12-21T04:20', '2026-12-21T04:30']);
    });

    test('بعد صلاة ومواقيتها مجهولة: لا إشعارات (لا تخمين)', () {
      final t = _task(prayer: PrayerName.dhuhr, date: '2026-12-21');
      expect(planTaskReminders(t, prayerMinute: null, now: now), isEmpty);
    });

    test('تاريخ فقط: 09:00 قبله بيوم وساعة', () {
      final t = _task(date: '2026-12-28', before: [1440, 60]);
      final plan = planTaskReminders(t, prayerMinute: null, now: now);
      expect([for (final p in plan) '${p.id} ${_fmt(p.at)}'], ['t1:r1440 2026-12-27T09:00', 't1:r60 2026-12-28T08:00', 't1:r0 2026-12-28T09:00']);
    });

    test('المنجزة والمؤرشفة والمحذوفة والتي بلا موعد: لا شيء', () {
      final at = DateTime(2026, 12, 21, 15);
      expect(planTaskReminders(_task(at: at, status: IdeaStatus.done), prayerMinute: null, now: now), isEmpty);
      expect(planTaskReminders(_task(at: at, status: IdeaStatus.archived), prayerMinute: null, now: now), isEmpty);
      expect(planTaskReminders(_task(at: at, deleted: DateTime(2026, 12, 20)), prayerMinute: null, now: now), isEmpty);
      expect(planTaskReminders(_task(), prayerMinute: null, now: now), isEmpty);
    });

    test('ما مضى لا يُجدول', () {
      final t = _task(at: DateTime(2026, 12, 20, 9), before: [60]);
      expect(planTaskReminders(t, prayerMinute: null, now: now), isEmpty);
    });

    test('نوع الموعد: الوقت المحدد يسبق الصلاة والتاريخ', () {
      expect(momentKindOf(_task(at: DateTime(2026, 12, 21, 15), prayer: PrayerName.asr, date: '2026-12-21')), kMomentAt);
      expect(momentKindOf(_task(prayer: PrayerName.asr, date: '2026-12-21')), kMomentPrayer);
      expect(momentKindOf(_task(date: '2026-12-21')), kMomentDate);
      expect(momentKindOf(_task()), isNull);
    });

    test('clockMinute', () {
      expect(clockMinute('12:07'), 727);
      expect(clockMinute('05:10'), 310);
      expect(clockMinute('24:00'), isNull);
      expect(clockMinute('x'), isNull);
    });
  });
}
