// OWNER: Member 4. /routines — the weekly template grouped by day; add / edit / activate / delete.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/theme.dart';
import '../settings/settings_providers.dart';
import 'routine_form.dart';
import 'routine_logic.dart';
import 'trip_legs_logic.dart';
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
    final places = ref.watch(schedulePlacesProvider).valueOrNull ?? const <Place>[];
    String placeName(String? id) => places.where((p) => p.id == id).map((p) => p.name).firstOrNull ?? '؟';
    final settings = ref.watch(effectiveSettingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(ScheduleStrings.routines),
        actions: [IconButton(tooltip: ScheduleStrings.addRoutine, icon: const Icon(Icons.add), onPressed: () => showRoutineForm(context))],
      ),
      body: routines.when(
        skipLoadingOnReload: true,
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
          // ONE tile per routine (it may run on many days): ordered by sort_order, then by its first day.
          // trip legs (rule T) are shown INSIDE their routine's card, never as separate entries
          final list = [...all.where((r) => r.anchorRoutineId == null)]..sort((a, b) {
              final c = a.sortOrder.compareTo(b.sortOrder);
              return c != 0 ? c : a.dayOfWeek.compareTo(b.dayOfWeek);
            });
          final order = [for (var i = 0; i < 7; i++) ((settings.weekStartDay - 1 + i) % 7) + 1];
          String daysText(Routine r) {
            final d = daysOfRoutine(r);
            if (d.length == 7) return 'كل الأيام';
            return [for (final x in order) if (d.contains(x)) ScheduleStrings.weekDays[x - 1]].join(' · ');
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              for (final r in list)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    onTap: () => showRoutineForm(context, initial: r),
                    leading: CircleAvatar(radius: 8, backgroundColor: kBlockColors[r.kind]),
                    title: Text(r.title, style: TextStyle(decoration: r.active ? null : TextDecoration.lineThrough)),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${daysText(r)}\n${r.kind.labelAr} · ${describeRoutine(r)}${r.dayOverrides.isNotEmpty ? ' · ${ScheduleStrings.customDays}' : ''}'),
                      for (final leg in legsOf(all, r.id))
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(children: [
                            const Icon(Icons.directions_bus_outlined, size: 14),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${leg.anchorSide == kLegBefore ? ScheduleStrings.goTrip : ScheduleStrings.backTrip}: ${placeName(leg.fromPlaceId)} ← ${placeName(leg.toPlaceId)} · ${leg.durationMin ?? '؟'} د',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ]),
                        ),
                    ]),
                    isThreeLine: true,
                    trailing: Switch(value: r.active, onChanged: (v) => repoOf<Routine>().upsert(r.copyWithJson({'active': v}))),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
