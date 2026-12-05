// OWNER: Member 5. Manual add/edit of a trip.
import 'package:flutter/material.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'trip_prefill.dart';
import 'trips_strings.dart';

/// [routines] and [trips] feed rule P (prefilled duration for a new trip from A to B).
Future<void> showTripForm(BuildContext context,
    {Trip? trip, required List<Place> places, List<Routine> routines = const [], List<Trip> trips = const []}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _TripForm(trip: trip, places: places, routines: routines, trips: trips),
  );
}

class _TripForm extends StatefulWidget {
  const _TripForm({this.trip, required this.places, this.routines = const [], this.trips = const []});
  final Trip? trip;
  final List<Place> places;
  final List<Routine> routines;
  final List<Trip> trips;
  @override
  State<_TripForm> createState() => _TripFormState();
}

class _TripFormState extends State<_TripForm> {
  late String? _from = _valid(widget.trip?.fromPlaceId);
  late String? _to = _valid(widget.trip?.toPlaceId);
  late DateTime _start = (widget.trip?.startedAt ?? DateTime.now()).toLocal();
  late final TextEditingController _duration = TextEditingController(text: '${widget.trip?.durationMin ?? 30}');
  late final TextEditingController _notes = TextEditingController(text: widget.trip?.notes ?? '');
  String? _err;
  bool _durationTouched = false;
  String? _prefillNote;

  /// Rule P: a NEW trip gets its duration prefilled from the known route and the last trips; the user can overwrite it.
  void _applyPrefill() {
    if (widget.trip != null || _durationTouched) return;
    final p = tripPrefill(fromId: _from, toId: _to, routines: widget.routines, trips: widget.trips);
    setState(() {
      if (p == null) {
        _prefillNote = null;
        return;
      }
      _duration.text = '${p.minutes}';
      _prefillNote = p.fromRoutine && p.tripCount > 0
          ? TripsStrings.prefillFromBoth(p.tripCount)
          : p.fromRoutine
              ? TripsStrings.prefillFromRoutine
              : TripsStrings.prefillFromTrips(p.tripCount);
    });
  }

  String? _valid(String? id) => widget.places.any((p) => p.id == id) ? id : null;

  @override
  void dispose() {
    _duration.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(_start.year - 2),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_start));
    if (t == null || !mounted) return;
    setState(() => _start = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _save() async {
    final m = int.tryParse(_duration.text.trim());
    if (m == null || m <= 0) {
      setState(() => _err = TripsStrings.durationInvalid);
      return;
    }
    final end = _start.add(Duration(minutes: m));
    final notes = _notes.text.trim();
    final t = widget.trip;
    if (t == null) {
      await repoOf<Trip>().upsert(Trip.create(
        fromPlaceId: _from,
        toPlaceId: _to,
        startedAt: _start.toUtc(),
        endedAt: end.toUtc(),
        durationMin: m,
        source: TripSource.manual,
        notes: notes.isEmpty ? null : notes,
      ));
    } else {
      await repoOf<Trip>().upsert(t.copyWithJson({
        'from_place_id': _from,
        'to_place_id': _to,
        'started_at': _start.toUtc().toIso8601String(),
        'ended_at': end.toUtc().toIso8601String(),
        'duration_min': m,
        'notes': notes.isEmpty ? null : notes,
      }));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(TripsStrings.deleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(TripsStrings.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(TripsStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await repoOf<Trip>().softDelete(widget.trip!.id);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _placeDropdown(String label, String? value, ValueChanged<String?> onChanged) {
    return Row(children: [
      SizedBox(width: 48, child: Text(label)),
      Expanded(
        child: DropdownButton<String?>(
          isExpanded: true,
          value: value,
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text(TripsStrings.unknownPlace)),
            for (final p in widget.places) DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
          ],
          onChanged: onChanged,
        ),
      ),
    ]);
  }

  String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}  ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.trip == null ? TripsStrings.add : TripsStrings.edit, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _placeDropdown(TripsStrings.fieldFrom, _from, (v) {
              setState(() => _from = v);
              _applyPrefill();
            }),
            _placeDropdown(TripsStrings.fieldTo, _to, (v) {
              setState(() => _to = v);
              _applyPrefill();
            }),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: const Text(TripsStrings.fieldStart),
              subtitle: Text(_fmt(_start)),
              onTap: _pickStart,
            ),
            TextField(
              controller: _duration,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {
                _durationTouched = true;
                _prefillNote = null;
              }),
              decoration: InputDecoration(
                labelText: TripsStrings.fieldDuration,
                errorText: _err,
                helperText: _prefillNote,
                border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(
                labelText: TripsStrings.fieldNotes,
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text(TripsStrings.save)),
            if (widget.trip != null)
              TextButton(
                onPressed: _delete,
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                child: const Text(TripsStrings.delete),
              ),
          ],
        ),
      ),
    );
  }
}
