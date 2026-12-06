// OWNER: Member 5. Quick achievement log on a goal card (contracts/phase3_routines.md §9). Pure Dart (unit-tested).
import '../../shared/enums.dart';
import '../../shared/models/models.dart';

/// One-tap presets (minutes).
const List<int> kQuickLogPresets = [5, 10, 15, 20, 30];

/// A single quick log may not exceed a day.
const int kQuickLogMaxMin = 1440;

/// Parses the custom-minutes field: ASCII or Arabic-Indic digits, whole minutes in 1..[kQuickLogMaxMin]; else null.
int? parseQuickMinutes(String raw) {
  const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in raw.trim().split('')) {
    final a = arabicIndic.indexOf(ch);
    final p = persian.indexOf(ch);
    b.write(a >= 0 ? '$a' : (p >= 0 ? '$p' : ch));
  }
  final m = int.tryParse(b.toString());
  if (m == null || m < 1 || m > kQuickLogMaxMin) return null;
  return m;
}

/// The payload of a quick log: `started_at` = now, `status = done`, domain = the goal's domain, `duration_min` = [minutes].
Activity quickLogActivity(Goal goal, int minutes, {DateTime? now}) => Activity.create(
      goalId: goal.id,
      title: goal.title,
      domain: goal.domain,
      startedAt: (now ?? DateTime.now()).toUtc(),
      durationMin: minutes,
      status: ActivityStatus.done,
    );
