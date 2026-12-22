// OWNER: Member 5. The "when?" draft of a task, its patch, groups and batch creation (contracts/phase4_field.md section 8).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/ideas/task_groups.dart';
import 'package:yawmi/features/ideas/task_moment.dart';
import 'package:yawmi/features/ideas/task_strings.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

Idea _task(String title, {String? group}) =>
    Idea.create(title: title, kind: IdeaKind.task, status: IdeaStatus.active, groupName: group);

void main() {
  group('TaskDraft.toPatch', () {
    test('بدون: يمسح الموعد والتذكيرات ويبقي المجموعة', () {
      final p = const TaskDraft(group: '  مشتريات ').toPatch();
      expect(p['remind_at'], isNull);
      expect(p['remind_prayer'], isNull);
      expect(p['remind_date'], isNull);
      expect(p['remind_offset_min'], 0);
      expect(p['remind_before_min'], <int>[]);
      expect(p['group_name'], 'مشتريات');
    });

    test('بعد صلاة: الصلاة والإزاحة والتاريخ، بلا remind_at', () {
      final d = const TaskDraft(kind: TaskMomentKind.prayer, prayer: PrayerName.asr, offsetMin: -15, dateIso: '2026-12-21', before: [60, 10]);
      final p = d.toPatch();
      expect([p['remind_prayer'], p['remind_offset_min'], p['remind_date'], p['remind_at']], ['asr', -15, '2026-12-21', null]);
      expect(p['remind_before_min'], [10, 60]);
    });

    test('وقت محدد: remind_at بالتوقيت العالمي وتاريخه المحلي', () {
      final at = DateTime(2026, 12, 21, 15, 30);
      final p = TaskDraft(kind: TaskMomentKind.at, at: at).toPatch();
      expect(p['remind_at'], at.toUtc().toIso8601String());
      expect(p['remind_date'], '2026-12-21');
      expect(p['remind_prayer'], isNull);
    });

    test('تاريخ فقط', () {
      final p = const TaskDraft(kind: TaskMomentKind.date, dateIso: '2026-12-28', before: [1440]).toPatch();
      expect([p['remind_date'], p['remind_at'], p['remind_prayer']], ['2026-12-28', null, null]);
      expect(p['remind_before_min'], [1440]);
    });

    test('الاكتمال: التاريخ أو الوقت مطلوب', () {
      expect(const TaskDraft().isComplete, isTrue);
      expect(const TaskDraft(kind: TaskMomentKind.date).isComplete, isFalse);
      expect(const TaskDraft(kind: TaskMomentKind.prayer, dateIso: '2026-12-21').isComplete, isTrue);
      expect(const TaskDraft(kind: TaskMomentKind.at).isComplete, isFalse);
    });

    test('الحفظ في المهمة ثم القراءة منها يعيد المسودة نفسها', () {
      final d = const TaskDraft(kind: TaskMomentKind.prayer, prayer: PrayerName.maghrib, offsetMin: 20, dateIso: '2026-12-22', before: [10, 1440], group: 'بيت');
      final saved = Idea.fromJson(_task('x').copyWithJson(d.toPatch()).toJson());
      final back = TaskDraft.fromIdea(saved);
      expect([back.kind, back.prayer, back.offsetMin, back.dateIso, back.before, back.group],
          [TaskMomentKind.prayer, PrayerName.maghrib, 20, '2026-12-22', [10, 1440], 'بيت']);
    });

    test('العودة إلى «بدون» تعيد null', () {
      final withMoment = _task('x').copyWithJson(const TaskDraft(kind: TaskMomentKind.date, dateIso: '2026-12-28', before: [60]).toPatch());
      final cleared = withMoment.copyWithJson(const TaskDraft().toPatch());
      expect([cleared.remindDate, cleared.remindBeforeMin], [null, <int>[]]);
    });
  });

  group('toggleBefore: حتى خمسة تذكيرات', () {
    test('إضافة وإزالة', () {
      expect(toggleBefore([], 60), [60]);
      expect(toggleBefore([60], 10), [10, 60]);
      expect(toggleBefore([10, 60], 60), [10]);
    });
    test('السادس يُتجاهل', () {
      expect(toggleBefore([1, 2, 3, 4, 5], 6), [1, 2, 3, 4, 5]);
    });
  });

  group('المجموعات', () {
    test('بلا مجموعة أولاً ثم كل مجموعة بحسب أول مهمة، والترتيب داخلها محفوظ', () {
      final open = [_task('أ', group: 'سوق'), _task('ب'), _task('ج', group: 'بيت'), _task('د', group: ' سوق '), _task('هـ')];
      final g = groupTasks(open);
      expect([for (final x in g) x.name], [null, 'سوق', 'بيت']);
      expect([for (final t in g[0].tasks) t.title], ['ب', 'هـ']);
      expect([for (final t in g[1].tasks) t.title], ['أ', 'د']);
    });
    test('لا مهام: لا مجموعات', () => expect(groupTasks(const []), isEmpty));
    test('تأشير الرأس لا يؤشّر شيئاً: التجميع لا يغيّر حالة أي مهمة', () {
      final open = [_task('أ', group: 'سوق')];
      groupTasks(open);
      expect(open.single.status, IdeaStatus.active);
    });
  });

  group('أضف عدة مهام', () {
    test('سطر لكل مهمة والفارغ يُتجاهل', () {
      expect(parseBatchLines('خبز\n\n  حليب   طازج \r\nبيض\n   '), ['خبز', 'حليب طازج', 'بيض']);
    });
    test('الحد الأقصى 50', () {
      expect(parseBatchLines(List.generate(80, (i) => 'م$i').join('\n')).length, kBatchMaxTasks);
    });
    test('كلها بمجموعة واحدة وموعد واحد', () {
      final tasks = newTasksBatch('خبز\nحليب', const TaskDraft(kind: TaskMomentKind.date, dateIso: '2026-12-28', before: [60], group: 'سوق'));
      expect(tasks.length, 2);
      for (final t in tasks) {
        expect([t.kind, t.status, t.groupName, t.remindDate, t.remindBeforeMin], [IdeaKind.task, IdeaStatus.active, 'سوق', '2026-12-28', [60]]);
      }
      expect(tasks[0].id == tasks[1].id, isFalse);
    });
    test('نص فارغ: لا مهام', () => expect(newTasksBatch('  \n ', const TaskDraft()), isEmpty));
  });

  group('نصوص التذكير', () {
    test('تسميات «قبل»', () {
      expect(TaskStrings.beforeLabel(10), 'بعد 10 دقائق');
      expect(TaskStrings.beforeLabel(60), 'بعد ساعة');
      expect(TaskStrings.beforeLabel(120), 'بعد ساعتين');
      expect(TaskStrings.beforeLabel(1440), 'بعد يوم');
      expect(TaskStrings.beforeLabel(2880), 'بعد يومين');
      expect(TaskStrings.beforeLabel(10080), 'بعد أسبوع');
      expect([for (final m in kBeforePresets) TaskStrings.presetLabel(m)], ['10 د', 'ساعة', 'يوم', 'يومان', 'أسبوع']);
    });
  });
}
