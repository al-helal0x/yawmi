// OWNER: Member 2 — app shell: Sidebar (≥ md) / BottomBar (< md), section tabs, <Outlet/>, the (+) menu and the quick-capture host.
import { useCallback, useEffect, useState } from 'react';
import { Outlet, useLocation } from 'react-router-dom';
import { QuickCaptureHost } from '@/features/ideas/QuickCapture';
import Sidebar from './Sidebar';
import BottomBar from './BottomBar';
import SectionTabs from './SectionTabs';
import AddMenu from './AddMenu';
import ErrorBoundary from './ErrorBoundary';
import ConnectionBanner from './ConnectionBanner';
import { SECTIONS, rememberTab, sectionFor, tabFor } from './nav';

export default function AppShell() {
  const { pathname } = useLocation();
  const [adding, setAdding] = useState(false);
  const openAdd = useCallback(() => setAdding(true), []);
  const closeAdd = useCallback(() => setAdding(false), []);
  useEffect(() => setAdding(false), [pathname]);
  // The mushaf (contracts/mushaf.md) draws its own bars: no section title, tabs or bottom bar.
  const reading = pathname === '/quran/read';
  // Recorded during render (idempotent) so the bars below link to the up-to-date tab.
  rememberTab(pathname);
  const section = SECTIONS.find((x) => x.id === sectionFor(pathname));
  // The recitation session and the surah page are focused screens (09, 10): no section title or tabs.
  // contracts/hifz_daily.md §0: these screens have their own title and back button.
  const hifz = ['/quran/add', '/quran/mistakes', '/quran/quiz'].includes(pathname);
  const focused = reading || hifz || pathname === '/quran/today' || pathname.startsWith('/quran/surah/');
  const title = !focused && section && section.tabs.length > 0 ? section.label : null;
  // On a tab's own page the section title replaces the page heading; the page's actions stay.
  const isTabRoot = title !== null && tabFor(pathname) === pathname;

  return (
    <div className="flex h-full flex-col md:flex-row">
      <Sidebar onAdd={openAdd} />
      <main className={`min-h-0 flex-1 overflow-y-auto p-4 md:p-6 md:pb-6 ${reading || hifz ? '' : 'pb-24'}`}>
        <div className="mx-auto w-full max-w-5xl space-y-3">
          <ConnectionBanner />
          {title && <h1 className="text-[22px] font-bold leading-[26px]">{title}</h1>}
          {!focused && <SectionTabs />}
          <div className={isTabRoot ? '[&_h1]:hidden [&_h1+div]:ms-auto' : undefined}>
            <ErrorBoundary key={pathname}>
              <Outlet />
            </ErrorBoundary>
          </div>
        </div>
      </main>
      {!reading && !hifz && <BottomBar onAdd={openAdd} />}
      {adding && <AddMenu onClose={closeAdd} />}
      <QuickCaptureHost />
    </div>
  );
}
