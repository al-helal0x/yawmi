// OWNER: Member 5 (round M). /habits/week-stats: where the week's time went (docs/design/habits/Stats).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'habits_data.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';
import 'insights_logic.dart';

class WeekStatsPage extends ConsumerStatefulWidget {
  const WeekStatsPage({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<WeekStatsPage> createState() => _WeekStatsPageState();
}

class _WeekStatsPageState extends ConsumerState<WeekStatsPage>
    with WidgetsBindingObserver, RefreshOnResume<WeekStatsPage> {
  /// 0 = this week, 1 = the week before, and so on.
  int _back = 0;

  @override
  Widget build(BuildContext context) {
    final activities = ref.watch(activitiesProvider);
    final goals = ref.watch(habitGoalsProvider);
    final weekStart = ref.watch(effectiveSettingsProvider).weekStartDay;

    return Scaffold(
      body: SafeArea(
        child: habitsBody([
          (hasValue: activities.hasValue, error: activities.error),
          (hasValue: goals.hasValue, error: goals.error),
        ], () => _content(activities.requireValue, goals.requireValue, weekStart)),
      ),
    );
  }

  /// The goal's title, or the domain's name.
  String _area(String key, List<Goal> goals) {
    final value = key.substring(key.indexOf(':') + 1);
    if (key.startsWith('domain:')) return GoalDomain.fromWire(value).labelAr;
    for (final g in goals) {
      if (g.id == value) return g.title;
    }
    return HabitsStrings.earlierGoal;
  }

  /// Hours with one decimal, rounded half up in integers.
  String _hours(int minutes) {
    final tenths = (20 * minutes + 60) ~/ 120;
    return '${tenths ~/ 10}.${tenths % 10}';
  }

  Widget _content(List<Activity> activities, List<Goal> goals, int weekStart) {
    final now = widget.clock();
    final date = toIsoDate(DateTime.utc(now.year, now.month, now.day - 7 * _back));
    final stats = weekStats([
      for (final a in activities)
        StatActivity(
          localDate: toIsoDate(a.startedAt.toLocal()),
          durationMin: a.durationMin,
          domain: a.domain.wire,
          goalId: a.goalId,
          status: a.status.wire,
          deleted: a.deletedAt != null,
        ),
    ], date, weekStart);
    final days = weekDays(DateTime.parse('${stats.from}T00:00:00Z'), weekStart);
    final most = stats.days.fold(0, (a, b) => b > a ? b : a);
    final top = stats.topDay;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const HabitsHeader(title: HabitsStrings.statsTitle),
        Row(children: [
          TextButton(onPressed: () => setState(() => _back++), child: const Text(HabitsStrings.previousWeek)),
          Expanded(child: Text(weekRangeLabel(days), textAlign: TextAlign.center)),
          TextButton(
            onPressed: _back == 0 ? null : () => setState(() => _back--),
            child: const Text(HabitsStrings.nextWeek),
          ),
        ]),
        HabitsSection(
          title: HabitsStrings.timeOnAreas,
          child: Column(children: [
            Text(HabitsStrings.duration(stats.total),
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            Text(HabitsStrings.lastWeek(HabitsStrings.duration(stats.previous))),
          ]),
        ),
        if (stats.total == 0)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(HabitsStrings.noTime, textAlign: TextAlign.center),
          )
        else ...[
          HabitsSection(
            title: HabitsStrings.dayByDay,
            note: HabitsStrings.hours,
            child: Column(children: [
              for (var i = 0; i < days.length; i++)
                HabitsBar(
                  label: HabitsStrings.dayNames[days[i].weekday - 1],
                  value: stats.days[i],
                  max: most,
                  figure: _hours(stats.days[i]),
                ),
            ]),
          ),
          HabitsSection(
            title: HabitsStrings.whereTime,
            child: Column(children: [
              for (final g in stats.groups)
                HabitsBar(
                  label: _area(g.key, goals),
                  value: g.minutes,
                  max: stats.groups.first.minutes,
                  figure: HabitsStrings.duration(g.minutes),
                ),
            ]),
          ),
          if (top != null)
            HabitsSection(
              title: HabitsStrings.topDay(HabitsStrings.dayNames[DateTime.parse(top.date).weekday - 1]),
              child: Text(HabitsStrings.topDayBody(
                HabitsStrings.duration(top.minutes),
                HabitsStrings.duration(top.group.minutes),
                _area(top.group.key, goals),
              )),
            ),
        ],
      ]),
    );
  }
}
