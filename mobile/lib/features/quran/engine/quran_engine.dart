// OWNER: Member 4. Quran memorisation engine (contracts/quran_memory.md). Pure Dart, integers only, NO Quran text.
// Port of tools/quran_reference.py: initial_s10, retrievability, grade_errors, next_s10, segment_state, plan_day.
// The test log is append-only and the strength of a segment is always replayed from it (never stored).

/// Stability bounds, in tenths of a day.
const int kS10Min = 10;
const int kS10Max = 1800;

/// Days between 0001-01-01 (ordinal 1) and 1970-01-01: the Python `date.toordinal()` of the epoch is 719163.
const int _epochOrdinal = 719163;

/// How a recitation went.
enum QuranGrade { fluent, minor, struggled, forgot }

/// The settings of the plan (`user_settings.quran`); every key is optional and falls back to the contract default.
class QuranSettings {
  const QuranSettings({
    this.secPerPage = 120,
    this.nearMin = 8,
    this.farMin = 12,
    this.orderedPct = 70,
    this.prompts = 3,
    this.errorsMinorMax = 2,
    this.errorsStruggleMax = 5,
    this.restDow = const [5],
    this.focus = const {},
    this.gapDays = 14,
    this.assessDays = 3,
    this.assessPrompts = 8,
    this.weakBelow = 800,
    this.pauseFactor = 3,
    this.newPasses = 3,
    this.weekDays = 6,
  });

  final int secPerPage;
  final int nearMin;
  final int farMin;
  final int orderedPct;
  final int prompts;
  final int errorsMinorMax;
  final int errorsStruggleMax;

  /// ISO weekdays (1 = Monday .. 7 = Sunday) of the rest day.
  final List<int> restDow;

  /// ISO weekday (as text) -> surahs the block starts from on that day.
  final Map<String, List<int>> focus;
  final int gapDays;
  final int assessDays;
  final int assessPrompts;
  final int weakBelow;
  final int pauseFactor;
  final int newPasses;
  final int weekDays;

  static int _int(Object? v, int fallback) => v is num ? v.toInt() : fallback;

  /// [json] = the stored settings (null or `{}` = all defaults); unknown keys are ignored.
  factory QuranSettings.fromJson(Map<String, dynamic>? json) {
    final j = json ?? const <String, dynamic>{};
    final rest = j['rest_dow'];
    final focus = j['focus'];
    return QuranSettings(
      secPerPage: _int(j['sec_per_page'], 120),
      nearMin: _int(j['near_min'], 8),
      farMin: _int(j['far_min'], 12),
      orderedPct: _int(j['ordered_pct'], 70),
      prompts: _int(j['prompts'], 3),
      errorsMinorMax: _int(j['errors_minor_max'], 2),
      errorsStruggleMax: _int(j['errors_struggle_max'], 5),
      restDow: rest is List ? [for (final d in rest) if (d is num) d.toInt()] : const [5],
      focus: focus is Map
          ? {
              for (final e in focus.entries)
                e.key.toString(): [for (final s in (e.value is List ? e.value as List : const [])) if (s is num) s.toInt()]
            }
          : const {},
      gapDays: _int(j['gap_days'], 14),
      assessDays: _int(j['assess_days'], 3),
      assessPrompts: _int(j['assess_prompts'], 8),
      weakBelow: _int(j['weak_below'], 800),
      pauseFactor: _int(j['pause_factor'], 3),
      newPasses: _int(j['new_passes'], 3),
      weekDays: _int(j['week_days'], 6),
    );
  }

  Map<String, dynamic> toJson() => {
        'sec_per_page': secPerPage,
        'near_min': nearMin,
        'far_min': farMin,
        'ordered_pct': orderedPct,
        'prompts': prompts,
        'errors_minor_max': errorsMinorMax,
        'errors_struggle_max': errorsStruggleMax,
        'rest_dow': restDow,
        'focus': focus,
        'gap_days': gapDays,
        'assess_days': assessDays,
        'assess_prompts': assessPrompts,
        'weak_below': weakBelow,
        'pause_factor': pauseFactor,
        'new_passes': newPasses,
        'week_days': weekDays,
      };
}

/// One memorised piece: inside ONE page and ONE surah (`halves` 1 = half a page, 2 = a page).
class QuranSegment {
  const QuranSegment({
    required this.id,
    required this.surah,
    required this.page,
    required this.ayahFrom,
    required this.halves,
    required this.rating10,
    required this.memorizedOn,
    this.isNew = false,
  });

  final String id;
  final int surah;
  final int page;
  final int ayahFrom;
  final int halves;

  /// The first self-rating times 10 (0..100).
  final int rating10;

  /// 'YYYY-MM-DD' (local date).
  final String memorizedOn;
  final bool isNew;

  static QuranSegment fromJson(Map<String, dynamic> j) => QuranSegment(
        id: j['id'] as String,
        surah: (j['surah'] as num).toInt(),
        page: (j['page'] as num).toInt(),
        ayahFrom: (j['ayah_from'] as num).toInt(),
        halves: (j['halves'] as num).toInt(),
        rating10: (j['rating10'] as num).toInt(),
        memorizedOn: j['memorized_on'] as String,
        isNew: j['is_new'] == true,
      );
}

/// One test of one segment. [errors] and [start] are both optional; a test carries at least one of them.
class QuranTest {
  const QuranTest({required this.id, required this.segment, required this.testedOn, required this.at, this.errors, this.start, this.other = false});

  final String id;

  /// The `id` of the segment.
  final String segment;

  /// 'YYYY-MM-DD' (local date).
  final String testedOn;

  /// ISO timestamp: orders the tests of one day.
  final String at;
  final int? errors;

  /// `direct` | `cued` | `none` (how the beginning came back), or null.
  final String? start;

  /// Someone else listened (the positive growth is multiplied by 1.2).
  final bool other;

  static QuranTest fromJson(Map<String, dynamic> j) => QuranTest(
        id: j['id'] as String,
        segment: j['segment'] as String,
        testedOn: j['tested_on'] as String,
        at: j['at'] as String,
        errors: (j['errors'] as num?)?.toInt(),
        start: j['start'] as String?,
        other: j['other'] == true,
      );
}

/// The replayed strength of a segment on a day.
class SegmentState {
  const SegmentState({
    required this.s10Cont,
    required this.s10Start,
    required this.rCont,
    required this.rStart,
    required this.passDays,
    required this.failing,
    required this.retryCont,
    required this.retryStart,
  });

  /// Stability (tenths of a day) of the two independent indicators: continuation and recalling the beginning.
  final int s10Cont;
  final int s10Start;

  /// Estimated recall in permille.
  final int rCont;
  final int rStart;

  /// Distinct days with a fluent / minor-errors continuation test.
  final int passDays;

  /// The last continuation test was a stumble or a lapse.
  final bool failing;

  /// The last result of the indicator was a stumble / lapse on an EARLIER day: due again whatever the estimate.
  final bool retryCont;
  final bool retryStart;

  int get r => rCont < rStart ? rCont : rStart;

  Map<String, dynamic> toJson() => {
        's10_cont': s10Cont,
        's10_start': s10Start,
        'r_cont': rCont,
        'r_start': rStart,
        'r': r,
        'pass_days': passDays,
        'failing': failing,
        'retry_cont': retryCont,
        'retry_start': retryStart,
      };
}

/// The plan of a day: ids of segments only.
class QuranDayPlan {
  const QuranDayPlan({required this.mode, required this.near, required this.block, required this.prompts, required this.newAllowed, this.newPausedReason});

  /// `normal` or `assess`.
  final String mode;
  final List<String> near;
  final List<String> block;
  final List<String> prompts;
  final bool newAllowed;

  /// `assess` | `rest_day` | `stabilize_new` | `consolidate`, null when new memorisation is allowed.
  final String? newPausedReason;

  Map<String, dynamic> toJson() => {'mode': mode, 'near': near, 'block': block, 'prompts': prompts, 'new_allowed': newAllowed, 'new_paused_reason': newPausedReason};
}

// ---------------------------------------------------------------- dates (UTC, exact)

DateTime _utcDate(String iso) => DateTime.utc(int.parse(iso.substring(0, 4)), int.parse(iso.substring(5, 7)), int.parse(iso.substring(8, 10)));

int _epochDay(String iso) => _utcDate(iso).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

/// Whole days from [a] to [b] ('YYYY-MM-DD').
int _days(String a, String b) => _epochDay(b) - _epochDay(a);

/// Python's `date.toordinal()`: days since 1970-01-01 plus 719163.
int _ordinal(String iso) => _epochDay(iso) + _epochOrdinal;

/// ISO weekday: 1 = Monday .. 7 = Sunday.
int _isoWeekday(String iso) => _utcDate(iso).weekday;

// ---------------------------------------------------------------- the rules

/// floor((2n + d) / (2d)), n >= 0, d > 0.
int _halfUp(int n, int d) => (2 * n + d) ~/ (2 * d);

/// The starting stability (tenths of a day) from the first rating times 10.
int initialS10(int rating10) {
  if (rating10 < 55) return 30;
  if (rating10 < 70) return 60;
  if (rating10 < 75) return 100;
  if (rating10 < 80) return 140;
  if (rating10 < 85) return 210;
  if (rating10 < 90) return 300;
  return 450;
}

/// Estimated recall in permille after [t] days (a negative [t] counts as 0).
int retrievability(int s10, int t) => _halfUp(9000 * s10, 9 * s10 + 10 * (t < 0 ? 0 : t));

/// The errors of a test converted to a full page (`errors * 2 // halves`), then graded.
QuranGrade gradeErrors(int errors, int halves, QuranSettings cfg) {
  final e = errors * 2 ~/ halves;
  if (e == 0) return QuranGrade.fluent;
  if (e <= cfg.errorsMinorMax) return QuranGrade.minor;
  if (e <= cfg.errorsStruggleMax) return QuranGrade.struggled;
  return QuranGrade.forgot;
}

QuranGrade? _startGrade(String? start) {
  switch (start) {
    case 'direct':
      return QuranGrade.fluent;
    case 'cued':
      return QuranGrade.struggled;
    case 'none':
      return QuranGrade.forgot;
  }
  return null;
}

/// The next stability after a result with estimated recall [r] (permille). [other] = someone else listened.
int nextS10(int s10, QuranGrade grade, int r, {bool other = false}) {
  int inc;
  switch (grade) {
    case QuranGrade.fluent:
      inc = 10 * (1000 - r);
      if (inc > 1500) inc = 1500;
      break;
    case QuranGrade.minor:
      inc = 4 * (1000 - r);
      if (inc > 500) inc = 500;
      break;
    case QuranGrade.struggled:
      inc = 0;
      break;
    case QuranGrade.forgot:
      inc = -600;
      break;
  }
  if (other && inc > 0) inc = _halfUp(inc * 12, 10);
  final v = _halfUp(s10 * (1000 + inc), 1000);
  return v < kS10Min ? kS10Min : (v > kS10Max ? kS10Max : v);
}

/// Replays the append-only log of [segment] up to [today] (later tests are ignored).
SegmentState segmentState(QuranSegment segment, List<QuranTest> tests, String today, QuranSettings cfg) {
  var sC = initialS10(segment.rating10);
  var sS = sC;
  var lastC = segment.memorizedOn;
  var lastS = segment.memorizedOn;
  String? retryC;
  String? retryS;
  final passed = <String>{};
  var failing = false;

  final mine = [for (final x in tests) if (x.segment == segment.id && x.testedOn.compareTo(today) <= 0) x]..sort((a, b) {
      final d = a.testedOn.compareTo(b.testedOn);
      if (d != 0) return d;
      final t = a.at.compareTo(b.at);
      return t != 0 ? t : a.id.compareTo(b.id);
    });

  for (final x in mine) {
    final errors = x.errors;
    if (errors != null) {
      final g = gradeErrors(errors, segment.halves, cfg);
      failing = g == QuranGrade.struggled || g == QuranGrade.forgot;
      if (!failing) passed.add(x.testedOn);
      final r = retrievability(sC, _days(lastC, x.testedOn));
      sC = nextS10(sC, g, r, other: x.other);
      lastC = x.testedOn;
      retryC = failing ? x.testedOn : null;
    }
    final sg = _startGrade(x.start);
    if (sg != null) {
      final r = retrievability(sS, _days(lastS, x.testedOn));
      sS = nextS10(sS, sg, r, other: x.other);
      lastS = x.testedOn;
      retryS = (sg == QuranGrade.struggled || sg == QuranGrade.forgot) ? x.testedOn : null;
    }
  }

  return SegmentState(
    s10Cont: sC,
    s10Start: sS,
    rCont: retrievability(sC, _days(lastC, today)),
    rStart: retrievability(sS, _days(lastS, today)),
    passDays: passed.length,
    failing: failing,
    retryCont: retryC != null && retryC.compareTo(today) < 0,
    retryStart: retryS != null && retryS.compareTo(today) < 0,
  );
}

/// True while the person is back from a long break: the last [QuranSettings.assessDays] test days of a new run.
bool _assessing(List<QuranTest> tests, String today, QuranSettings cfg) {
  final seen = {for (final x in tests) if (x.testedOn.compareTo(today) < 0) x.testedOn}.toList()..sort();
  if (seen.isEmpty) return false;
  if (_days(seen.last, today) >= cfg.gapDays) return true;
  for (var i = seen.length - 1; i > 0; i--) {
    if (_days(seen[i - 1], seen[i]) >= cfg.gapDays) return seen.length - i < cfg.assessDays;
  }
  return false;
}

/// A stable sort (Dart's `List.sort` is not stable): ties keep their input order.
List<T> _stableSorted<T>(Iterable<T> items, int Function(T a, T b) compare) {
  final indexed = [for (var i = 0; i < items.length; i++) (i, items.elementAt(i))];
  indexed.sort((a, b) {
    final c = compare(a.$2, b.$2);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final x in indexed) x.$2];
}

/// The plan of [today] ('YYYY-MM-DD'). Recompute it after every recorded test.
QuranDayPlan planDay(List<QuranSegment> segments, List<QuranTest> tests, String today, [QuranSettings? settings]) {
  final cfg = settings ?? const QuranSettings();
  final dow = _isoWeekday(today);
  final segs = _stableSorted(segments, (a, b) {
    final p = a.page.compareTo(b.page);
    if (p != 0) return p;
    final y = a.ayahFrom.compareTo(b.ayahFrom);
    return y != 0 ? y : a.id.compareTo(b.id);
  });
  final st = {for (final g in segs) g.id: segmentState(g, tests, today, cfg)};
  final assess = _assessing(tests, today, cfg);
  int cap(int minutes) => minutes * 120 ~/ cfg.secPerPage; // in half pages
  final isRest = cfg.restDow.contains(dow);

  bool isNear(QuranSegment g) {
    final age = _days(g.memorizedOn, today);
    if (!g.isNew || age < 0) return false;
    if (st[g.id]!.passDays < cfg.newPasses) return true; // however long the gap
    return isRest && age <= cfg.weekDays;
  }

  final near = _stableSorted([for (final g in segs) if (isNear(g)) g], (a, b) {
    final d = _ordinal(b.memorizedOn).compareTo(_ordinal(a.memorizedOn)); // newest first
    return d != 0 ? d : a.page.compareTo(b.page);
  });
  final picked = <QuranSegment>[];
  var used = 0;
  final nearCap = cap(cfg.nearMin);
  for (final g in near) {
    if (used + g.halves > nearCap) break;
    picked.add(g);
    used += g.halves;
  }
  final nearIds = {for (final g in picked) g.id};
  final far = [for (final g in segs) if (!nearIds.contains(g.id)) g];
  final farCap = cap(cfg.farMin);
  var budget = _halfUp(farCap * cfg.orderedPct, 100);
  if (assess) budget = budget ~/ 2;

  var block = <QuranSegment>[];
  if (far.isNotEmpty) {
    // the weakest first: a pending retry, then the lowest recall, then page and ayah
    int weakest(QuranSegment a, QuranSegment b) {
      final ra = st[a.id]!.retryCont ? 0 : 1;
      final rb = st[b.id]!.retryCont ? 0 : 1;
      if (ra != rb) return ra.compareTo(rb);
      final r = st[a.id]!.r.compareTo(st[b.id]!.r);
      if (r != 0) return r;
      final p = a.page.compareTo(b.page);
      return p != 0 ? p : a.ayahFrom.compareTo(b.ayahFrom);
    }

    final focus = cfg.focus['$dow'] ?? const <int>[];
    var pool = [for (final g in far) if (focus.contains(g.surah) && st[g.id]!.r < 950) g];
    if (pool.isEmpty || far.any((g) => st[g.id]!.retryCont || st[g.id]!.r < 600)) pool = far;
    var seed = pool.first;
    for (final g in pool) {
      if (weakest(g, seed) < 0) seed = g; // the FIRST of equals wins, like Python's min()
    }
    final i = far.indexOf(seed);
    var lo = i;
    var hi = i;
    var spent = seed.halves;
    while (true) {
      // forward first, then backward
      if (hi + 1 < far.length && far[hi + 1].page - far[hi].page <= 1 && spent + far[hi + 1].halves <= budget) {
        hi++;
        spent += far[hi].halves;
      } else if (lo > 0 && far[lo].page - far[lo - 1].page <= 1 && spent + far[lo - 1].halves <= budget) {
        lo--;
        spent += far[lo].halves;
      } else {
        break;
      }
    }
    block = far.sublist(lo, hi + 1);
  }

  final inBlock = {for (final g in block) g.id};
  final seedN = _ordinal(today);
  final rest = _stableSorted([for (final g in far) if (!inBlock.contains(g.id)) g], (a, b) {
    final ra = st[a.id]!.retryStart ? 0 : 1;
    final rb = st[b.id]!.retryStart ? 0 : 1;
    if (ra != rb) return ra.compareTo(rb);
    final ka = (seedN * 131 + a.page * 7919) % 9973;
    final kb = (seedN * 131 + b.page * 7919) % 9973;
    if (ka != kb) return ka.compareTo(kb);
    return a.id.compareTo(b.id);
  });
  final promptCount = assess ? cfg.assessPrompts : cfg.prompts;
  final prompts = rest.take(promptCount).toList();

  var weak = 0;
  for (final g in segs) {
    if (st[g.id]!.r < cfg.weakBelow) weak += g.halves;
  }
  String? reason;
  if (assess) {
    reason = 'assess';
  } else if (isRest) {
    reason = 'rest_day';
  } else if (segs.any((g) => g.isNew && st[g.id]!.passDays < cfg.newPasses && st[g.id]!.failing)) {
    reason = 'stabilize_new';
  } else if (weak > cfg.pauseFactor * farCap) {
    reason = 'consolidate';
  }

  return QuranDayPlan(
    mode: assess ? 'assess' : 'normal',
    near: [for (final g in picked) g.id],
    block: [for (final g in block) g.id],
    prompts: [for (final g in prompts) g.id],
    newAllowed: reason == null,
    newPausedReason: reason,
  );
}
