// Member 3 — idea card used in the inbox list.
import { Link } from 'react-router-dom';
import { Pin, PinOff, Link2, Bell } from 'lucide-react';
import { IdeaKindLabelAr, IdeaStatusLabelAr, IdeaStatusValues, type IdeaStatus } from '@/shared/types/enums';
import type { Idea } from '@/shared/types/entities';
import { Card } from '@/shared/ui';
import { strings as s } from './strings';

export interface IdeaCardProps {
  idea: Idea;
  onTogglePin?: (idea: Idea) => void;
  onCyclePriority?: (idea: Idea) => void;
  onStatusChange?: (idea: Idea, status: IdeaStatus) => void;
}

const priorityColor = ['text-slate-300', 'text-sky-500', 'text-amber-500', 'text-red-500'];

export default function IdeaCard({ idea, onTogglePin, onCyclePriority, onStatusChange }: IdeaCardProps) {
  const p = Math.min(3, Math.max(0, idea.priority));
  return (
    <Card className={idea.pinned ? 'border-accent' : ''}>
      <div className="flex items-start justify-between gap-2">
        <Link to={`/ideas/${idea.id}`} className="min-w-0 flex-1">
          <div className="truncate font-medium hover:text-brand">{idea.title}</div>
          {idea.body && <p className="mt-1 line-clamp-2 text-sm text-muted">{idea.body}</p>}
        </Link>
        <div className="flex shrink-0 items-center gap-1">
          <button type="button" onClick={() => onCyclePriority?.(idea)} title={`${s.priority}: ${s.priorityNames[p]}`} aria-label={`${s.priority}: ${s.priorityNames[p]}`}
            className={`rounded-lg px-1.5 text-lg leading-none hover:bg-slate-100 ${priorityColor[p]}`}>
            {'!'.repeat(Math.max(1, p))}
          </button>
          <button type="button" onClick={() => onTogglePin?.(idea)} aria-pressed={idea.pinned} title={idea.pinned ? s.unpin : s.pin} aria-label={idea.pinned ? s.unpin : s.pin}
            className="rounded-lg p-1 text-muted hover:bg-slate-100">
            {idea.pinned ? <PinOff size={16} /> : <Pin size={16} />}
          </button>
        </div>
      </div>
      <div className="mt-2 flex flex-wrap items-center gap-2 text-xs">
        <span className="rounded-full bg-brand-light px-2 py-0.5 text-brand-dark">{IdeaKindLabelAr[idea.kind]}</span>
        {(idea.tags ?? []).map((t) => <span key={t} className="rounded-full bg-slate-100 px-2 py-0.5 text-muted">#{t}</span>)}
        {idea.link_url && <Link2 size={14} className="text-muted" aria-label={s.fieldLink} />}
        {idea.remind_at && <Bell size={14} className="text-muted" aria-label={s.fieldRemind} />}
        <select value={idea.status} onChange={(e) => onStatusChange?.(idea, e.target.value as IdeaStatus)} aria-label={s.status}
          className="ms-auto rounded-lg border border-slate-200 bg-white px-2 py-0.5 text-xs">
          {IdeaStatusValues.map((v) => <option key={v} value={v}>{IdeaStatusLabelAr[v]}</option>)}
        </select>
      </div>
    </Card>
  );
}
