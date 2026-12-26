// OWNER: Member 2 — desktop/tablet navigation (shown from the md breakpoint up).
import { Link, useLocation } from 'react-router-dom';
import { Plus, Settings } from 'lucide-react';
import { isDemo } from '@/shared/lib/env';
import { SECTIONS, sectionFor, sectionTarget, tabFor } from './nav';
import { strings } from './strings';

const row = 'flex min-h-11 items-center gap-3 rounded-xl px-3 py-2 text-sm transition';

export default function Sidebar({ onAdd }: { onAdd: () => void }) {
  const { pathname } = useLocation();
  const active = sectionFor(pathname);
  const current = tabFor(pathname);
  const onSettings = pathname === '/settings' || pathname.startsWith('/settings/');

  return (
    <nav aria-label={strings.mainNav} className="hidden w-56 shrink-0 flex-col border-s border-slate-100 bg-surface p-3 md:flex">
      <div className="mb-4 flex items-center gap-2 px-2 pt-1">
        <img src="/icon-192.png" alt="" className="h-8 w-8 rounded-lg" />
        <span className="text-lg font-bold text-brand">{strings.appName}</span>
      </div>
      <button type="button" onClick={onAdd} aria-haspopup="dialog" className="mb-3 flex min-h-11 items-center justify-center gap-2 rounded-xl bg-brand px-3 py-2 text-sm font-medium text-white hover:bg-brand-dark">
        <Plus size={18} aria-hidden />
        <span>{strings.add.open}</span>
      </button>
      <ul className="min-h-0 flex-1 space-y-2 overflow-y-auto">
        {SECTIONS.map((section) => (
          <li key={section.id}>
            <Link to={sectionTarget(section)} aria-current={section.id === active && section.tabs.length === 0 ? 'page' : undefined}
              className={`${row} font-medium ${section.id !== active ? 'text-ink hover:bg-brand-light' : section.tabs.length === 0 ? 'bg-brand text-white' : 'text-brand'}`}>
              <section.icon size={18} aria-hidden />
              <span>{section.label}</span>
            </Link>
            {section.tabs.length > 0 && (
              <ul className="space-y-1 ps-4">
                {section.tabs.map(({ to, label, icon: Icon }) => (
                  <li key={to}>
                    <Link to={to} aria-current={to === current ? 'page' : undefined}
                      className={`${row} ${to === current ? 'bg-brand text-white font-medium' : 'text-ink hover:bg-brand-light'}`}>
                      <Icon size={16} aria-hidden />
                      <span>{label}</span>
                    </Link>
                  </li>
                ))}
              </ul>
            )}
          </li>
        ))}
      </ul>
      <div className="space-y-2 pt-3">
        <Link to="/settings" aria-current={onSettings ? 'page' : undefined}
          className={`${row} ${onSettings ? 'bg-brand text-white font-medium' : 'text-ink hover:bg-brand-light'}`}>
          <Settings size={18} aria-hidden />
          <span>{strings.settings}</span>
        </Link>
        {isDemo && (
          <div className="rounded-xl bg-amber-50 p-3 text-xs text-amber-800">
            <div className="font-medium">{strings.demoBadge}</div>
            <div>{strings.demoBadgeHint}</div>
          </div>
        )}
      </div>
    </nav>
  );
}
