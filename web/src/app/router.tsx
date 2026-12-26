// OWNER: Manager (do not edit). Every feature exports a `RouteObject[]` from its routes.tsx.
import { createBrowserRouter, Navigate, type RouteObject } from 'react-router-dom';
import AppShell from '@/app/layout/AppShell';
import RequireAuth from '@/features/auth/RequireAuth';
import { authRoutes } from '@/features/auth/routes';
import { scheduleRoutes } from '@/features/schedule/routes';
import { settingsRoutes } from '@/features/settings/routes';
import { ideasRoutes } from '@/features/ideas/routes';
import { goalsRoutes } from '@/features/goals/routes';
import { journalRoutes } from '@/features/journal/routes';
import { reportsRoutes } from '@/features/reports/routes';
import { placesRoutes } from '@/features/places/routes';
import { sleepRoutes } from '@/features/sleep/routes';
import { quranLibraryRoutes } from '@/features/quran/library/routes';
import { quranWardRoutes } from '@/features/quran/ward/routes';
import { habitsRoutes } from '@/features/habits/routes';

const protectedChildren: RouteObject[] = [
  { index: true, element: <Navigate to="/today" replace /> },
  ...scheduleRoutes,
  ...ideasRoutes,
  ...goalsRoutes,
  ...journalRoutes,
  ...reportsRoutes,
  ...placesRoutes,
  ...sleepRoutes,
  ...quranLibraryRoutes,
  ...quranWardRoutes,
  ...habitsRoutes,
  ...settingsRoutes,
];

export const router = createBrowserRouter([
  ...authRoutes, // public: /login
  { path: '/', element: <RequireAuth><AppShell /></RequireAuth>, children: protectedChildren },
]);
