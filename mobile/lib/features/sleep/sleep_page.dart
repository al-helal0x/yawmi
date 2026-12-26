// OWNER: Member 5. Last night vs Fajr, 14-day chart (fl_chart), manual edit, watch sync.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import 'package:go_router/go_router.dart';
import '../ideas/notebook_card.dart';
import 'adherence_chart.dart';
import 'health_sleep_service.dart';
import 'sleep_form.dart';
import 'sleep_logic.dart';
import 'sleep_providers.dart';
import 'sleep_strings.dart';

class SleepPage extends ConsumerStatefulWidget {
  const SleepPage({super.key});
  @override
  ConsumerState<SleepPage> createState() => _SleepPageState();
}

class _SleepPageState extends ConsumerState<SleepPage> {
  String? _syncMsg;
  bool _syncing = false;

  Future<void> _connect() async {
    setState(() {
      _syncing = true;
      _syncMsg = SleepStrings.syncing;
    });
    final access = await requestHealthSleepAccess();
    String msg;
    switch (access) {
      case HealthAccess.granted:
        msg = SleepStrings.synced(await runHealthSleepSyncOnce());
      case HealthAccess.denied:
        msg = SleepStrings.connectDenied;
      case HealthAccess.unsupported:
        msg = SleepStrings.connectUnsupported;
    }
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _syncMsg = msg;
    });
  }

  String _fajrLine(SleepLog log, List<PrayerDay> days) {
    final fajr = fajrFor(log, days);
    if (fajr == null) return '';
    final diff = minutesAfterFajr(log, fajr);
    final rel = diff == 0
        ? SleepStrings.atFajr()
        : diff > 0
            ? SleepStrings.afterFajr(formatDuration(diff))
            : SleepStrings.beforeFajr(formatDuration(-diff));
    return '${SleepStrings.fajrAt(fajr)} · $rel';
  }

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(sleepLogsProvider);
    final days = ref.watch(prayerDaysProvider).valueOrNull ?? const <PrayerDay>[];
    final nights = ref.watch(nightsProvider);
    final cs = Theme.of(context).colorScheme;

    // no AppBar: the section has one title, above the tabs; manual entry keeps its button in the page
    return Scaffold(
      body: SafeArea(
       child: logs.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (all) {
          final last = lastNight(all);
          final sorted = all.where((l) => l.deletedAt == null).toList()..sort((a, b) => b.sleepEnd.compareTo(a.sleepEnd));
          final withData = nights.where((n) => n.minutes > 0).toList();
          final avg = withData.isEmpty ? 0 : (withData.fold<int>(0, (s, n) => s + n.minutes) / withData.length).round();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              if (last == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(children: [
                    Icon(Icons.bedtime_outlined, size: 56, color: cs.outline),
                    const SizedBox(height: 12),
                    Text(SleepStrings.emptyTitle, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    const Text(SleepStrings.emptyHint, textAlign: TextAlign.center),
                  ]),
                )
              else
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: const Text(SleepStrings.lastNight, style: kCardTitleStyle)),
                        Chip(label: Text(last.source == SleepSource.watch ? SleepStrings.sourceWatch : SleepStrings.sourceManual)),
                      ]),
                      const SizedBox(height: 8),
                      Text('${SleepStrings.slept} ${hhmm(last.sleepStart)}   ·   ${SleepStrings.woke} ${hhmm(last.sleepEnd)}'),
                      const SizedBox(height: 4),
                      Text('${SleepStrings.duration}: ${formatDuration(sleepMinutes(last))}',
                          style: Theme.of(context).textTheme.headlineSmall),
                      if (_fajrLine(last, days).isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(_fajrLine(last, days), style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ]),
                  ),
                ),
              const SizedBox(height: 8),
              const _AdherenceCard(),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: _syncing ? null : _connect,
                  icon: const Icon(Icons.watch_outlined),
                  label: const Text(SleepStrings.connectWatch),
                ),
                OutlinedButton.icon(
                  onPressed: () => showSleepForm(context),
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: const Text(SleepStrings.addManual),
                ),
              ]),
              if (_syncMsg != null)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(_syncMsg!, style: Theme.of(context).textTheme.bodySmall)),
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text(SleepStrings.chartTitle, style: kCardTitleStyle),
                    if (avg > 0) Text('${SleepStrings.average}: ${formatDuration(avg)}', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 8),
                    SizedBox(height: 180, child: _NightsChart(nights: nights)),
                  ]),
                ),
              ),
              if (sorted.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(SleepStrings.history, style: kCardTitleStyle),
                const SizedBox(height: 8),
                for (final l in sorted.take(30))
                  NotebookCard(
                    onTap: () => showSleepForm(context, log: l),
                    title: Text('${hhmm(l.sleepStart)} ← ${hhmm(l.sleepEnd)}'),
                    subtitle: Text('${l.sleepEnd.toLocal().toIso8601String().substring(0, 10)} · ${formatDuration(sleepMinutes(l))}'),
                    trailing: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: Icon(l.source == SleepSource.watch ? Icons.watch_outlined : Icons.edit_outlined, size: 20),
                    ),
                  ),
              ],
            ],
          );
        },
       ),
      ),
    );
  }
}

class _NightsChart extends StatelessWidget {
  const _NightsChart({required this.nights});
  final List<NightPoint> nights;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    return BarChart(
      BarChartData(
        maxY: 12,
        minY: 0,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(enabled: false),
        titlesData: FlTitlesData(
          topTitles: hidden,
          rightTitles: hidden,
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 4,
              getTitlesWidget: (v, meta) => Text('${v.toInt()}', style: const TextStyle(fontSize: 10)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i >= nights.length || i % 2 != 0) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${nights[i].date.day}', style: const TextStyle(fontSize: 10)),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < nights.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: (nights[i].minutes / 60).clamp(0, 12).toDouble(),
                width: 10,
                color: cs.primary,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ]),
        ],
      ),
    );
  }
}

/// Phase 2: adherence to the target bedtime (contracts/algorithms.md §4) + chart #5.
class _AdherenceCard extends ConsumerWidget {
  const _AdherenceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(sleepAdherenceProvider);
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(SleepStrings.adherenceTitle, style: kCardTitleStyle),
          const SizedBox(height: 8),
          async.when(
            skipLoadingOnReload: true,
            loading: () => const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('$e'),
            data: (a) {
              final w = a.window;
              final met = w.bedtimeMetNights ?? 0;
              if (!a.hasTarget) {
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text(SleepStrings.adherenceSetTargetHint),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => context.go('/settings'),
                    icon: const Icon(Icons.bedtime_outlined),
                    label: const Text(SleepStrings.adherenceSetTarget),
                  ),
                ]);
              }
              if (w.trackedNights == 0) return const Text(SleepStrings.adherenceEmpty);
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: _Stat(label: SleepStrings.adherenceRate, value: '${w.bedtimeRatePct}%', color: cs.primary)),
                  Expanded(child: _Stat(label: SleepStrings.adherenceStreak, value: SleepStrings.streakNights(w.bedtimeStreak ?? 0))),
                  Expanded(child: _Stat(label: SleepStrings.adherenceMet, value: '$met')),
                  Expanded(child: _Stat(label: SleepStrings.adherenceMissed, value: '${w.trackedNights - met}')),
                ]),
                const SizedBox(height: 12),
                Text(a.anchored ? SleepStrings.adherenceAnchoredCaption : SleepStrings.adherenceChartCaption, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 8),
                AdherenceChart(adherence: w, from: a.from, targetBedtime: a.fixedClock, tolerance: a.tolerance),
              ]);
            },
          ),
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
      ]);
}
