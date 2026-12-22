// OWNER: Member 4. Prayer strip (6 times, the next prayer highlighted + countdown).
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/prayer/prayer_logic.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/theme.dart';
import 'prayer_strings.dart';

class PrayerStrip extends StatefulWidget {
  const PrayerStrip({super.key, required this.day, this.tomorrow});
  final PrayerDay day;

  /// Used for "next prayer" after Isha (tomorrow's Fajr).
  final PrayerDay? tomorrow;

  @override
  State<PrayerStrip> createState() => _PrayerStripState();
}

class _PrayerStripState extends State<PrayerStrip> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _time(PrayerName p) {
    switch (p) {
      case PrayerName.fajr:
        return widget.day.fajr;
      case PrayerName.sunrise:
        return widget.day.sunrise;
      case PrayerName.dhuhr:
        return widget.day.dhuhr;
      case PrayerName.asr:
        return widget.day.asr;
      case PrayerName.maghrib:
        return widget.day.maghrib;
      case PrayerName.isha:
        return widget.day.isha;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isToday = widget.day.date == '${_now.year.toString().padLeft(4, '0')}-${_now.month.toString().padLeft(2, '0')}-${_now.day.toString().padLeft(2, '0')}';
    final approx = isFallbackPrayer(widget.day);
    // No real times for the day: nothing is shown or extrapolated, only a neutral note (contract phase4_field §7).
    if (approx) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(Icons.mosque_outlined, color: scheme.onSurfaceVariant, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(PrayerStrings.unavailable, style: TextStyle(color: scheme.onSurfaceVariant))),
          ]),
        ),
      );
    }
    final next = isToday ? nextPrayer(widget.day, _now, tomorrow: widget.tomorrow) : null;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (next != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  const Icon(Icons.mosque_outlined, color: kBrand, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      PrayerStrings.inTime(next.name.labelAr, PrayerStrings.hoursMinutes(next.at.difference(_now).inMinutes.clamp(0, 24 * 60))),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ]),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final p in kPrayerStripOrder)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: next?.name == p && isToday ? kBrand : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(children: [
                        Text(
                          p.labelAr,
                          style: TextStyle(fontSize: 12, color: next?.name == p && isToday ? Colors.white : scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _time(p),
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: next?.name == p && isToday ? Colors.white : scheme.onSurface),
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
