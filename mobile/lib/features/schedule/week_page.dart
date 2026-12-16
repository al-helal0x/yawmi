// OWNER: Member 4. /week — seven day cards (blocks, free time, commute); tap a day to open it.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/enums.dart';
import '../../shared/theme.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'day_blocks.dart';
import 'schedule_providers.dart';
import 'schedule_strings.dart';

class WeekPage extends ConsumerWidget {
  const WeekPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(effectiveSettingsProvider);
    final offset = ref.watch(weekOffsetProvider);
    final n = DateTime.now();
    final base = weekStartFor(DateTime(n.year, n.month, n.day), settings.weekStartDay);
    final start = DateTime(base.year, base.month, base.day + 7 * offset);
    final days = [for (var i = 0; i < 7; i++) DateTime(start.year, start.month, start.day + i)];
    final todayIso = toIsoDate(n);

    return Scaffold(
      appBar: AppBar(
        title: Text('${ScheduleStrings.week} · ${ScheduleStrings.dateLabel(days.first)}'),
        actions: [
          IconButton(tooltip: ScheduleStrings.prevWeek, icon: const Icon(Icons.chevron_right), onPressed: () => ref.read(weekOffsetProvider.notifier).state = offset - 1),
          IconButton(tooltip: ScheduleStrings.nextWeek, icon: const Icon(Icons.chevron_left), onPressed: () => ref.read(weekOffsetProvider.notifier).state = offset + 1),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [for (final d in days) _DayCard(date: d, isToday: toIsoDate(d) == todayIso)],
      ),
    );
  }
}

class _DayCard extends ConsumerWidget {
  const _DayCard({required this.date, required this.isToday});
  final DateTime date;
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(dayPlanProvider(toIsoDate(date)));
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: isToday ? const BorderSide(color: kBrand, width: 1.5) : BorderSide.none),
      child: ListTile(
        onTap: () {
          ref.read(selectedDateProvider.notifier).state = date;
          context.go('/today');
        },
        title: Text(ScheduleStrings.dateLabel(date), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: plan.when(
          skipLoadingOnReload: true,
          loading: () => const Text('…'),
          error: (_, __) => const Text('—'),
          data: (p) => Wrap(spacing: 12, children: [
            Text('${countedBlocks(p.blocks)} ${ScheduleStrings.blocks}'),
            Text('${ScheduleStrings.free}: ${ScheduleStrings.duration2(p.freeUsableMin)}', style: TextStyle(color: kBlockColors[BlockKind.free])),
            if (p.commuteMin > 0) Text('${ScheduleStrings.commute}: ${ScheduleStrings.duration2(p.commuteMin)}'),
          ]),
        ),
        trailing: const Icon(Icons.chevron_left),
      ),
    );
  }
}
