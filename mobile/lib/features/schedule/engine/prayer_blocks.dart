// OWNER: Member 4. Phase 4 rule P (contracts/phase4_prayer.md §3): generated prayer blocks. Pure Dart.
// Port of `generated_for_day` + the generated part of `plan_day` in tools/phase4_reference.py.
// Generated blocks are computed every time and NEVER stored.
import '../../../shared/engine_types.dart';
import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import '../../../shared/phase4.dart';
import '../../../shared/time_utils.dart';
import '../schedule_strings.dart';
import 'resolve_routines.dart' show prayerTimeOf;

/// Local mark of a computed block (contract: `source: generated`).
const String kSourceGenerated = 'generated';

/// A visible segment of a generated prayer. It is a [ResolvedBlock] of kind `prayer` with no routine / event id.
class GeneratedPrayerBlock extends ResolvedBlock {
  const GeneratedPrayerBlock({required this.prayer, required super.title, required super.start, required super.end})
      : super(kind: BlockKind.prayer);

  /// Wire name: `fajr` | `dhuhr` | `asr` | `maghrib` | `isha`.
  final String prayer;

  String get source => kSourceGenerated;
}

class TimeSpan {
  const TimeSpan(this.start, this.end);
  final DateTime start;
  final DateTime end;
}

class GeneratedPrayer {
  const GeneratedPrayer({required this.prayer, required this.jama, required this.start, required this.end, required this.overlap, required this.visible});
  final String prayer;
  final DateTime jama;
  final DateTime start; // not clipped
  final DateTime end; // not clipped
  /// True when at least one generated minute was lost to an explicit block.
  final bool overlap;

  /// The minutes this prayer really owns (clipped to the window); may be empty.
  final List<TimeSpan> visible;
}

class PrayerBlocksResult {
  const PrayerBlocksResult({required this.generated, required this.suppressed});
  static const PrayerBlocksResult empty = PrayerBlocksResult(generated: [], suppressed: []);
  final List<GeneratedPrayer> generated;

  /// Prayers cancelled by an explicit block of kind `prayer` ("explicit wins").
  final List<String> suppressed;

  /// One block per visible segment, ready to join the day's blocks.
  List<GeneratedPrayerBlock> get blocks => [
        for (final g in generated)
          for (final v in g.visible) GeneratedPrayerBlock(prayer: g.prayer, title: ScheduleStrings.generatedPrayerTitle(g.prayer), start: v.start, end: v.end),
      ];
}

/// Generated prayers of [date]. [prayerSettings] is `user_settings.prayer_settings`:
/// null = OFF (empty result); `{}` = ON with the defaults.
/// [explicit] = the routine / event blocks of the day (without generated blocks).
PrayerBlocksResult computePrayerBlocks({
  required DateTime date,
  required PrayerDay prayer,
  required List<ResolvedBlock> explicit,
  required DateTime windowStart,
  required DateTime windowEnd,
  required Map<String, dynamic>? prayerSettings,
}) {
  if (prayerSettings == null) return PrayerBlocksResult.empty;
  final ps = mergedPrayerSettings(prayerSettings);
  final total = windowEnd.difference(windowStart).inMinutes;
  final length = total > 0 ? total : 0;
  int off(DateTime t) => t.difference(windowStart).inMinutes;
  int clip(int m) => m < 0 ? 0 : (m > length ? length : m);

  final iso = toIsoDate(date);
  DateTime? timeOf(PrayerName p) {
    try {
      return hhmmOn(iso, prayerTimeOf(prayer, p));
    } on FormatException {
      return null;
    } on RangeError {
      return null;
    }
  }

  // Minutes owned by explicit blocks (they are never overwritten).
  final isExplicit = List<bool>.filled(length, false);
  for (final b in explicit) {
    for (var m = clip(off(b.start)); m < clip(off(b.end)); m++) {
      isExplicit[m] = true;
    }
  }
  final taken = List<bool>.of(isExplicit);

  final generated = <GeneratedPrayer>[];
  final suppressed = <String>[];
  for (final key in kPrayerKeys) {
    if (ps.enabled[key] == false) continue;
    final name = PrayerName.fromWire(key);
    final adhan = timeOf(name);
    if (adhan == null) continue; // unreadable time: no block

    // Legal time of the prayer: [adhan, next boundary).
    DateTime? boundary;
    switch (name) {
      case PrayerName.fajr:
        boundary = timeOf(PrayerName.sunrise);
        break;
      case PrayerName.dhuhr:
        boundary = timeOf(PrayerName.asr);
        break;
      case PrayerName.asr:
        boundary = timeOf(PrayerName.maghrib);
        break;
      case PrayerName.maghrib:
        boundary = timeOf(PrayerName.isha);
        break;
      case PrayerName.isha:
      case PrayerName.sunrise:
        boundary = windowEnd;
        break;
    }
    final legalEnd = boundary ?? windowEnd;
    if (explicit.any((b) => b.kind == BlockKind.prayer && !b.start.isBefore(adhan) && b.start.isBefore(legalEnd))) {
      suppressed.add(key);
      continue;
    }

    final VenueTimes times;
    final int iqama;
    if (name == PrayerName.dhuhr && date.weekday == DateTime.friday) {
      times = ps.jumuah.times;
      iqama = ps.jumuah.iqamaOffsetMin;
    } else {
      times = ps.venues[venueFor(isoDow(date), key, ps)] ?? ps.venues['mosque_home']!;
      iqama = ps.iqamaOffsetMin[key] ?? 0;
    }
    final jama = adhan.add(Duration(minutes: iqama));
    final rawStart = jama.subtract(Duration(minutes: times.prepMin + times.walkMin));
    final start = rawStart.isBefore(adhan) ? adhan : rawStart; // nothing is deducted before the adhan (contract §3)
    final end = jama.add(Duration(minutes: times.prayerMin + times.returnMin));

    var overlap = false;
    final visible = <TimeSpan>[];
    final hi = clip(off(end));
    int? open;
    for (var m = clip(off(start)); m < hi; m++) {
      if (isExplicit[m]) overlap = true;
      if (!taken[m]) {
        taken[m] = true;
        open ??= m;
      } else if (open != null) {
        visible.add(TimeSpan(windowStart.add(Duration(minutes: open)), windowStart.add(Duration(minutes: m))));
        open = null;
      }
    }
    if (open != null) visible.add(TimeSpan(windowStart.add(Duration(minutes: open)), windowStart.add(Duration(minutes: hi))));

    generated.add(GeneratedPrayer(prayer: key, jama: jama, start: start, end: end, overlap: overlap, visible: visible));
  }
  return PrayerBlocksResult(generated: generated, suppressed: suppressed);
}
