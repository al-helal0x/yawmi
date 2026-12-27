// OWNER: Member 5. Routes of contracts/habits.md: /habits and below.
import 'package:go_router/go_router.dart';
import 'habit_detail_page.dart';
import 'habits_month_page.dart';
import 'habits_page.dart';
import 'routine_page.dart';
import 'routines_page.dart';
import 'review_page.dart';
import 'week_stats_page.dart';
import 'year_page.dart';

final List<RouteBase> habitsRoutes = [
  GoRoute(path: '/habits', builder: (c, s) => const HabitsPage()),
  // Before '/habits/:id', so that "month" is not read as an id.
  GoRoute(path: '/habits/month', builder: (c, s) => const HabitsMonthPage()),
  GoRoute(path: '/habits/routines', builder: (c, s) => const RoutinesPage()),
  GoRoute(path: '/habits/routines/:id', builder: (c, s) => RoutinePage(listId: s.pathParameters['id']!)),
  GoRoute(path: '/habits/year', builder: (c, s) => const YearPage()),
  GoRoute(path: '/habits/review', builder: (c, s) => const ReviewPage()),
  GoRoute(path: '/habits/week-stats', builder: (c, s) => const WeekStatsPage()),
  GoRoute(path: '/habits/:id', builder: (c, s) => HabitDetailPage(habitId: s.pathParameters['id']!)),
];
