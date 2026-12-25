// OWNER: Member 5. "محفوظي": settings merge, add preparation (split + skip existing), grouping (contracts/quran_ui.md 2, 3).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/library/quran_library_logic.dart';
import 'package:yawmi/features/quran/ranges/ranges.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/quran_data.dart';

QuranSegmentRow _seg(int surah, int from, int to, int page, {int rating10 = 70, DateTime? deleted, int halves = 2}) {
  final s = QuranSegmentRow.create(surah: surah, ayahFrom: from, ayahTo: to, page: page, halves: halves, rating10: rating10, memorizedOn: '2026-12-01');
  return deleted == null ? s : QuranSegmentRow.fromJson({...s.toJson(), 'deleted_at': deleted.toUtc().toIso8601String()});
}

AddPlan _add(int sf, int af, int st, int at, {List<QuranSegmentRow> existing = const [], int rating = 8, bool isNew = false}) => prepareAdd(
    rows: kQuranRows, existing: existing, surahFrom: sf, ayahFrom: af, surahTo: st, ayahTo: at, rating: rating, isNew: isNew, today: '2026-12-30');

void main() {
  group('التفعيل', () {
    test('إعداد التفعيل نسخة مستقلة فيها محاور الأيام', () {
      final a = quranEnableSettings();
      expect((a['focus'] as Map).keys.toSet(), {'1', '2', '3', '4', '5', '6', '7'});
      expect(a['focus']['6'], [5]);
      (a['focus']['6'] as List).add(99); // changing the copy must not change the constant
      expect(kQuranEnableSettings['focus']['6'], [5]);
      expect((quranEnableSettings()['focus'] as Map)['5'].length, 48); // surahs 67..114
    });
  });

  group('mergeQuranSettings: تُدمج ولا تمحو شيئاً', () {
    final stored = <String, dynamic>{
      'focus': {'6': [5]},
      'near_min': 8,
      'ordered_pct': 70,
      'rest_dow': [5],
      'future_key': 'x',
    };

    test('لا يمحو focus ولا المفاتيح الأخرى', () {
      final m = mergeQuranSettings(stored, nearMin: 10, farMin: 20, secPerPage: 90, restDow: [6, 5]);
      expect(m['focus'], {'6': [5]});
      expect([m['ordered_pct'], m['future_key']], [70, 'x']);
      expect([m['near_min'], m['far_min'], m['sec_per_page'], m['rest_dow']], [10, 20, 90, [5, 6]]);
    });

    test('الحدود: 0..120 و0..240 و30..600 وأيام 1..7', () {
      final m = mergeQuranSettings(null, nearMin: 500, farMin: -3, secPerPage: 10, restDow: [0, 3, 3, 9, 7]);
      expect([m['near_min'], m['far_min'], m['sec_per_page'], m['rest_dow']], [120, 0, 30, [3, 7]]);
      expect(mergeQuranSettings(null, secPerPage: 9999)['sec_per_page'], 600);
      expect(mergeQuranSettings(null, farMin: 9999)['far_min'], 240);
    });

    test('حقل بلا قيمة لا يُلمس، والأصل لا يتغير', () {
      final m = mergeQuranSettings(stored, farMin: 30);
      expect(m['near_min'], 8);
      expect(stored.containsKey('far_min'), isFalse);
      expect(mergeQuranSettings(null), isEmpty);
    });
  });

  group('prepareAdd', () {
    test('مدى عادي: مقطع لكل صفحة، التقييم ×10، تاريخ اليوم، حفظ جديد', () {
      final p = _add(4, 1, 4, 14, rating: 8, isNew: true);
      expect(p.status, AddStatus.ok);
      expect(p.skipped, 0);
      expect([for (final s in p.toAdd) [s.surah, s.page, s.ayahFrom, s.ayahTo]], [[4, 77, 1, 6], [4, 78, 7, 11], [4, 79, 12, 14]]);
      for (final s in p.toAdd) {
        expect([s.rating10, s.memorizedOn, s.isNew, s.halves], [80, '2026-12-30', true, 2]);
      }
    });

    test('النصف: halves = 1 عند نصف الصفحة أو أقل (مطابق لـ splitRange)', () {
      final p = _add(112, 1, 114, 6);
      expect([for (final s in p.toAdd) s.halves], [1, 1, 1]);
      final want = splitRange(kQuranRows, 112, 1, 114, 6)!;
      expect([for (final s in p.toAdd) s.page], [for (final s in want) s.page]);
    });

    test('مدى معكوس أو مجهول: رسالة (حالة) ولا إضافة', () {
      expect(_add(2, 10, 2, 9).status, AddStatus.invalidRange);
      expect(_add(2, 1, 2, 9999).status, AddStatus.invalidRange);
      expect(_add(115, 1, 115, 2).status, AddStatus.invalidRange);
      expect(_add(2, 10, 2, 9).toAdd, isEmpty);
    });

    test('تقييم خارج 0..10: لا إضافة', () {
      expect(_add(1, 1, 1, 7, rating: 11).status, AddStatus.invalidRating);
      expect(_add(1, 1, 1, 7, rating: -1).status, AddStatus.invalidRating);
      expect(_add(1, 1, 1, 7, rating: 0).toAdd.single.rating10, 0);
      expect(_add(1, 1, 1, 7, rating: 10).toAdd.single.rating10, 100);
    });

    test('المتقاطع مع مقطع حي يُتخطى ويُحسب، وغيره يُضاف', () {
      final existing = [_seg(4, 7, 9, 78)]; // overlaps the page-78 segment (ayahs 7-11)
      final p = _add(4, 1, 4, 14, existing: existing);
      expect(p.skipped, 1);
      expect([for (final s in p.toAdd) s.page], [77, 79]);
    });

    test('مقطع محذوف أو في صفحة/سورة أخرى لا يمنع', () {
      final existing = [
        _seg(4, 7, 11, 78, deleted: DateTime(2026, 12, 1)), // deleted
        _seg(5, 7, 11, 78), // other surah
        _seg(4, 7, 11, 80), // other page
      ];
      final p = _add(4, 7, 4, 11, existing: existing);
      expect(p.skipped, 0);
      expect(p.toAdd.length, 1);
    });

    test('تقاطع بآية واحدة مشتركة يُتخطى، ومتجاور بلا اشتراك لا يُتخطى', () {
      final p1 = _add(4, 11, 4, 11, existing: [_seg(4, 7, 11, 78)]);
      expect([p1.skipped, p1.toAdd.length], [1, 0]);
      final p2 = _add(4, 12, 4, 14, existing: [_seg(4, 7, 11, 78)]);
      expect([p2.skipped, p2.toAdd.length], [0, 1]);
    });

    test('إضافة المدى نفسه مرتين: الثانية كلها متخطاة', () {
      final first = _add(1, 1, 1, 7);
      final second = _add(1, 1, 1, 7, existing: first.toAdd);
      expect([second.toAdd.length, second.skipped], [0, 1]);
    });
  });

  group('تجميع القائمة بالسورة', () {
    test('بترتيب المصحف، وداخل السورة بالصفحة ثم الآية، والمحذوف مستبعد', () {
      final rows = [
        _seg(4, 7, 11, 78),
        _seg(2, 6, 16, 3),
        _seg(4, 1, 6, 77),
        _seg(2, 1, 5, 2),
        _seg(2, 17, 20, 4, deleted: DateTime(2026, 12, 1)),
      ];
      final g = groupBySurah(rows);
      expect([for (final x in g) x.surah], [2, 4]);
      expect([for (final x in g) x.name], ['البقرة', 'النساء']);
      expect([for (final s in g[0].segments) s.page], [2, 3]);
      expect([for (final s in g[1].segments) s.ayahFrom], [1, 7]);
    });

    test('قائمة فارغة', () => expect(groupBySurah(const []), isEmpty));
  });

  group('أرقام وعرض', () {
    test('ratingOutOfTen نصفاً لأعلى بالأعداد الصحيحة', () {
      expect([for (final r in [0, 4, 5, 14, 15, 70, 95, 100]) ratingOutOfTen(r)], [0, 0, 1, 1, 2, 7, 10, 10]);
    });

    test('parseWholeNumber: أرقام عربية وإنجليزية', () {
      expect(parseWholeNumber('12'), 12);
      expect(parseWholeNumber(' ١٢ '), 12);
      expect(parseWholeNumber('۴۵'), 45);
      expect(parseWholeNumber(''), isNull);
      expect(parseWholeNumber('1a'), isNull);
    });

    test('عدد آيات السورة من البيانات', () {
      expect(ayahCountOf(kQuranRows, 1), 7);
      expect(ayahCountOf(kQuranRows, 2), 286);
      expect(ayahCountOf(kQuranRows, 114), 6);
      expect(ayahCountOf(kQuranRows, 115), 0);
      expect(surahName(1), 'الفاتحة');
      expect(surahName(999), '999');
    });
  });
}
