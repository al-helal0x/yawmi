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
      className={`flex min-h-12 min-w-[60px] items-center justify-center rounded-xl px-2 text-[13px] ${section.id === active ? 'bg-brand-light font-bold text-brand' : 'text-muted'}`}
    >
      <span>{section.label}</span>
    </Link>
  );

  return (
    <nav aria-label={strings.mainNav} className="fixed inset-x-0 bottom-0 z-50 flex items-center justify-around border-t border-track bg-surface px-1 pt-2 pb-[calc(12px+env(safe-area-inset-bottom))] md:hidden">
      {SECTIONS.slice(0, 2).map(item)}
        <button type="button" onClick={onAdd} aria-label={strings.add.open} aria-haspopup="dialog"
          className="flex h-14 w-14 items-center justify-center rounded-full bg-brand text-white">
          <Plus size={26} aria-hidden />
        </button>
      {SECTIONS.slice(2).map(item)}
    </nav>
  );
}
