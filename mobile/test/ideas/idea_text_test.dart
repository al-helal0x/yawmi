// OWNER: Member 5
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/ideas/idea_text.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

Idea idea(String t, {IdeaStatus s = IdeaStatus.inbox, bool pinned = false, int pr = 0, String? body, List<String> tags = const [], int day = 1}) =>
    Idea(id: t, userId: '', createdAt: DateTime.utc(2026, 1, day), updatedAt: DateTime.utc(2026, 1, day),
        title: t, status: s, pinned: pinned, priority: pr, body: body, tags: tags);

void main() {
  group('draftFromText', () {
    test('نص فارغ → null', () => expect(draftFromText('  \n '), isNull));
    test('سطر واحد → عنوان فقط', () {
      final d = draftFromText('كتاب عن العادات')!;
      expect(d.title, 'كتاب عن العادات');
      expect(d.body, isNull);
    });
    test('عدة أسطر → أول سطر عنوان والباقي تفاصيل', () {
      final d = draftFromText('فكرة\nالتفصيل الأول\nالثاني')!;
      expect(d.title, 'فكرة');
      expect(d.body, 'التفصيل الأول\nالثاني');
    });
    test('عنوان طويل يُقتطع ويبقى النص كاملاً في التفاصيل', () {
      final long = List.filled(30, 'كلمة').join(' ');
      final d = draftFromText(long)!;
      expect(d.title.length <= kMaxTitleLen + 1, isTrue);
      expect(d.body, long);
    });
  });

  group('draftFromShared', () {
    test('رابط فقط → عنوان المضيف و link_url', () {
      final d = draftFromShared('https://example.com/a/b?x=1')!;
      expect(d.title, 'example.com');
      expect(d.linkUrl, 'https://example.com/a/b?x=1');
    });
    test('نص + رابط', () {
      final d = draftFromShared('مقال رائع https://example.com/p')!;
      expect(d.title, 'مقال رائع');
      expect(d.linkUrl, 'https://example.com/p');
    });
    test('نص بلا رابط', () {
      final d = draftFromShared('ملاحظة')!;
      expect(d.title, 'ملاحظة');
      expect(d.linkUrl, isNull);
    });
  });

  group('filterIdeas', () {
    final all = [
      idea('أ', day: 1),
      idea('ب', pinned: true, day: 2),
      idea('ج', pr: 2, day: 3, tags: ['سفر']),
      idea('د', s: IdeaStatus.archived),
      idea('هـ', s: IdeaStatus.done, body: 'مشروع كبير'),
    ];
    test('الكل يخفي المؤرشف ويقدّم المثبّت ثم الأولوية', () {
      final r = filterIdeas(all).map((e) => e.title).toList();
      expect(r.first, 'ب');
      expect(r.contains('د'), isFalse);
      expect(r[1], 'ج');
    });
    test('تصفية بالحالة', () {
      expect(filterIdeas(all, status: IdeaStatus.archived).map((e) => e.title).toList(), ['د']);
    });
    test('بحث في العنوان والنص والوسوم', () {
      expect(filterIdeas(all, query: 'مشروع').map((e) => e.title).toList(), ['هـ']);
      expect(filterIdeas(all, query: 'سفر').map((e) => e.title).toList(), ['ج']);
    });
  });

  test('تحويل نوع الفكرة إلى مجال هدف', () {
    expect(goalDomainForIdeaKind(IdeaKind.book), GoalDomain.reading);
    expect(goalDomainForIdeaKind(IdeaKind.skill), GoalDomain.skill);
    expect(goalDomainForIdeaKind(IdeaKind.task), GoalDomain.other);
  });

  test('parseTags يزيل التكرار والفراغ ويقبل الفاصلة العربية', () {
    expect(parseTags('أ، ب, أ ,, ج'), ['أ', 'ب', 'ج']);
  });
}
