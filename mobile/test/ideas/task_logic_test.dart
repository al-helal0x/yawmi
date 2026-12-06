// OWNER: Member 5. Quick tasks: ordering, filtering and patches (contracts/phase3_routines.md §8).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/ideas/idea_text.dart';
import 'package:yawmi/features/ideas/task_logic.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

const today = '2026-11-16';

Idea task(String id, {int day = 1, IdeaStatus s = IdeaStatus.active, int pr = 0, String? due, IdeaKind kind = IdeaKind.task, bool deleted = false, int upd = 0}) => Idea(
    id: id, userId: '', createdAt: DateTime.utc(2026, 11, day), updatedAt: DateTime.utc(2026, 11, day, upd), deletedAt: deleted ? DateTime.utc(2026, 12) : null,
    title: 'مهمة $id', kind: kind, status: s, priority: pr, remindDate: due);

void main() {
  group('التصنيف', () {
    test('مهمة = kind task وغير محذوفة', () {
      expect(isTask(task('a')), isTrue);
      expect(isTask(task('a', kind: IdeaKind.other)), isFalse);
      expect(isTask(task('a', deleted: true)), isFalse);
    });
    test('مفتوحة: active (و inbox تُعدّ مفتوحة كي لا تختفي)، والمنجزة والمؤرشفة لا', () {
      expect(isOpenTask(task('a')), isTrue);
      expect(isOpenTask(task('a', s: IdeaStatus.inbox)), isTrue);
      expect(isOpenTask(task('a', s: IdeaStatus.done)), isFalse);
      expect(isOpenTask(task('a', s: IdeaStatus.archived)), isFalse);
      expect(isDoneTask(task('a', s: IdeaStatus.done)), isTrue);
      expect(isDoneTask(task('a')), isFalse);
    });
    test('مستعجلة = priority 3', () {
      expect(isUrgent(task('a', pr: 3)), isTrue);
      expect(isUrgent(task('a', pr: 2)), isFalse);
      expect(isUrgent(task('a')), isFalse);
    });
    test('المستحقة أو المتأخرة: remind_date <= اليوم', () {
      expect(isDueOrOverdue(task('a', due: today), today), isTrue);
      expect(isDueOrOverdue(task('a', due: '2026-11-10'), today), isTrue);
      expect(isDueOrOverdue(task('a', due: '2026-11-17'), today), isFalse);
      expect(isDueOrOverdue(task('a'), today), isFalse);
      expect(isOverdue(task('a', due: today), today), isFalse);
      expect(isOverdue(task('a', due: '2026-11-15'), today), isTrue);
    });
  });

  group('ترتيب المفتوحة: المستعجلة، ثم المستحقة/المتأخرة، ثم الأحدث', () {
    final all = [
      task('A', day: 1, pr: 3), // urgent, no due
      task('B', day: 2, pr: 3, due: today), // urgent + due
      task('C', day: 3, due: '2026-11-12'), // overdue
      task('D', day: 6, due: '2026-11-20'), // future due (not due yet)
      task('E', day: 5), // plain
      task('F', day: 4, due: today), // due today
    ];
    test('الترتيب الكامل', () {
      expect(openTasks(all, today).map((t) => t.id).toList(), ['B', 'A', 'F', 'C', 'D', 'E']);
    });
    test('لا يتأثر بترتيب المدخلات', () {
      expect(openTasks(all.reversed.toList(), today).map((t) => t.id).toList(), ['B', 'A', 'F', 'C', 'D', 'E']);
    });
    test('تستبعد المنجزة والمحذوفة وغير المهام', () {
      final r = openTasks([...all, task('X', s: IdeaStatus.done), task('Y', deleted: true), task('Z', kind: IdeaKind.book)], today);
      expect(r.length, 6);
    });
    test('التعادل التام يُحسم بالمعرّف (حتمي)', () {
      final r = openTasks([task('b', day: 1), task('a', day: 1)], today);
      expect(r.map((t) => t.id).toList(), ['a', 'b']);
    });
    test('قائمة فارغة', () => expect(openTasks(const [], today), isEmpty));
  });

  group('المنجزة وقائمة اليوم', () {
    test('المنجزة: الأحدث إنجازاً أولاً', () {
      final r = doneTasks([task('a', s: IdeaStatus.done, day: 1), task('b', s: IdeaStatus.done, day: 3), task('c', s: IdeaStatus.done, day: 2), task('open')]);
      expect(r.map((t) => t.id).toList(), ['b', 'c', 'a']);
    });
    test('todayTasks: نفس الترتيب بحدّ أقصى', () {
      final all = [for (var i = 1; i <= 8; i++) task('t$i', day: i)];
      expect(todayTasks(all, today).length, 5);
      expect(todayTasks(all, today).first.id, 't8');
      expect(todayTasks(all, today, limit: 20).length, 8);
    });
  });

  group('إخفاء المهام من الأفكار', () {
    final ideas = [task('t1'), task('t2', s: IdeaStatus.done), task('i1', kind: IdeaKind.other, s: IdeaStatus.inbox)];
    test('افتراضياً تُخفى كل المهام', () {
      expect(filterIdeas(ideas).map((i) => i.id).toList(), ['i1']);
      expect(filterIdeas(ideas, status: IdeaStatus.done), isEmpty);
      expect(filterIdeas(ideas, status: IdeaStatus.active), isEmpty);
    });
    test('includeTasks يعرضها بحسب الحالة', () {
      expect(filterIdeas(ideas, includeTasks: true).length, 3); // "all" = everything not archived
      expect(filterIdeas(ideas, status: IdeaStatus.done, includeTasks: true).map((i) => i.id).toList(), ['t2']);
      expect(filterIdeas(ideas, status: IdeaStatus.active, includeTasks: true).map((i) => i.id).toList(), ['t1']);
    });
  });

  group('الإضافة السريعة: عنوان فقط', () {
    test('مهمة مفتوحة بأولوية 0 وبلا موعد', () {
      final t = newTask('  اشتر   الخبز \n ')!;
      expect(t.title, 'اشتر الخبز');
      expect(t.kind, IdeaKind.task);
      expect(t.status, IdeaStatus.active);
      expect(t.priority, 0);
      expect(t.source, IdeaSource.typed);
      expect(t.remindDate, isNull);
      expect(t.deletedAt, isNull);
    });
    test('عنوان فارغ → null', () {
      expect(newTask('   '), isNull);
      expect(newTask(''), isNull);
    });
    test('موعد اختياري', () => expect(newTask('س', remindDate: '2026-11-20')!.remindDate, '2026-11-20'));
    test('الحالة الأولية: المهمة active وغيرها inbox', () {
      expect(initialStatusFor(IdeaKind.task), IdeaStatus.active);
      expect(initialStatusFor(IdeaKind.book), IdeaStatus.inbox);
      expect(initialStatusFor(IdeaKind.other), IdeaStatus.inbox);
    });
  });

  group('التعديلات (patch) عبر copyWithJson', () {
    test('التشيك يقلب done و active', () {
      final open = task('a');
      final ticked = open.copyWithJson(toggleDonePatch(open));
      expect(ticked.status, IdeaStatus.done);
      final back = ticked.copyWithJson(toggleDonePatch(ticked));
      expect(back.status, IdeaStatus.active);
      expect(task('a', s: IdeaStatus.inbox).copyWithJson(toggleDonePatch(task('a', s: IdeaStatus.inbox))).status, IdeaStatus.done);
    });
    test('الاستعجال يقلب الأولوية 3 و0', () {
      final t = task('a');
      final urgent = t.copyWithJson(toggleUrgentPatch(t));
      expect(urgent.priority, 3);
      expect(isUrgent(urgent), isTrue);
      expect(urgent.copyWithJson(toggleUrgentPatch(urgent)).priority, 0);
    });
    test('تحديد الموعد وإزالته (الإزالة تفك ربط الصلاة)', () {
      final withPrayer = Idea.create(title: 'x', kind: IdeaKind.task, status: IdeaStatus.active, remindDate: '2026-11-20', remindPrayer: PrayerName.fajr, remindOffsetMin: 15);
      final moved = withPrayer.copyWithJson(setDuePatch('2026-11-25'));
      expect(moved.remindDate, '2026-11-25');
      expect(moved.remindPrayer, PrayerName.fajr); // moving the date keeps the prayer anchor
      final cleared = withPrayer.copyWithJson(setDuePatch(null));
      expect(cleared.remindDate, isNull);
      expect(cleared.remindPrayer, isNull);
      expect(cleared.remindOffsetMin, 0);
    });
  });

  group('dueLabel', () {
    test('اليوم وغداً والمتأخرة والتاريخ', () {
      expect(dueLabel('2026-11-16', today), 'اليوم');
      expect(dueLabel('2026-11-17', today), 'غداً');
      expect(dueLabel('2026-11-15', today), 'متأخرة يوماً');
      expect(dueLabel('2026-11-10', today), 'متأخرة 6 أيام');
      expect(dueLabel('2026-12-01', today), '2026-12-01');
      expect(dueLabel('غلط', today), 'غلط');
    });
    test('todayIsoOf', () => expect(todayIsoOf(DateTime(2026, 3, 5)), '2026-03-05'));
  });
}
