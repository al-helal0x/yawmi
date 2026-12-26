// OWNER: Member 4. contracts/quran_reader.md §4: the order of a session. No Quran text.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/ward/quran_ward_logic.dart';
import 'package:yawmi/features/quran/ward/recite_session.dart';
import 'package:yawmi/shared/models/models.dart';

final _stamp = DateTime.utc(2026, 12, 1);

QuranSegmentRow _seg(String id, {int surah = 2, int page = 10}) => QuranSegmentRow(
    id: id, userId: '', createdAt: _stamp, updatedAt: _stamp, surah: surah, ayahFrom: 1, ayahTo: 5, page: page, rating10: 70, memorizedOn: '2026-12-01');

ReciteItem _item(String id) => ReciteItem(WardItem(segment: _seg(id)), prompt: false);

List<String> _ids(List<ReciteItem> items) => [for (final i in items) i.id];

void main() {
  final items = [_item('a'), _item('b'), _item('c')];

  test('postpone moves to the end and keeps the order of postponing', () {
    final s = ReciteSession()..postpone('a');
    expect(_ids(s.queue(items)), ['b', 'c', 'a']);
    s.postpone('b');
    expect(_ids(s.queue(items)), ['c', 'a', 'b']);
  });

  test('undo removes the last test and brings its segment to the front', () {
    final s = ReciteSession()
      ..recorded(segmentId: 'a', testId: 't1')
      ..recorded(segmentId: 'b', testId: 't2');
    expect(_ids(s.queue(items)), ['c']);
    expect(s.lastTestId, 't2');
    s.undone();
    expect(_ids(s.queue(items)), ['b', 'c']);
    expect(s.lastTestId, 't1');
  });

  test('again brings everything back', () {
    final s = ReciteSession()..recorded(segmentId: 'a', testId: 't1');
    s.again();
    expect(_ids(s.queue(items)), ['a', 'b', 'c']);
  });

  test('a surah session holds the segments of that surah only, in mushaf order', () {
    final got = surahItems([_seg('p3', page: 3), _seg('other', surah: 3), _seg('p2', page: 2)], const [], 2, '2026-12-26');
    expect(_ids(got), ['p2', 'p3']);
  });
}
