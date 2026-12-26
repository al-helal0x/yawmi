// OWNER: Manager (do not edit). Every feature exports `List<RouteBase> <name>Routes` from <name>_routes.dart.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'app_shell.dart'; // Member 4
import '../features/auth/auth_routes.dart';
import '../features/auth/auth_redirect.dart';
import '../features/schedule/schedule_routes.dart';
import '../features/settings/settings_routes.dart';
import '../features/ideas/ideas_routes.dart';
import '../features/goals/goals_routes.dart';
import '../features/journal/journal_routes.dart';
import '../features/places/places_routes.dart';
import '../features/trips/trips_routes.dart';
import '../features/sleep/sleep_routes.dart';
import '../features/stats/stats_routes.dart';
import '../features/quran/library/quran_library_routes.dart';
import '../features/quran/ward/quran_ward_routes.dart';
import '../features/habits/habits_routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/today',
    redirect: authRedirect, // Member 4: returns '/login' when signed out (never in demo mode)
    routes: [
      ...authRoutes, // /login
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          ...scheduleRoutes,
          ...ideasRoutes,
          ...goalsRoutes,
          ...journalRoutes,
          ...placesRoutes,
          ...tripsRoutes,
          ...sleepRoutes,
          ...statsRoutes,
          ...quranLibraryRoutes,
          ...quranWardRoutes,
          ...habitsRoutes,
          ...settingsRoutes,
        ],
      ),
    ],
    errorBuilder: (c, s) => const Scaffold(body: Center(child: Text('الصفحة غير موجودة'))),
  );
});
