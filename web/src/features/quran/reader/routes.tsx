// Member 3 (phase 4, round H) — mounted through features/quran/library/routes.tsx (the global router is the manager's).
import type { RouteObject } from 'react-router-dom';
import AboutTextPage from './AboutTextPage';
import QuranReaderPage from './QuranReaderPage';

export const quranReaderRoutes: RouteObject[] = [
  { path: '/quran/read', element: <QuranReaderPage /> },
  { path: '/quran/read/about', element: <AboutTextPage /> },
];
