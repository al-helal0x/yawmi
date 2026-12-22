// OWNER: Member 2 — app shell: Sidebar (≥ md) / BottomBar (< md), <Outlet/>, and the quick-capture host.
import { Outlet, useLocation } from 'react-router-dom';
import { QuickCaptureHost } from '@/features/ideas/QuickCapture';
import Sidebar from './Sidebar';
import BottomBar from './BottomBar';
import ErrorBoundary from './ErrorBoundary';
import ConnectionBanner from './ConnectionBanner';

export default function AppShell() {
  const { pathname } = useLocation();
  return (
    <div className="flex h-full flex-col md:flex-row">
      <Sidebar />
      <main className="min-h-0 flex-1 overflow-y-auto p-4 pb-24 md:p-6 md:pb-6">
        <div className="mx-auto w-full max-w-5xl space-y-3">
          <ConnectionBanner />
          <ErrorBoundary key={pathname}>
            <Outlet />
          </ErrorBoundary>
        </div>
      </main>
      <BottomBar />
      <QuickCaptureHost />
    </div>
  );
}
