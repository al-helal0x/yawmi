// OWNER: Member 5. Route: /places
import 'package:go_router/go_router.dart';
import 'places_page.dart';

final List<RouteBase> placesRoutes = [
  GoRoute(path: '/places', builder: (c, s) => const PlacesPage()),
];
