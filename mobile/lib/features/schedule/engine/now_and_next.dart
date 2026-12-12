// OWNER: Member 4. Phase 4 rule N (contracts/phase4_prayer.md §5): "now and next". Pure Dart.
// Port of `segments` / `gap_runs` / `now_and_next` in tools/phase4_reference.py; the shape of [NowAndNext.toJson]
// is the one of contracts/test_vectors/now_and_next.json.
import '../../../shared/engine_types.dart';
import '../../../shared/enums.dart';
import '../../../shared/phase4.dart';
import '../schedule_strings.dart';
import 'prayer_blocks.dart';

/// `current.type` values.
const String kNowEvent = 'event';
const String kNowPrayer = 'prayer';
const String kNowGap = 'gap';
const String kNowCommute = 'commute';
const String kNowMargin = 'margin';
const String kNowSleep = 'sleep';
const String kNowBeforeWindow = 'before_window';
const String kNowAfterWindow = 'after_window';

/// 'HH:MM' counted from the midnight that starts [day]; after midnight it goes on (24:30), like the vectors.
String dayClock(DateTime day, DateTime t) {
  final days = DateTime.utc(t.year, t.month, t.day).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  final h = days * 24 + t.hour;
  return '${h.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class NowCurrent {
  const NowCurrent(this.type, {this.title, this.start, this.end});
  final String type;

  /// Set for a block or a margin; null for gap / before_window / after_window.
  final String? title;
  final DateTime? start;
  final DateTime? end;
}

class NowNext {
  const NowNext({required this.title, required this.start, required this.minutesLeft});
  final String title;
  final DateTime start;
  final int minutesLeft;
}

class NowSuggestion {
  const NowSuggestion({required this.from, required this.to, required this.minutes, required this.usableMin});
  final DateTime from;
  final DateTime to;
  final int minutes;
  final int usableMin;
}

class NowAndNext {
  const NowAndNext({required this.day, required this.current, this.next, this.suggestion});
  final DateTime day;
  final NowCurrent current;
  final NowNext? next;
  final NowSuggestion? suggestion;

  Map<String, dynamic> toJson() {
    final s = current.start;
    final e = current.end;
    final n = next;
    final g = suggestion;
    return {
      'current': {
        'type': current.type,
        if (current.title != null) 'title': current.title,
        if (s != null) 'start': dayClock(day, s),
        if (e != null) 'end': dayClock(day, e),
      },
      'next': n == null ? null : {'title': n.title, 'start': dayClock(day, n.start), 'minutes_left': n.minutesLeft},
      'suggestion': g == null ? null : {'from': dayClock(day, g.from), 'to': dayClock(day, g.to), 'minutes': g.minutes, 'usable_min': g.usableMin},
    };
  }
}

class _Owner {
  const _Owner(this.type, this.key, this.title);
  final String type;

  /// Segment identity: one per explicit block, one for all generated prayers, one for all margins.
  final String key;
  final String title;
}

class _Segment {
  const _Segment(this.owner, this.start, this.end);
  final _Owner owner;
  final int start; // minutes from the window start
  final int end;
}

String _typeOf(BlockKind k) {
  switch (k) {
    case BlockKind.prayer:
      return kNowPrayer;
    case BlockKind.commute:
      return kNowCommute;
    case BlockKind.sleep:
      return kNowSleep;
    case BlockKind.university:
    case BlockKind.course:
    case BlockKind.work:
    case BlockKind.other:
    case BlockKind.free:
      return kNowEvent;
  }
}

/// [blocks] = the day's blocks as `resolveDay` returns them (generated prayers included when they are on).
/// Margins around commute blocks follow rule M (same parameters as `computeLedger`).
NowAndNext nowAndNext({
  required DateTime now,
  required List<ResolvedBlock> blocks,
  required DateTime windowStart,
  required DateTime windowEnd,
  required int tripMarginMin,
  required int safetyMarginPct,
  int? Function(ResolvedBlock block)? marginMinOf,
}) {
  final total = windowEnd.difference(windowStart).inMinutes;
  final length = total > 0 ? total : 0;
  int off(DateTime t) => t.difference(windowStart).inMinutes;
  int clip(int m) => m < 0 ? 0 : (m > length ? length : m);
  DateTime at(int m) => windowStart.add(Duration(minutes: m));

  final owner = List<_Owner?>.filled(length, null);
  void claim(int from, int to, _Owner o) {
    for (var m = clip(from); m < clip(to); m++) {
      owner[m] ??= o;
    }
  }

  // 1) explicit blocks, earliest start wins (ties keep input order)
  final explicit = [
    for (var i = 0; i < blocks.length; i++)
      if (blocks[i] is! GeneratedPrayerBlock) (i, blocks[i])
  ]..sort((a, b) {
      final c = a.$2.start.compareTo(b.$2.start);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  for (final x in explicit) {
    final b = x.$2;
    claim(off(b.start), off(b.end), _Owner(_typeOf(b.kind), 'x${x.$1}', b.title));
  }
  // 2) generated prayers
  for (final b in blocks) {
    if (b is GeneratedPrayerBlock) claim(off(b.start), off(b.end), _Owner(kNowPrayer, 'gen', b.title));
  }
  // 3) margins around commute blocks
  for (final b in blocks) {
    if (b.kind != BlockKind.commute) continue;
    final mg = marginMinOf?.call(b) ?? tripMarginMin;
    if (mg <= 0) continue;
    const margin = _Owner(kNowMargin, 'margin', ScheduleStrings.marginTitle);
    claim(off(b.start) - mg, off(b.start), margin);
    claim(off(b.end), off(b.end) + mg, margin);
  }

  final segments = <_Segment>[];
  final gaps = <(int, int)>[];
  var i = 0;
  while (i < length) {
    final o = owner[i];
    var j = i + 1;
    if (o == null) {
      while (j < length && owner[j] == null) {
        j++;
      }
      gaps.add((i, j));
    } else {
      while (j < length && owner[j] != null && owner[j]!.type == o.type && owner[j]!.key == o.key) {
        j++;
      }
      segments.add(_Segment(o, i, j));
    }
    i = j;
  }

  // Seconds since the window start, rounded down (also before the window).
  final micros = now.difference(windowStart).inMicroseconds;
  var sec = micros ~/ Duration.microsecondsPerSecond;
  if (micros < 0 && micros % Duration.microsecondsPerSecond != 0) sec -= 1;

  NowCurrent current;
  if (sec < 0) {
    current = const NowCurrent(kNowBeforeWindow);
  } else if (sec >= length * 60) {
    current = const NowCurrent(kNowAfterWindow);
  } else {
    current = const NowCurrent(kNowGap);
    for (final s in segments) {
      if (s.start * 60 <= sec && sec < s.end * 60) {
        current = NowCurrent(s.owner.type, title: s.owner.title, start: at(s.start), end: at(s.end));
        break;
      }
    }
  }

  NowNext? next;
  for (final s in segments) {
    if (s.owner.type == kNowMargin || s.start * 60 <= sec) continue;
    next = NowNext(title: s.owner.title, start: at(s.start), minutesLeft: (s.start * 60 - sec + 59) ~/ 60);
    break; // segments are in time order
  }

  NowSuggestion? suggestion;
  final pct = safetyMarginPct.clamp(0, 100);
  NowSuggestion make(int from, int to, int minutes) =>
      NowSuggestion(from: at(from), to: at(to), minutes: minutes, usableMin: (minutes * (100 - pct)) ~/ 100);
  if (current.type != kNowCommute) {
    if (current.type == kNowGap) {
      for (final g in gaps) {
        if (g.$1 * 60 <= sec && sec < g.$2 * 60) {
          final rest = (g.$2 * 60 - sec) ~/ 60;
          if (rest >= kMinGapMin) suggestion = make(sec ~/ 60, g.$2, rest);
          break;
        }
      }
    }
    if (suggestion == null) {
      for (final g in gaps) {
        if (g.$1 * 60 > sec && g.$2 - g.$1 >= kMinGapMin) {
          suggestion = make(g.$1, g.$2, g.$2 - g.$1);
          break;
        }
      }
    }
  }

  return NowAndNext(
    day: DateTime(windowStart.year, windowStart.month, windowStart.day),
    current: current,
    next: next,
    suggestion: suggestion,
  );
}
