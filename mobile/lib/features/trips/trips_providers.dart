// OWNER: Member 5
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'trip_logic.dart';

final tripsProvider = StreamProvider<List<Trip>>((ref) => repoOf<Trip>().watch());
final tripPlacesProvider = StreamProvider<List<Place>>((ref) => repoOf<Place>().watch());

final tripRoutinesProvider = StreamProvider<List<Routine>>((ref) => repoOf<Routine>().watch());

final routeStatsProvider = Provider<List<RouteStat>>((ref) => routeStats(ref.watch(tripsProvider).valueOrNull ?? const []));

/// placeId -> name
final placeNamesProvider = Provider<Map<String, String>>((ref) {
  final places = ref.watch(tripPlacesProvider).valueOrNull ?? const <Place>[];
  return {for (final p in places) p.id: p.name};
});
