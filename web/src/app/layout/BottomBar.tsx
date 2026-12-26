// OWNER: Member 2 — phone navigation (below the md breakpoint): اليوم · الجدول · (+) · أهدافي · دفتري.
import { Link, useLocation } from 'react-router-dom';
import { Plus } from 'lucide-react';
import { SECTIONS, sectionFor, sectionTarget, type Section } from './nav';
import { strings } from './strings';

export default function BottomBar({ onAdd }: { onAdd: () => void }) {
  const { pathname } = useLocation();
  const active = sectionFor(pathname);

  const item = (section: Section) => (
    <Link
      key={section.id}
      to={sectionTarget(section)}
      aria-current={section.id === active ? 'page' : undefined}
      className={`flex min-h-11 flex-1 flex-col items-center gap-0.5 py-2 text-[11px] ${section.id === active ? 'font-medium text-brand' : 'text-muted'}`}
    >
      <section.icon size={20} aria-hidden />
      <span>{section.label}</span>
    </Link>
  );

  return (
    <nav aria-label={strings.mainNav} className="fixed inset-x-0 bottom-0 z-50 flex items-center border-t border-slate-200 bg-surface pb-[env(safe-area-inset-bottom)] md:hidden">
      {SECTIONS.slice(0, 2).map(item)}
      <div className="flex flex-1 justify-center">
        <button type="button" onClick={onAdd} aria-label={strings.add.open} aria-haspopup="dialog"
          className="flex h-11 w-11 items-center justify-center rounded-full bg-brand text-white">
          <Plus size={24} aria-hidden />
        </button>
      </div>
      {SECTIONS.slice(2).map(item)}
    </nav>
  );
}
