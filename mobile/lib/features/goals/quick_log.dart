// OWNER: Member 5. Quick achievement log on a goal card (contracts/phase3_routines.md §9). Pure Dart (unit-tested).
import '../../shared/enums.dart';
import '../../shared/models/models.dart';

/// One-tap presets (minutes).
const List<int> kQuickLogPresets = [5, 10, 15, 20, 30];

/// A single quick log may not exceed a day.
const int kQuickLogMaxMin = 1440;

String _asciiDigits(String raw) {
  const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in raw.trim().split('')) {
    final a = arabicIndic.indexOf(ch);
    final p = persian.indexOf(ch);
    b.write(a >= 0 ? '$a' : (p >= 0 ? '$p' : ch));
  }
  return b.toString();
}

/// Parses the custom-minutes field: ASCII or Arabic-Indic digits, whole minutes in 1..[kQuickLogMaxMin]; else null.
int? parseQuickMinutes(String raw) {
  final m = int.tryParse(_asciiDigits(raw));
  if (m == null || m < 1 || m > kQuickLogMaxMin) return null;
  return m;
}

/// Most pages one log may carry.
const int kQuickLogMaxPages = 9999;

/// The optional pages field: empty or 0 means nothing recorded (null); otherwise whole pages in 1..[kQuickLogMaxPages].
/// An invalid text also gives null: ask [isPagesInputValid] first to show the message.
int? parseQuickPages(String raw) {
  final t = _asciiDigits(raw);
  if (t.isEmpty) return null;
  final p = int.tryParse(t);
  if (p == null || p < 1 || p > kQuickLogMaxPages) return null;
  return p;
}

/// True for an empty field, 0, or a valid pages number.
bool isPagesInputValid(String raw) {
  final t = _asciiDigits(raw);
  if (t.isEmpty) return true;
  final p = int.tryParse(t);
  return p != null && p >= 0 && p <= kQuickLogMaxPages;
}

/// The payload of a quick log: `started_at` = now, `status = done`, domain = the goal's domain, `duration_min` = [minutes].
Activity quickLogActivity(Goal goal, int minutes, {DateTime? now, int? pages}) => Activity.create(
      goalId: goal.id,
      title: goal.title,
      domain: goal.domain,
      startedAt: (now ?? DateTime.now()).toUtc(),
      durationMin: minutes,
      status: ActivityStatus.done,
      pages: pages,
    );
