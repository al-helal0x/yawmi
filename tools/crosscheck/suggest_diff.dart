// Manager tool: run Dart suggestForGap over cases.json and write dart_out.json next to this file.
// Usage (from mobile/): copy to test/zz_diff.dart (needs `flutter pub get`), then:  dart run test/zz_diff.dart   (same TZ as the TS run)
import 'dart:convert';
import 'dart:io';
import 'package:yawmi/features/goals/suggest_for_gap.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

void main() {
  final dir = Platform.environment['CROSSCHECK_DIR'] ?? '${Directory.current.parent.path}${Platform.pathSeparator}tools${Platform.pathSeparator}crosscheck';
  final cases = jsonDecode(File('$dir${Platform.pathSeparator}cases.json').readAsStringSync()) as List;
  final out = <dynamic>[];
  for (final c in cases) {
    final goals = [for (final g in c['goals']) Goal(
      id: g['id'], userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
      deletedAt: g['deleted'] ? DateTime.utc(2026, 11, 20) : null,
      title: g['title'], domain: GoalDomain.values.firstWhere((d) => d.name == g['domain']),
      weeklyTargetMin: g['target'], active: g['active'])];
    var i = 0;
    final acts = [for (final a in c['acts']) Activity(
      id: 'a${i++}', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
      deletedAt: a['deleted'] ? DateTime.utc(2026, 11, 20) : null,
      goalId: a['goal'], title: 't', startedAt: DateTime.parse(a['start']).toUtc(), durationMin: a['min'],
      status: ActivityStatus.values.firstWhere((s) => s.name == a['status']))];
    final r = suggestForGap(gapMin: c['gap'], goals: goals, activities: acts, weekStart: DateTime(2026, 11, 14));
    out.add([for (final s in r) [s.goalId, s.minutes, s.reason]]);
  }
  File('$dir${Platform.pathSeparator}dart_out.json').writeAsStringSync(jsonEncode(out));
}
