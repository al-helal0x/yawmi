// Member 3 — idea card used in the inbox list.
import { Link } from 'react-router-dom';
import { Pin, PinOff, Link2, Bell, CheckCircle2, Circle } from 'lucide-react';
import { IdeaKindLabelAr, IdeaStatusLabelAr, IdeaStatusValues, type IdeaStatus } from '@/shared/types/enums';
import type { Idea } from '@/shared/types/entities';
import { prayerReminderLabel } from './filter';
import { cardClass } from './ui';
import { strings as s } from './strings';

export interface IdeaCardProps {
  idea: Idea;
  onTogglePin?: (idea: Idea) => void;
  onCyclePriority?: (idea: Idea) => void;
  onStatusChange?: (idea: Idea, status: IdeaStatus) => void;
}

const priorityColor = ['text-line', 'text-brand-mid', 'text-warn', 'text-brand'];

export default function IdeaCard({ idea, onTogglePin, onCyclePriority, onStatusChange }: IdeaCardProps) {
  const p = Math.min(3, Math.max(0, idea.priority));
  const isTask = idea.kind === 'task';
  const done = idea.status === 'done';
  const prayerLabel = prayerReminderLabel(idea);
  return (
    <div className={`${cardClass} flex min-h-20 flex-col justify-center py-2 pe-1.5 ps-3.5`}>
      <div className="flex items-center justify-between gap-2">
        {isTask && (
          <button type="button" onClick={() => onStatusChange?.(idea, done ? 'active' : 'done')} aria-pressed={done} aria-label={done ? s.taskReopen : s.taskDone} title={done ? s.taskReopen : s.taskDone}
            className={`flex h-11 w-11 shrink-0 items-center justify-center rounded-full ${done ? 'text-brand' : 'text-line hover:text-brand'}`}>
            {done ? <CheckCircle2 size={22} /> : <Circle size={22} />}
          </button>
        )}
        <Link to={`/ideas/${idea.id}`} className="flex min-h-11 min-w-0 flex-1 flex-col justify-center">
          <div className={`truncate text-[15px] font-bold hover:text-brand ${isTask && done ? 'text-muted line-through' : ''}`}>{idea.title}</div>
          {idea.body && <p className="line-clamp-2 text-[13px] text-muted">{idea.body}</p>}
        </Link>
        <div className="flex shrink-0 items-center gap-1">
          <button type="button" onClick={() => onCyclePriority?.(idea)} title={`${s.priority}: ${s.priorityNames[p]}`} aria-label={`${s.priority}: ${s.priorityNames[p]}`}
            className={`h-11 w-11 rounded-xl text-lg font-bold leading-none hover:bg-fill ${priorityColor[p]}`}>
            {'!'.repeat(Math.max(1, p))}
          </button>
          <button type="button" onClick={() => onTogglePin?.(idea)} aria-pressed={idea.pinned} title={idea.pinned ? s.unpin : s.pin} aria-label={idea.pinned ? s.unpin : s.pin}
            className={`flex h-11 w-11 items-center justify-center rounded-xl ${idea.pinned ? 'bg-brand-light text-brand' : 'text-muted hover:bg-fill'}`}>
            {idea.pinned ? <PinOff size={16} /> : <Pin size={16} />}
          </button>
        </div>
      </div>
      <div className="flex flex-wrap items-center gap-2 pe-2 text-xs">
        <span className={`rounded-full px-2 py-0.5 ${isTask ? 'bg-brand text-white' : 'bg-brand-light text-brand-dark'}`}>{isTask ? s.taskBadge : IdeaKindLabelAr[idea.kind]}</span>
        {prayerLabel && <span className="rounded-full bg-fill px-2 py-0.5 text-muted" title={s.remindBadge}>🕌 {prayerLabel}{idea.remind_date ? ` · ${idea.remind_date.slice(5)}` : ''}</span>}
        {(idea.tags ?? []).map((t) => <span key={t} className="rounded-full bg-fill px-2 py-0.5 text-muted">#{t}</span>)}
        {idea.link_url && <Link2 size={14} className="text-muted" aria-label={s.fieldLink} />}
        {idea.remind_at && <Bell size={14} className="text-muted" aria-label={s.fieldRemind} />}
        <select value={idea.status} onChange={(e) => onStatusChange?.(idea, e.target.value as IdeaStatus)} aria-label={s.status}
          className="ms-auto min-h-11 rounded-xl border border-line bg-surface px-2 text-xs">
          {IdeaStatusValues.map((v) => <option key={v} value={v}>{IdeaStatusLabelAr[v]}</option>)}
        </select>
      </div>
    </div>
  );
}
