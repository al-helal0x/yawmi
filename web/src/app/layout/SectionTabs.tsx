// OWNER: Member 2 — the current section's tabs, drawn by the shell above the page.
import { Link, useLocation } from 'react-router-dom';
import { SECTIONS, sectionFor, tabFor } from './nav';
import { strings } from './strings';

export default function SectionTabs() {
  const { pathname } = useLocation();
  const section = SECTIONS.find((x) => x.id === sectionFor(pathname));
  if (!section || section.tabs.length === 0) return null;
  const current = tabFor(pathname);
  return (
    <nav aria-label={strings.tabsNav} className="flex gap-1 overflow-x-auto border-b border-slate-200">
      {section.tabs.map(({ to, label }) => (
        <Link key={to} to={to} aria-current={to === current ? 'page' : undefined}
          className={`flex min-h-11 min-w-11 shrink-0 items-center justify-center border-b-2 px-4 text-sm ${to === current ? 'border-brand font-medium text-brand' : 'border-transparent text-muted'}`}>
          {label}
        </Link>
      ))}
    </nav>
  );
}
