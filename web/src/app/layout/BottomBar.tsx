// OWNER: Member 2 — phone navigation (below the md breakpoint): 4 primary tabs + «المزيد» sheet.
import { useEffect, useState } from 'react';
import { NavLink, useLocation } from 'react-router-dom';
import { Ellipsis, X } from 'lucide-react';
import { MORE_ITEMS, PRIMARY_ITEMS } from './nav';
import { strings } from './strings';

export default function BottomBar() {
  const [open, setOpen] = useState(false);
  const { pathname } = useLocation();
  useEffect(() => setOpen(false), [pathname]);
  const moreActive = MORE_ITEMS.some((i) => pathname.startsWith(i.to));

  return (
    <>
      {open && (
        <div className="fixed inset-0 z-40 md:hidden" role="dialog" aria-modal="true" aria-label={strings.moreTitle}>
          <button className="absolute inset-0 bg-black/30" aria-label={strings.close} onClick={() => setOpen(false)} />
          <div className="absolute inset-x-0 bottom-0 rounded-t-2xl bg-surface p-4 pb-20 shadow-xl">
            <div className="mb-3 flex items-center justify-between">
              <span className="font-bold">{strings.moreTitle}</span>
              <button aria-label={strings.close} onClick={() => setOpen(false)} className="rounded-lg p-1 text-muted hover:bg-slate-100"><X size={20} /></button>
            </div>
            <ul className="grid grid-cols-3 gap-2">
              {MORE_ITEMS.map(({ to, label, icon: Icon }) => (
                <li key={to}>
                  <NavLink
                    to={to}
                    className={({ isActive }) => `flex flex-col items-center gap-1 rounded-xl p-3 text-xs ${isActive ? 'bg-brand text-white' : 'bg-canvas text-ink'}`}
                  >
                    <Icon size={22} aria-hidden />
                    <span>{label}</span>
                  </NavLink>
                </li>
              ))}
            </ul>
          </div>
        </div>
      )}
      <nav aria-label={strings.mainNav} className="fixed inset-x-0 bottom-0 z-50 flex border-t border-slate-200 bg-surface pb-[env(safe-area-inset-bottom)] md:hidden">
        {PRIMARY_ITEMS.map(({ to, label, icon: Icon }) => (
          <NavLink
            key={to}
            to={to}
            className={({ isActive }) => `flex flex-1 flex-col items-center gap-0.5 py-2 text-[11px] ${isActive ? 'font-medium text-brand' : 'text-muted'}`}
          >
            <Icon size={20} aria-hidden />
            <span>{label}</span>
          </NavLink>
        ))}
        <button
          onClick={() => setOpen((v) => !v)}
          aria-expanded={open}
          className={`flex flex-1 flex-col items-center gap-0.5 py-2 text-[11px] ${moreActive || open ? 'font-medium text-brand' : 'text-muted'}`}
        >
          <Ellipsis size={20} aria-hidden />
          <span>{strings.more}</span>
        </button>
      </nav>
    </>
  );
}
