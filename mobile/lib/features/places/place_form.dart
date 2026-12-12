// OWNER: Member 5. Create/edit a place: name, kind, radius, and "use my current location".
import 'package:flutter/material.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'geofence_service.dart';
import 'place_venue.dart';
import 'places_providers.dart';
import 'places_strings.dart';

Future<void> showPlaceForm(BuildContext context, {Place? place, double? lat, double? lng}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PlaceForm(place: place, lat: lat, lng: lng),
  );
}

class _PlaceForm extends StatefulWidget {
  const _PlaceForm({this.place, this.lat, this.lng});
  final Place? place;
  final double? lat;
  final double? lng;
  @override
  State<_PlaceForm> createState() => _PlaceFormState();
}

class _PlaceFormState extends State<_PlaceForm> {
  late final TextEditingController _name = TextEditingController(text: widget.place?.name ?? '');
  late final TextEditingController _note = TextEditingController(text: widget.place?.note ?? '');
  late final TextEditingController _lat =
      TextEditingController(text: (widget.place?.latitude ?? widget.lat)?.toString() ?? '');
  late final TextEditingController _lng =
      TextEditingController(text: (widget.place?.longitude ?? widget.lng)?.toString() ?? '');
  late PlaceKind _kind = widget.place?.kind ?? PlaceKind.other;
  late String? _venue = normalizePrayerVenue(widget.place?.prayerVenue);
  late double _radius = (widget.place?.radiusM ?? 150).toDouble().clamp(50, 500);
  String? _status;
  String? _nameErr;
  String? _coordsErr;
  bool _locating = false;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    _lat.dispose();
    _lng.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _status = PlacesStrings.locating;
    });
    // permission only: using the current location for a place must not start background monitoring
    final access = await ensureLocationAccess(request: true);
    String msg;
    if (access != LocationAccess.granted) {
      msg = locationAccessMessage(access);
    } else {
      final pos = await currentPosition();
      if (pos == null) {
        msg = PlacesStrings.locationFailed;
      } else {
        _lat.text = pos.latitude.toStringAsFixed(6);
        _lng.text = pos.longitude.toStringAsFixed(6);
        _coordsErr = null;
        msg = PlacesStrings.located;
      }
    }
    if (!mounted) return;
    setState(() {
      _locating = false;
      _status = msg;
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    final badCoords = lat == null || lng == null || lat < -90 || lat > 90 || lng < -180 || lng > 180;
    setState(() {
      _nameErr = name.isEmpty ? PlacesStrings.nameRequired : null;
      _coordsErr = badCoords ? PlacesStrings.coordsInvalid : null;
    });
    if (name.isEmpty || badCoords) return;
    final note = _note.text.trim();
    final p = widget.place;
    if (p == null) {
      await repoOf<Place>().upsert(Place.create(
        name: name,
        kind: _kind,
        latitude: lat,
        longitude: lng,
        radiusM: _radius.round(),
        note: note.isEmpty ? null : note,
        prayerVenue: normalizePrayerVenue(_venue),
      ));
    } else {
      await repoOf<Place>().upsert(p.copyWithJson({
        'name': name,
        'kind': _kind.wire,
        'latitude': lat,
        'longitude': lng,
        'radius_m': _radius.round(),
        'note': note.isEmpty ? null : note,
        'prayer_venue': normalizePrayerVenue(_venue),
      }));
    }
    await clearPendingUnknownPlace();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(PlacesStrings.deleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(PlacesStrings.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(PlacesStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await repoOf<Place>().softDelete(widget.place!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.place == null ? PlacesStrings.add : PlacesStrings.edit, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: PlacesStrings.fieldName, errorText: _nameErr, border: border),
            ),
            const SizedBox(height: 12),
            const Text(PlacesStrings.fieldKind),
            Wrap(spacing: 6, children: [
              for (final k in PlaceKind.values)
                ChoiceChip(label: Text(k.labelAr), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
            ]),
            const SizedBox(height: 12),
            const Text(PlacesStrings.fieldVenue),
            Wrap(spacing: 6, children: [
              for (final v in kPlaceVenueChoices)
                ChoiceChip(label: Text(PlacesStrings.venueLabel(v)), selected: _venue == v, onSelected: (_) => setState(() => _venue = v)),
            ]),
            const SizedBox(height: 12),
            Text('${PlacesStrings.fieldRadius}: ${PlacesStrings.radius(_radius.round())}'),
            Slider(value: _radius, min: 50, max: 500, divisions: 18, onChanged: (v) => setState(() => _radius = v)),
            OutlinedButton.icon(
              onPressed: _locating ? null : _locate,
              icon: const Icon(Icons.my_location),
              label: const Text(PlacesStrings.useMyLocation),
            ),
            if (_status != null)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(_status!, style: Theme.of(context).textTheme.bodySmall)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _lat,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: PlacesStrings.fieldLat, border: border),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _lng,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: PlacesStrings.fieldLng, border: border),
                ),
              ),
            ]),
            if (_coordsErr != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_coordsErr!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 12),
            TextField(controller: _note, decoration: const InputDecoration(labelText: PlacesStrings.fieldNote, border: border)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text(PlacesStrings.save)),
            if (widget.place != null)
              TextButton(
                onPressed: _delete,
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                child: const Text(PlacesStrings.delete),
              ),
          ],
        ),
      ),
    );
  }
}
