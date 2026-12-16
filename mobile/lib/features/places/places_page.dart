// OWNER: Member 5. Places on an OpenStreetMap map (flutter_map) + list management.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'place_form.dart';
import 'places_providers.dart';
import 'places_strings.dart';

const _fallbackCenter = LatLng(24.7136, 46.6753);

class PlacesPage extends ConsumerStatefulWidget {
  const PlacesPage({super.key});
  @override
  ConsumerState<PlacesPage> createState() => _PlacesPageState();
}

class _PlacesPageState extends ConsumerState<PlacesPage> {
  final _map = MapController();
  LatLng? _settingsCenter;

  @override
  void initState() {
    super.initState();
    _loadSettingsCenter();
  }

  Future<void> _loadSettingsCenter() async {
    try {
      final s = await repoOf<UserSettings>().list();
      if (s.isNotEmpty && s.first.latitude != null && s.first.longitude != null && mounted) {
        setState(() => _settingsCenter = LatLng(s.first.latitude!, s.first.longitude!));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(placesProvider);
    final pending = ref.watch(pendingUnknownPlaceProvider).valueOrNull;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(PlacesStrings.title),
        actions: [
          IconButton(tooltip: PlacesStrings.add, icon: const Icon(Icons.add_location_alt_outlined), onPressed: () => showPlaceForm(context)),
        ],
      ),
      body: async.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (places) {
          final sorted = [...places]..sort((a, b) => a.name.compareTo(b.name));
          final center = sorted.isNotEmpty
              ? LatLng(sorted.first.latitude, sorted.first.longitude)
              : (_settingsCenter ?? _fallbackCenter);
          return Column(
            children: [
              if (pending != null)
                MaterialBanner(
                  content: const Text(PlacesStrings.unknownBanner),
                  leading: const Icon(Icons.place_outlined),
                  actions: [
                    TextButton(
                      onPressed: () async {
                        await showPlaceForm(context, lat: pending.lat, lng: pending.lon);
                        ref.invalidate(pendingUnknownPlaceProvider);
                      },
                      child: const Text(PlacesStrings.unknownAction),
                    ),
                    TextButton(
                      onPressed: () async {
                        await clearPendingUnknownPlace();
                        ref.invalidate(pendingUnknownPlaceProvider);
                      },
                      child: const Text(PlacesStrings.unknownDismiss),
                    ),
                  ],
                ),
              SizedBox(
                height: 240,
                child: FlutterMap(
                  mapController: _map,
                  options: MapOptions(initialCenter: center, initialZoom: 13),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.yawmi.yawmi',
                    ),
                    CircleLayer(circles: [
                      for (final p in sorted)
                        CircleMarker(
                          point: LatLng(p.latitude, p.longitude),
                          radius: p.radiusM.toDouble(),
                          useRadiusInMeter: true,
                          color: const Color(0x330F766E),
                          borderColor: const Color(0xFF0F766E),
                          borderStrokeWidth: 2,
                        ),
                    ]),
                    MarkerLayer(markers: [
                      for (final p in sorted)
                        Marker(
                          point: LatLng(p.latitude, p.longitude),
                          width: 40,
                          height: 40,
                          child: const Icon(Icons.location_on, color: Color(0xFFDC2626), size: 36),
                        ),
                    ]),
                    const RichAttributionWidget(
                      attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: sorted.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.place_outlined, size: 48, color: cs.outline),
                            const SizedBox(height: 8),
                            Text(PlacesStrings.emptyTitle, style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 4),
                            const Text(PlacesStrings.emptyHint, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () => showPlaceForm(context),
                              icon: const Icon(Icons.add),
                              label: const Text(PlacesStrings.add),
                            ),
                          ]),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 96),
                        itemCount: sorted.length,
                        itemBuilder: (_, i) {
                          final p = sorted[i];
                          return ListTile(
                            leading: const Icon(Icons.location_on_outlined),
                            title: Text(p.name),
                            subtitle: Text('${p.kind.labelAr} · ${PlacesStrings.radius(p.radiusM)}'),
                            onTap: () => _map.move(LatLng(p.latitude, p.longitude), 15),
                            trailing: IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => showPlaceForm(context, place: p),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
