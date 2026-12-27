// OWNER: Member 3 — routes of contracts/habits.md: /habits and below.
import type { RouteObject } from 'react-router-dom';
import HabitDetailPage from './HabitDetailPage';
import HabitsPage from './HabitsPage';
import MonthPage from './MonthPage';

export const habitsRoutes: RouteObject[] = [
  { path: '/habits', element: <HabitsPage /> },
  { path: '/habits/month', element: <MonthPage /> },
  { path: '/habits/:id', element: <HabitDetailPage /> },
];
