// OWNER: Member 4. /routines — the weekly template grouped by day; add / edit / activate / delete.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/theme.dart';
import '../settings/settings_providers.dart';
import 'routine_form.dart';
import 'schedule_providers.dart';
import 'schedule_strings.dart';

String describeRoutine(Routine r) {
  String start;
  switch (r.startMode) {
    case StartMode.fixed:
      start = r.startTime ?? '؟';
      break;
    case StartMode.prayerRelative:
      start = '${r.startPrayer?.labelAr ?? '؟'} ${_off(r.startOffsetMin)}';
      break;
    case StartMode.afterPrevious:
      start = ScheduleStrings.afterPrevious;
      break;
  }
  String end;
  switch (r.endMode) {
    case EndMode.fixed:
      end = r.endTime ?? '؟';
      break;
    case EndMode.prayerRelative:
      end = '${r.endPrayer?.labelAr ?? '؟'} ${_off(r.endOffsetMin)}';
      break;
    case EndMode.duration:
      end = r.durationMin == null ? '؟' : ScheduleStrings.duration2(r.durationMin!);
      break;
  }
  return '$start ← $end';
}

String _off(int m) => m == 0 ? '' : (m > 0 ? '+$m د' : '$m د');

class RoutinesPage extends ConsumerWidget {
  const RoutinesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);
    final settings = ref.watch(effectiveSettingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(ScheduleStrings.routines),
        actions: [IconButton(tooltip: ScheduleStrings.addRoutine, icon: const Icon(Icons.add), onPressed: () => showRoutineForm(context))],
      ),
      body: routines.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (all) {
          if (all.isEmpty) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.repeat, size: 44),
                const SizedBox(height: 8),
                const Text(ScheduleStrings.noRoutines),
                const SizedBox(height: 12),
                FilledButton(onPressed: () => showRoutineForm(context), child: const Text(ScheduleStrings.addRoutine)),
              ]),
            );
          }
          // Days in the user's week order.
          final order = [for (var i = 0; i < 7; i++) ((settings.weekStartDay - 1 + i) % 7) + 1];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              for (final dow in order)
                ...(() {
                  final list = all.where((r) => r.dayOfWeek == dow).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
                  if (list.isEmpty) return <Widget>[];
                  return <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 6),
                      child: Text(ScheduleStrings.weekDays[dow - 1], style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    for (final r in list)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          onTap: () => showRoutineForm(context, initial: r),
                          leading: CircleAvatar(radius: 8, backgroundColor: kBlockColors[r.kind]),
                          title: Text(r.title, style: TextStyle(decoration: r.active ? null : TextDecoration.lineThrough)),
                          subtitle: Text('${r.kind.labelAr} · ${describeRoutine(r)}'),
                          trailing: Switch(value: r.active, onChanged: (v) => repoOf<Routine>().upsert(r.copyWithJson({'active': v}))),
                        ),
                      ),
                  ];
                })(),
            ],
          );
        },
      ),
    );
  }
}
