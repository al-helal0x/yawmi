// OWNER: Member 5. A fixed-time task writes remind_at AND remind_date (local date of that time) so it enters the
// "due today" sort, the reference at the reminder moment is remind_at, and saving from the detail page keeps remind_date.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/ideas/task_logic.dart';
import 'package:yawmi/features/ideas/task_moment.dart';
import 'package:yawmi/features/ideas/task_reminders.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

Idea _task() => Idea.create(title: 'مهمة', kind: IdeaKind.task, status: IdeaStatus.active);

void main() {
  group('مهمة «وقت محدد»: remind_at مع remind_date', () {
    final at = DateTime(2026, 12, 28, 23, 30);

    test('الحفظ من نموذج المهام يكتب العمودين، وتاريخ remind_date هو التاريخ المحلي', () {
      final t = _task().copyWithJson(TaskDraft(kind: TaskMomentKind.at, at: at).toPatch());
      expect(t.remindAt, isNotNull);
      expect(t.remindAt!.toLocal(), at);
      expect(t.remindDate, '2026-12-28');
    });

    test('تدخل فرز «مستحقة اليوم» في يومها وبعده', () {
      final t = _task().copyWithJson(TaskDraft(kind: TaskMomentKind.at, at: at).toPatch());
      expect(isDueOrOverdue(t, '2026-12-27'), isFalse);
      expect(isDueOrOverdue(t, '2026-12-28'), isTrue);
      expect(isOverdue(t, '2026-12-28'), isFalse);
      expect(isOverdue(t, '2026-12-29'), isTrue);
    });

    test('المرجع في لحظة التذكير remind_at حتى لو اختلف remind_date', () {
      final t = _task().copyWithJson({
        ...TaskDraft(kind: TaskMomentKind.at, at: at, before: [60]).toPatch(),
        'remind_date': '2026-12-01', // a stale/other date must not move the reminder
      });
      expect(momentKindOf(t), kMomentAt);
      final plan = planTaskReminders(t, prayerMinute: null, now: DateTime(2026, 12, 20));
      expect([for (final p in plan) p.id], [taskNotifId(t.id, 60), taskNotifId(t.id, 0)]);
      expect(plan.last.at, at);
      expect(plan.first.at, DateTime(2026, 12, 28, 22, 30));
    });

    test('dueDateAfterRemindAt: تاريخ الوقت المحلي، والمسح يُبقي التاريخ', () {
      expect(dueDateAfterRemindAt(at, null), '2026-12-28');
      expect(dueDateAfterRemindAt(at, '2026-12-01'), '2026-12-28');
      expect(dueDateAfterRemindAt(at.toUtc(), null), '2026-12-28'); // same instant in UTC
      expect(dueDateAfterRemindAt(null, '2026-12-01'), '2026-12-01');
      expect(dueDateAfterRemindAt(null, null), isNull);
    });
  });

  group('الحفظ من صفحة التفاصيل لا يمسح remind_date المضبوط من شاشة المهام', () {
    test('مهمة بتاريخ فقط: يبقى', () {
      expect(remindDateOnSave(isTaskKind: true, hasPrayer: false, current: '2026-12-28'), '2026-12-28');
    });
    test('مهمة بصلاة: يبقى', () {
      expect(remindDateOnSave(isTaskKind: true, hasPrayer: true, current: '2026-12-28'), '2026-12-28');
    });
    test('مهمة بلا تاريخ: null', () {
      expect(remindDateOnSave(isTaskKind: true, hasPrayer: false, current: null), isNull);
    });
    test('غير المهمة: التاريخ مع الصلاة فقط (السلوك القديم)', () {
      expect(remindDateOnSave(isTaskKind: false, hasPrayer: true, current: '2026-12-28'), '2026-12-28');
      expect(remindDateOnSave(isTaskKind: false, hasPrayer: false, current: '2026-12-28'), isNull);
    });
    test('دورة كاملة: ضبط من شاشة المهام ثم حفظ كما تفعل صفحة التفاصيل', () {
      final fromTasks = _task().copyWithJson(const TaskDraft(kind: TaskMomentKind.date, dateIso: '2026-12-30', before: [60], group: 'بيت').toPatch());
      final saved = fromTasks.copyWithJson({
        'title': 'عنوان معدّل',
        'remind_date': remindDateOnSave(isTaskKind: true, hasPrayer: fromTasks.remindPrayer != null, current: fromTasks.remindDate),
      });
      expect(saved.remindDate, '2026-12-30');
      expect(saved.remindBeforeMin, [60]);
      expect(saved.groupName, 'بيت');
    });
  });
}
