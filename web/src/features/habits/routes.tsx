// OWNER: Member 3 — routes of contracts/habits.md: /habits and below.
import type { RouteObject } from 'react-router-dom';
import HabitDetailPage from './HabitDetailPage';
import HabitsPage from './HabitsPage';
import MonthPage from './MonthPage';
import ReviewPage from './ReviewPage';
import RoutinePage from './RoutinePage';
import RoutinesPage from './RoutinesPage';
import WeekStatsPage from './WeekStatsPage';
import YearPage from './YearPage';

export const habitsRoutes: RouteObject[] = [
  { path: '/habits', element: <HabitsPage /> },
  { path: '/habits/month', element: <MonthPage /> },
  { path: '/habits/year', element: <YearPage /> },
  { path: '/habits/review', element: <ReviewPage /> },
  { path: '/habits/week-stats', element: <WeekStatsPage /> },
  { path: '/habits/routines', element: <RoutinesPage /> },
  { path: '/habits/routines/:id', element: <RoutinePage /> },
  { path: '/habits/:id', element: <HabitDetailPage /> },
];
