// OWNER: Member 2 — desktop/tablet navigation (shown from the md breakpoint up).
import { NavLink } from 'react-router-dom';
import { isDemo } from '@/shared/lib/env';
import { NAV_ITEMS } from './nav';
import { strings } from './strings';

export default function Sidebar() {
  return (
    <nav aria-label={strings.mainNav} className="hidden w-56 shrink-0 flex-col border-s border-slate-100 bg-surface p-3 md:flex">
      <div className="mb-4 flex items-center gap-2 px-2 pt-1">
        <img src="/icon-192.png" alt="" className="h-8 w-8 rounded-lg" />
        <span className="text-lg font-bold text-brand">{strings.appName}</span>
      </div>
      <ul className="space-y-1">
        {NAV_ITEMS.map(({ to, label, icon: Icon }) => (
          <li key={to}>
            <NavLink
              to={to}
              className={({ isActive }) =>
                `flex items-center gap-3 rounded-xl px-3 py-2 text-sm transition ${isActive ? 'bg-brand text-white font-medium' : 'text-ink hover:bg-brand-light'}`
              }
            >
              <Icon size={18} aria-hidden />
              <span>{label}</span>
            </NavLink>
          </li>
        ))}
      </ul>
      {isDemo && (
        <div className="mt-auto rounded-xl bg-amber-50 p-3 text-xs text-amber-800">
          <div className="font-medium">{strings.demoBadge}</div>
          <div>{strings.demoBadgeHint}</div>
        </div>
      )}
    </nav>
  );
}
