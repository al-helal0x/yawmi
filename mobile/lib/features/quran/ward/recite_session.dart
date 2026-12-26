// OWNER: Member 4. The recitation session: one segment at a time (contracts/quran_reader.md §4). Pure Dart.
// It only decides what is shown next; it changes neither the engine nor the tables.
import '../../../shared/models/models.dart';
import 'quran_ward_logic.dart';

class ReciteItem {
  const ReciteItem(this.ward, {required this.prompt});
  final WardItem ward;

  /// Recall of a beginning: the position only, never the text.
  final bool prompt;

  String get id => ward.segment.id;
}

/// Today's ward in the order of quran_ui.md §4: near, block, prompts.
List<ReciteItem> dayItems(WardDay day) => [
      for (final i in day.near) ReciteItem(i, prompt: false),
      for (final i in day.block) ReciteItem(i, prompt: false),
      for (final i in day.prompts) ReciteItem(i, prompt: true),
    ];

/// `?surah=N`: the live segments of that surah only, in mushaf order.
List<ReciteItem> surahItems(List<QuranSegmentRow> segments, List<QuranTestRow> tests, int surah, String today) {
  final latest = <String, QuranTestRow>{};
  for (final t in tests) {
    final id = t.segmentId;
    if (t.deletedAt != null || id == null || t.testedOn != today) continue;
    final other = latest[id];
    if (other == null || t.at.isAfter(other.at)) latest[id] = t;
  }
  final rows = [
    for (final r in segments)
      if (r.deletedAt == null && r.surah == surah) r,
  ]..sort((a, b) => a.page != b.page ? a.page.compareTo(b.page) : a.ayahFrom.compareTo(b.ayahFrom));
  return [for (final r in rows) ReciteItem(WardItem(segment: r, todayTest: latest[r.id]), prompt: false)];
}

class ReciteSession {
  final List<({String testId, String segmentId})> _log = [];
  final List<String> _postponed = [];
  final Set<String> _recorded = {};
  String? _front;
  bool _redo = false;

  /// Grows with every "again", so that the cards start clean.
  int round = 0;

  bool isDone(ReciteItem i) => _recorded.contains(i.id) || (!_redo && i.ward.done);

  /// What is left: an undone item first, postponed ones last (in the order they were postponed).
  List<ReciteItem> queue(List<ReciteItem> items) {
    final left = [for (final i in items) if (!isDone(i)) i];
    final byId = {for (final i in left) i.id: i};
    final first = byId[_front];
    return [
      if (first != null) first,
      for (final i in left)
        if (i.id != _front && !_postponed.contains(i.id)) i,
      for (final id in _postponed)
        if (id != _front && byId[id] != null) byId[id]!,
    ];
  }

  void recorded({required String segmentId, required String testId}) {
    _log.add((testId: testId, segmentId: segmentId));
    _recorded.add(segmentId);
    _postponed.remove(segmentId);
    if (_front == segmentId) _front = null;
  }

  /// The row "تراجع" removes, null when nothing was recorded in this session.
  String? get lastTestId => _log.isEmpty ? null : _log.last.testId;

  void undone() {
    if (_log.isEmpty) return;
    final last = _log.removeLast();
    _recorded.remove(last.segmentId);
    _front = last.segmentId;
  }

  /// "أجّل": to the end of the session, nothing is written.
  void postpone(String segmentId) {
    _postponed
      ..remove(segmentId)
      ..add(segmentId);
    if (_front == segmentId) _front = null;
  }

  /// Recite everything again, including what already has a test today.
  void again() {
    _redo = true;
    round++;
    _recorded.clear();
    _postponed.clear();
    _front = null;
  }
}
