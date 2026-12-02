// OWNER: Member 5. Route: /trips (mobile only)
import 'package:go_router/go_router.dart';
import 'trips_page.dart';

final List<RouteBase> tripsRoutes = [
  GoRoute(path: '/trips', builder: (c, s) => const TripsPage()),
];
