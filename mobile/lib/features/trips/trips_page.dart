// OWNER: Member 5. Trips list, per-route average duration, tracking switch, manual add/edit.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../places/geofence_service.dart' show locationAccessMessage, LocationAccess;
import 'trip_consent.dart';
import 'trip_form.dart';
import 'trip_tracker.dart';
import 'trips_providers.dart';
import 'trips_strings.dart';

class TripsPage extends ConsumerStatefulWidget {
  const TripsPage({super.key});
  @override
  ConsumerState<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends ConsumerState<TripsPage> {
  bool _tracking = false;
  String? _trackingMsg;

  @override
  void initState() {
    super.initState();
    isTripTrackingEnabled().then((v) {
      if (mounted) setState(() => _tracking = v);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAskConsent());
  }

  /// First open only: explain location + battery and ask. Nothing is switched on without a tap on «تفعيل».
  Future<void> _maybeAskConsent() async {
    final enabled = await isTripTrackingEnabled();
    final prompted = await hasPromptedTracking();
    if (!mounted || !shouldPromptTracking(enabled: enabled, prompted: prompted)) return;
    await markTrackingPrompted(); // asked once, whatever the answer
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text(TripsStrings.consentTitle),
        content: const SingleChildScrollView(child: Text(TripsStrings.consentBody)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(TripsStrings.consentLater)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(TripsStrings.consentEnable)),
        ],
      ),
    );
    if (ok == true && mounted) await _toggle(true);
  }

  Future<void> _toggle(bool v) async {
    setState(() => _tracking = v);
    final access = await setTripTrackingEnabled(v);
    final denied = v && access != LocationAccess.granted;
    if (denied) await setTripTrackingEnabled(false);
    if (!mounted) return;
    setState(() {
      _tracking = denied ? false : v;
      _trackingMsg = denied ? locationAccessMessage(access) : null;
    });
  }

  String _fmt(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}-${two(l.month)}-${two(l.day)}  ${two(l.hour)}:${two(l.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(tripsProvider);
    final names = ref.watch(placeNamesProvider);
    final stats = ref.watch(routeStatsProvider);
    final places = ref.watch(tripPlacesProvider).valueOrNull ?? const <Place>[];
    final routines = ref.watch(tripRoutinesProvider).valueOrNull ?? const <Routine>[];
    final cs = Theme.of(context).colorScheme;
    String nameOf(String? id) => id == null ? TripsStrings.unknownPlace : (names[id] ?? TripsStrings.unknownPlace);

    return Scaffold(
      appBar: AppBar(
        title: const Text(TripsStrings.title),
        actions: [
          IconButton(tooltip: TripsStrings.add, icon: const Icon(Icons.add), onPressed: () => showTripForm(context, places: places, routines: routines, trips: trips.valueOrNull ?? const <Trip>[])),
        ],
      ),
      body: trips.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (all) {
          final list = [...all]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
            children: [
              Card(
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: Column(children: [
                  SwitchListTile(
                    title: const Text(TripsStrings.tracking),
                    subtitle: Text(places.length < 2 ? TripsStrings.trackingNeedsPlaces : TripsStrings.trackingHint),
                    value: _tracking,
                    onChanged: _toggle,
                  ),
                  if (_trackingMsg != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(_trackingMsg!, style: TextStyle(color: cs.error)),
                    ),
                ]),
              ),
              if (stats.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(TripsStrings.averages, style: Theme.of(context).textTheme.titleSmall),
                for (final s in stats)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.route_outlined),
                    title: Text(TripsStrings.route(nameOf(s.fromId), nameOf(s.toId))),
                    trailing: Text(TripsStrings.avg(s.avgMin, s.count)),
                  ),
              ],
              const SizedBox(height: 12),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: Column(children: [
                    Icon(Icons.directions_bus_outlined, size: 56, color: cs.outline),
                    const SizedBox(height: 12),
                    Text(TripsStrings.emptyTitle, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    const Text(TripsStrings.emptyHint, textAlign: TextAlign.center),
                  ]),
                ),
              for (final t in list)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  child: ListTile(
                    onTap: () => showTripForm(context, trip: t, places: places, routines: routines, trips: all),
                    leading: Icon(t.source == TripSource.auto ? Icons.gps_fixed : Icons.edit_road),
                    title: Text(TripsStrings.route(nameOf(t.fromPlaceId), nameOf(t.toPlaceId))),
                    subtitle: Text('${_fmt(t.startedAt)} · ${t.source == TripSource.auto ? TripsStrings.auto : TripsStrings.manual}'),
                    trailing: Text(t.durationMin == null ? '' : TripsStrings.minutes(t.durationMin!)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
