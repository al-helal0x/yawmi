// OWNER: Member 5. Routes of contracts/habits.md: /habits and below.
import 'package:go_router/go_router.dart';
import 'habit_detail_page.dart';
import 'habits_month_page.dart';
import 'habits_page.dart';

final List<RouteBase> habitsRoutes = [
  GoRoute(path: '/habits', builder: (c, s) => const HabitsPage()),
  // Before '/habits/:id', so that "month" is not read as an id.
  GoRoute(path: '/habits/month', builder: (c, s) => const HabitsMonthPage()),
  GoRoute(path: '/habits/:id', builder: (c, s) => HabitDetailPage(habitId: s.pathParameters['id']!)),
];
