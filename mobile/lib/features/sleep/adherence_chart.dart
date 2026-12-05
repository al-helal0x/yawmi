// OWNER: Member 5. Chart #5 of dashboard_spec: actual bedtime per night as dots over a coloured tolerance band.
// y = deviation from the target in minutes (the axis is labelled with the clock time); green dot = met, red = missed.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'sleep_adherence.dart';
import 'sleep_strings.dart';

class AdherenceChart extends StatelessWidget {
  const AdherenceChart({
    super.key,
    required this.adherence,
    required this.from,
    this.targetBedtime,
    required this.tolerance,
    this.days = 14,
    this.height = 190,
    this.emptyText = SleepStrings.adherenceEmpty,
  });

  final Adherence adherence;
  /// Local date of the first of the [days] nights shown on the x axis.
  final DateTime from;
  /// Fixed bedtime clock for the axis labels. null (prayer-anchored target) => the axis shows minutes (+/-).
  final String? targetBedtime;
  final int tolerance;
  final int days;
  final double height;
  final String emptyText;

  static const _met = Color(0xFF16A34A);
  static const _missed = Color(0xFFDC2626);
  static const _band = Color(0x2616A34A);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final nights = adherence.nights.where((n) => n.bedtimeDevMin != null).toList();
    if (nights.isEmpty) {
      return SizedBox(height: height * 0.5, child: Center(child: Text(emptyText, textAlign: TextAlign.center)));
    }
    final start = DateTime(from.year, from.month, from.day);
    double xOf(NightAdherence n) {
      final d = DateTime.parse(n.nightDate);
      return DateTime(d.year, d.month, d.day).difference(start).inDays.toDouble();
    }

    final devs = nights.map((n) => n.bedtimeDevMin!).toList();
    var lo = devs.reduce((a, b) => a < b ? a : b);
    var hi = devs.reduce((a, b) => a > b ? a : b);
    if (lo > -tolerance) lo = -tolerance;
    if (hi < tolerance) hi = tolerance;
    final minY = ((lo - 20) / 30).floor() * 30.0;
    final maxY = ((hi + 20) / 30).ceil() * 30.0;

    final spots = [for (final n in nights) FlSpot(xOf(n), n.bedtimeDevMin!.toDouble())];
    final byX = {for (final n in nights) xOf(n): n};

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (days - 1).toDouble(),
          minY: minY,
          maxY: maxY,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          rangeAnnotations: RangeAnnotations(horizontalRangeAnnotations: [
            HorizontalRangeAnnotation(y1: -tolerance.toDouble(), y2: tolerance.toDouble(), color: _band),
          ]),
          extraLinesData: ExtraLinesData(horizontalLines: [
            HorizontalLine(y: 0, color: cs.outline, strokeWidth: 1, dashArray: [4, 4]),
          ]),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: 60,
                getTitlesWidget: (v, meta) => Text(
                  targetBedtime == null ? '${v.round() > 0 ? '+' : ''}${v.round()}' : clockAfter(targetBedtime!, v.round()),
                  style: const TextStyle(fontSize: 10),
                  textDirection: TextDirection.ltr,
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: 2,
                getTitlesWidget: (v, meta) {
                  final d = DateTime(start.year, start.month, start.day + v.round());
                  return Padding(padding: const EdgeInsets.only(top: 4), child: Text('${d.day}', style: const TextStyle(fontSize: 10)));
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (touched) => [
                for (final t in touched)
                  () {
                    final n = byX[t.x];
                    if (n == null) return null;
                    final dev = n.bedtimeDevMin!;
                    return LineTooltipItem(
                      SleepStrings.tooltip(n.nightDate, '${n.sleepStart.hour.toString().padLeft(2, '0')}:${n.sleepStart.minute.toString().padLeft(2, '0')}', dev),
                      const TextStyle(color: Colors.white, fontSize: 12),
                    );
                  }(),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: false,
              barWidth: 1.5,
              color: cs.outline,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, bar, index) {
                  final met = byX[spot.x]?.bedtimeMet == true;
                  return FlDotCirclePainter(radius: 5, color: met ? _met : _missed, strokeWidth: 1.5, strokeColor: Colors.white);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
