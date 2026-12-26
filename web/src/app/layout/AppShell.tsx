// OWNER: Member 2 — app shell: Sidebar (≥ md) / BottomBar (< md), section tabs, <Outlet/>, the (+) menu and the quick-capture host.
import { useCallback, useEffect, useState } from 'react';
import { Link, Outlet, useLocation } from 'react-router-dom';
import { Settings } from 'lucide-react';
import { QuickCaptureHost } from '@/features/ideas/QuickCapture';
import Sidebar from './Sidebar';
import BottomBar from './BottomBar';
import SectionTabs from './SectionTabs';
import AddMenu from './AddMenu';
import ErrorBoundary from './ErrorBoundary';
import ConnectionBanner from './ConnectionBanner';
import { rememberTab } from './nav';
import { strings } from './strings';

export default function AppShell() {
  const { pathname } = useLocation();
  const [adding, setAdding] = useState(false);
  const openAdd = useCallback(() => setAdding(true), []);
  const closeAdd = useCallback(() => setAdding(false), []);
  useEffect(() => setAdding(false), [pathname]);
  // Recorded during render (idempotent) so the bars below link to the up-to-date tab.
  rememberTab(pathname);

  return (
    <div className="flex h-full flex-col md:flex-row">
      <Sidebar onAdd={openAdd} />
      <main className="min-h-0 flex-1 overflow-y-auto p-4 pb-24 md:p-6 md:pb-6">
        <div className="mx-auto w-full max-w-5xl space-y-3">
          <ConnectionBanner />
          {pathname === '/today' && (
            <div className="flex justify-end">
              <Link to="/settings" aria-label={strings.settings} title={strings.settings}
                className="flex h-11 w-11 items-center justify-center rounded-xl text-muted hover:bg-brand-light">
                <Settings size={20} aria-hidden />
              </Link>
            </div>
          )}
          <SectionTabs />
          <ErrorBoundary key={pathname}>
            <Outlet />
          </ErrorBoundary>
        </div>
      </main>
      <BottomBar onAdd={openAdd} />
      {adding && <AddMenu onClose={closeAdd} />}
      <QuickCaptureHost />
    </div>
  );
}
