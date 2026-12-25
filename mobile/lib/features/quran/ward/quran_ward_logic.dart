// OWNER: Member 4. Pure logic of the daily ward (contracts/quran_ui.md §4): rows -> engine adapter, a list that
// stays put during the day, and the preparation of a new test row. No Flutter, no repos, NO Quran text.
import '../../../shared/models/models.dart';
import '../../../shared/quran_data.dart';
import '../../../shared/time_utils.dart';
import '../engine/quran_engine.dart';

/// "I could not go on" is stored as this number of errors.
const int kCouldNotContinue = 99;

/// The largest number of errors that can be typed (99 is reserved for [kCouldNotContinue]).
const int kMaxTypedErrors = 98;

const Set<String> kStartValues = {'direct', 'cued', 'none'};

// ---------------------------------------------------------------- the adapter

/// Live rows only.
List<QuranSegment> engineSegments(List<QuranSegmentRow> rows) => [
      for (final r in rows)
        if (r.deletedAt == null)
          QuranSegment(
            id: r.id,
            surah: r.surah,
            page: r.page,
            ayahFrom: r.ayahFrom,
            halves: r.halves,
            rating10: r.rating10,
            memorizedOn: r.memorizedOn,
            isNew: r.isNew,
          ),
    ];

/// Live rows that belong to a segment. `at` gets one format because the engine compares it as text.
List<QuranTest> engineTests(List<QuranTestRow> rows) {
  final out = <QuranTest>[];
  for (final r in rows) {
    final segmentId = r.segmentId;
    if (r.deletedAt != null || segmentId == null || segmentId.isEmpty) continue;
    out.add(QuranTest(
      id: r.id,
      segment: segmentId,
      testedOn: r.testedOn,
      at: r.at.toUtc().toIso8601String(),
      errors: r.errors,
      start: r.start,
      other: r.other,
    ));
  }
  return out;
}

// ---------------------------------------------------------------- the day

/// One segment of today's list.
class WardItem {
  const WardItem({required this.segment, this.todayTest});

  final QuranSegmentRow segment;

  /// The latest test recorded today for this segment, null when there is none.
  final QuranTestRow? todayTest;

  bool get done => todayTest != null;
}

/// Today's ward, ready to show.
class WardDay {
  const WardDay({
    required this.hasSegments,
    required this.assess,
    required this.near,
    required this.block,
    required this.prompts,
    required this.newAllowed,
    required this.newPausedReason,
  });

  final bool hasSegments;
  final bool assess;
  final List<WardItem> near;
  final List<WardItem> block;
  final List<WardItem> prompts;
  final bool newAllowed;
  final String? newPausedReason;

  bool get isListEmpty => near.isEmpty && block.isEmpty && prompts.isEmpty;
}

int doneCount(List<WardItem> items) => items.where((i) => i.done).length;

/// [settings] is `user_settings.quran` of an enabled feature; [today] is the local date 'YYYY-MM-DD'.
///
/// The lists and the mode come from the tests BEFORE today, so they do not change after each recording;
/// the state of new memorisation comes from ALL tests.
WardDay buildWardDay(List<QuranSegmentRow> segmentRows, List<QuranTestRow> testRows, Map<String, dynamic> settings, String today) {
  final segments = engineSegments(segmentRows);
  final tests = engineTests(testRows);
  final cfg = QuranSettings.fromJson(settings);

  final before = [
    for (final t in tests)
      if (t.testedOn.compareTo(today) < 0) t
  ];
  final list = planDay(segments, before, today, cfg);
  final live = planDay(segments, tests, today, cfg);

  final rowById = {
    for (final r in segmentRows)
      if (r.deletedAt == null) r.id: r
  };

  final todayBySegment = <String, QuranTestRow>{};
  for (final t in testRows) {
    final segmentId = t.segmentId;
    if (t.deletedAt != null || segmentId == null || t.testedOn != today) continue;
    final other = todayBySegment[segmentId];
    if (other == null || t.at.isAfter(other.at)) todayBySegment[segmentId] = t;
  }

  List<WardItem> items(List<String> ids) => [
        for (final id in ids)
          if (rowById[id] != null) WardItem(segment: rowById[id]!, todayTest: todayBySegment[id]),
      ];

  return WardDay(
    hasSegments: segments.isNotEmpty,
    assess: list.mode == 'assess',
    near: items(list.near),
    block: items(list.block),
    prompts: items(list.prompts),
    newAllowed: live.newAllowed,
    newPausedReason: live.newPausedReason,
  );
}

// ---------------------------------------------------------------- recording

/// The typed number of errors (0..98), or null. Accepts Arabic-Indic digits from an Arabic keyboard.
int? parseErrorCount(String text) {
  final buffer = StringBuffer();
  for (final rune in text.trim().runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.writeCharCode(0x30 + rune - 0x06F0);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  final digits = buffer.toString();
  if (!RegExp(r'^[0-9]+$').hasMatch(digits)) return null;
  final n = int.tryParse(digits);
  return n == null || n > kMaxTypedErrors ? null : n;
}

/// The ayah numbers of a segment, for choosing where the errors were.
List<int> segmentAyat(QuranSegmentRow s) => [for (var a = s.ayahFrom; a <= s.ayahTo; a++) a];

/// A new (append-only) test row. It carries [errors], [start] or both. The day is the LOCAL day of [now].
/// Ayahs outside the segment are dropped, and a test with no errors carries no error ayahs.
QuranTestRow buildTestRow({
  required QuranSegmentRow segment,
  required DateTime now,
  int? errors,
  String? start,
  bool other = false,
  Iterable<int> errorAyat = const [],
}) {
  if (errors == null && start == null) throw ArgumentError('a test needs errors or start');
  if (errors != null && (errors < 0 || errors > kCouldNotContinue)) throw ArgumentError.value(errors, 'errors');
  if (start != null && !kStartValues.contains(start)) throw ArgumentError.value(start, 'start');

  final ayat = errors == 0
      ? <int>[]
      : ({
          for (final a in errorAyat)
            if (a >= segment.ayahFrom && a <= segment.ayahTo) a
        }.toList()
        ..sort());

  final local = now.toLocal();
  return QuranTestRow.create(
    segmentId: segment.id,
    testedOn: toIsoDate(local),
    // milliseconds, the precision of the web client
    at: DateTime.fromMillisecondsSinceEpoch(now.millisecondsSinceEpoch, isUtc: true),
    errors: errors,
    start: start,
    other: other,
    errorAyat: ayat,
  );
}

/// The name of surah 1..114, or the number when it is unknown.
String surahName(int surah) => surah >= 1 && surah <= kSurahNames.length ? kSurahNames[surah - 1] : '$surah';
