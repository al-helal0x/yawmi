// OWNER: Member 5. Mobile dashboard (★ widgets of dashboard_spec.md): KPI, time donut, daily bars,
// goal progress, sleep adherence, insights. One column, cards with 14px corners, every chart has an empty state.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/enums.dart';
import '../../shared/theme.dart';
import '../sleep/adherence_chart.dart';
import '../sleep/sleep_strings.dart';
import 'stats_compute.dart';
import 'stats_providers.dart';
import 'stats_strings.dart';

Color domainColor(GoalDomain d) {
  switch (d) {
    case GoalDomain.reading:
      return kBlockColors[BlockKind.university]!;
    case GoalDomain.skill:
      return kBlockColors[BlockKind.course]!;
    case GoalDomain.quran:
      return kBrand;
    case GoalDomain.study:
      return kAccent;
    case GoalDomain.course:
      return kBlockColors[BlockKind.work]!;
    case GoalDomain.other:
      return kBlockColors[BlockKind.other]!;
  }
}

class StatsPage extends ConsumerWidget {
  const StatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(statsDataProvider);
    final offset = ref.watch(statsWeekOffsetProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(StatsStrings.title)),
      body: async.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _LoadProblem(onRetry: () => ref.invalidate(statsDataProvider)),
        data: (d) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          children: [
            _WeekBar(weekStart: d.weekStart, isCurrent: offset == 0),
            const SizedBox(height: 8),
            _KpiGrid(d: d),
            const SizedBox(height: 12),
            _InsightsCard(d: d),
            const SizedBox(height: 12),
            _TimeDonutCard(d: d),
            const SizedBox(height: 12),
            _DailyCard(d: d),
            const SizedBox(height: 12),
            _GoalsCard(d: d),
            const SizedBox(height: 12),
            _SleepCard(d: d),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ load problem

/// Neutral Arabic message with a retry button (never the raw exception text, never a blank screen).
class _LoadProblem extends StatelessWidget {
  const _LoadProblem({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.insights_outlined, size: 40),
          const SizedBox(height: 12),
          const Text(StatsStrings.loadProblem, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text(StatsStrings.retry)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ week selector

class _WeekBar extends ConsumerWidget {
  const _WeekBar({required this.weekStart, required this.isCurrent});
  final DateTime weekStart;
  final bool isCurrent;

  String _fmt(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final end = addDays(weekStart, 6);
    void shift(int by) => ref.read(statsWeekOffsetProvider.notifier).state += by;
    return Row(children: [
      IconButton(tooltip: StatsStrings.prevWeek, icon: const Icon(Icons.chevron_left), onPressed: () => shift(-1)),
      Expanded(
        child: Column(children: [
          Text('${_fmt(weekStart)} – ${_fmt(end)}', style: Theme.of(context).textTheme.titleMedium),
          if (isCurrent) Text(StatsStrings.thisWeek, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      IconButton(tooltip: StatsStrings.nextWeek, icon: const Icon(Icons.chevron_right), onPressed: isCurrent ? null : () => shift(1)),
    ]);
  }
}

// ------------------------------------------------------------------ shared card

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, this.caption, required this.child});
  final String title;
  final String? caption;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          if (caption != null) Text(caption!, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          child,
        ]),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(child: Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium)),
      );
}

// ------------------------------------------------------------------ 1. KPI

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.d});
  final StatsData d;

  @override
  Widget build(BuildContext context) {
    final invested = d.investedKpi.value ?? 0;
    final commute = d.commuteKpi.value ?? 0;
    final cards = [
      _KpiCard(
        label: StatsStrings.kpiInvested,
        value: StatsStrings.hoursOf(invested / 60),
        change: d.investedKpi.changePct,
        icon: Icons.timelapse,
      ),
      _KpiCard(
        label: StatsStrings.kpiSleep,
        value: d.sleepKpi.value == null ? StatsStrings.kpiNoData : '${d.sleepKpi.value}%',
        hint: d.hasBedtimeTarget ? null : StatsStrings.kpiSetBedtime,
        change: d.sleepKpi.changePct,
        inPoints: true,
        icon: Icons.bedtime_outlined,
      ),
      _KpiCard(
        label: StatsStrings.kpiGoals,
        value: d.goalsKpi.value == null ? StatsStrings.kpiNoData : '${d.goalsKpi.value}%',
        change: d.goalsKpi.changePct,
        inPoints: true,
        icon: Icons.flag_outlined,
      ),
      _KpiCard(
        label: StatsStrings.kpiCommute,
        value: StatsStrings.hoursOf(commute / 60),
        change: d.commuteKpi.changePct,
        higherIsBetter: false,
        icon: Icons.directions_bus_outlined,
      ),
    ];
    // The grid sits in a scrolling list (unbounded height): a stretched Row needs IntrinsicHeight, or the cards
    // get an infinite height and the whole dashboard fails to draw.
    return Column(children: [
      IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 8),
        Expanded(child: cards[1]),
      ])),
      const SizedBox(height: 8),
      IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: cards[2]),
        const SizedBox(width: 8),
        Expanded(child: cards[3]),
      ])),
    ]);
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.label, required this.value, required this.icon, this.change, this.hint, this.inPoints = false, this.higherIsBetter = true});
  final String label;
  final String value;
  final IconData icon;
  final int? change;
  final String? hint;
  final bool inPoints;
  final bool higherIsBetter;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = change;
    final isGood = c == null ? true : (higherIsBetter ? c >= 0 : c <= 0);
    const green = Color(0xFF16A34A);
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: cs.primary),
            const SizedBox(width: 6),
            Expanded(child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          ]),
          const SizedBox(height: 8),
          Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          if (c != null)
            Row(children: [
              Icon(c >= 0 ? Icons.arrow_upward : Icons.arrow_downward, size: 14, color: isGood ? green : cs.error),
              const SizedBox(width: 2),
              Text(inPoints ? '${c.abs()} ${StatsStrings.points}' : '${c.abs()}%', style: TextStyle(fontSize: 12, color: isGood ? green : cs.error)),
              const SizedBox(width: 4),
              Expanded(child: Text(StatsStrings.vsPrev, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10), overflow: TextOverflow.ellipsis)),
            ])
          else if (hint != null)
            Text(hint!, style: Theme.of(context).textTheme.bodySmall)
          else
            const SizedBox(height: 14),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ 2. time distribution

const _marginColor = Color(0xFFF59E0B);
const _crumbsColor = Color(0xFF94A3B8);

Color? _colorOfEntry(LedgerEntry e) {
  switch (e.part) {
    case LedgerPart.kind:
      return kBlockColors[e.kind!];
    case LedgerPart.margin:
      return _marginColor;
    case LedgerPart.free:
      return kBlockColors[BlockKind.free];
    case LedgerPart.crumbs:
      return _crumbsColor;
  }
}

class _TimeDonutCard extends StatelessWidget {
  const _TimeDonutCard({required this.d});
  final StatsData d;

  @override
  Widget build(BuildContext context) {
    final l = d.ledger;
    // accounts (block kinds, free blocks merged with free gaps) + margin + crumbs; the free gaps balance the ledger
    final entries = <({String label, Color? color, int min, String hours})>[
      for (final e in ledgerEntries(l)) (label: e.label, color: _colorOfEntry(e), min: e.min, hours: e.hours),
    ];
    return _ChartCard(
      title: StatsStrings.timeTitle,
      caption: StatsStrings.ledgerCaption,
      child: entries.isEmpty
          ? const _Empty(StatsStrings.timeEmpty)
          : Column(children: [
              SizedBox(
                height: 190,
                child: Stack(alignment: Alignment.center, children: [
                  PieChart(PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 56,
                    sections: [
                      for (final e in entries)
                        PieChartSectionData(value: e.min.toDouble(), color: e.color, radius: 30, showTitle: false),
                    ],
                  )),
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(StatsStrings.hoursOf(d.totalTimeMin / 60), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    Text(StatsStrings.timeTitle, style: Theme.of(context).textTheme.bodySmall),
                  ]),
                ]),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 12, runSpacing: 6, children: [
                for (final e in entries)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: e.color, shape: BoxShape.circle)),
                    const SizedBox(width: 4),
                    Text('${e.label} ${e.hours}', style: Theme.of(context).textTheme.bodySmall),
                  ]),
              ]),
            ]),
    );
  }
}

// ------------------------------------------------------------------ 3. daily achievement

class _DailyCard extends StatelessWidget {
  const _DailyCard({required this.d});
  final StatsData d;

  @override
  Widget build(BuildContext context) {
    final maxTotal = d.daily.fold<int>(0, (m, b) => b.total > m ? b.total : m);
    final domains = <GoalDomain>{for (final b in d.daily) ...b.byDomain.keys};
    return _ChartCard(
      title: StatsStrings.dailyTitle,
      caption: StatsStrings.dailyCaption,
      child: maxTotal == 0
          ? const _Empty(StatsStrings.dailyEmpty)
          : Column(children: [
              SizedBox(
                height: 190,
                child: BarChart(BarChartData(
                  maxY: (maxTotal * 1.15).ceilToDouble(),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          if (i < 0 || i >= d.daily.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(StatsStrings.weekdaysShort[d.daily[i].date.weekday - 1], style: const TextStyle(fontSize: 10)),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                        '${StatsStrings.weekdays[d.daily[group.x].date.weekday - 1]}: ${StatsStrings.minutes(d.daily[group.x].total)}',
                        const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < d.daily.length; i++)
                      BarChartGroupData(x: i, barRods: [
                        () {
                          var from = 0.0;
                          final items = <BarChartRodStackItem>[];
                          for (final dom in GoalDomain.values) {
                            final v = d.daily[i].byDomain[dom];
                            if (v == null || v == 0) continue;
                            items.add(BarChartRodStackItem(from, from + v, domainColor(dom)));
                            from += v;
                          }
                          return BarChartRodData(
                            toY: from,
                            width: 16,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                            rodStackItems: items,
                          );
                        }(),
                      ]),
                  ],
                )),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 12, runSpacing: 6, children: [
                for (final dom in GoalDomain.values)
                  if (domains.contains(dom))
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: domainColor(dom), shape: BoxShape.circle)),
                      const SizedBox(width: 4),
                      Text(dom.labelAr, style: Theme.of(context).textTheme.bodySmall),
                    ]),
              ]),
            ]),
    );
  }
}

// ------------------------------------------------------------------ 4. goals

class _GoalsCard extends StatelessWidget {
  const _GoalsCard({required this.d});
  final StatsData d;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _ChartCard(
      title: StatsStrings.goalsTitle,
      caption: StatsStrings.goalsCaption,
      child: d.goals.isEmpty
          ? const _Empty(StatsStrings.goalsEmpty)
          : Column(children: [
              for (final g in d.goals)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(g.goal.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      Text(
                        g.target > 0
                            ? (g.hasPages
                                ? '${g.doneMin} / ${g.target} ${StatsStrings.minutesUnit} · ${StatsStrings.pagesOf(g.donePages, g.targetPages)}'
                                : '${g.doneMin} / ${g.target} ${StatsStrings.minutesUnit}')
                            : StatsStrings.pagesOf(g.donePages, g.targetPages),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ]),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 14,
                      child: Stack(children: [
                        Container(decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(7))),
                        FractionallySizedBox(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: g.fraction,
                          child: Container(decoration: BoxDecoration(color: domainColor(g.goal.domain), borderRadius: BorderRadius.circular(7))),
                        ),
                        Align(
                          alignment: AlignmentDirectional(-1 + 2 * g.expectedFraction, 0),
                          child: Container(width: 2, color: cs.onSurface),
                        ),
                      ]),
                    ),
                  ]),
                ),
            ]),
    );
  }
}

// ------------------------------------------------------------------ 5. sleep adherence

class _SleepCard extends StatelessWidget {
  const _SleepCard({required this.d});
  final StatsData d;

  @override
  Widget build(BuildContext context) {
    final w = d.sleepWindow;
    final from = addDays(d.weekStart, 7 - 14);
    Widget child;
    if (!d.hasBedtimeTarget) {
      child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text(StatsStrings.sleepSetTargetHint),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () => context.go('/settings'),
          icon: const Icon(Icons.bedtime_outlined),
          label: const Text(StatsStrings.sleepSetTarget),
        ),
      ]);
    } else if (w.trackedNights == 0) {
      child = const _Empty(StatsStrings.sleepEmpty);
    } else {
      child = AdherenceChart(adherence: w, from: from, targetBedtime: d.targetBedtime, tolerance: d.bedtimeTolerance);
    }
    return _ChartCard(
        title: StatsStrings.sleepTitle,
        caption: d.bedtimeAnchored ? SleepStrings.adherenceAnchoredCaption : SleepStrings.adherenceChartCaption,
        child: child);
  }
}

// ------------------------------------------------------------------ 11. insights

class _InsightsCard extends StatelessWidget {
  const _InsightsCard({required this.d});
  final StatsData d;

  IconData _icon(InsightKind k) {
    switch (k) {
      case InsightKind.sleepLate:
        return Icons.bedtime_off_outlined;
      case InsightKind.sleepStreak:
        return Icons.local_fire_department_outlined;
      case InsightKind.goalBehind:
        return Icons.flag_outlined;
      case InsightKind.bestDay:
        return Icons.emoji_events_outlined;
      case InsightKind.idleFree:
        return Icons.hourglass_empty;
      case InsightKind.inbox:
        return Icons.lightbulb_outline;
      case InsightKind.commute:
        return Icons.directions_bus_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _ChartCard(
      title: StatsStrings.insightsTitle,
      child: d.insights.isEmpty
          ? const _Empty(StatsStrings.insightsEmpty)
          : Column(children: [
              for (final i in d.insights)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(_icon(i.kind), size: 20, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(i.text)),
                  ]),
                ),
            ]),
    );
  }
}
