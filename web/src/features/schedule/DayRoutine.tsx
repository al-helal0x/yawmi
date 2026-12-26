// OWNER: Member 2 — the day's steps and «أنجزت X من Y» (contracts/today_v2.md §2).
import { CheckCircle2, Circle, CircleDot, MinusCircle } from 'lucide-react';
import { dayProgress } from '@/features/today';
import { Card } from '@/shared/ui';
import { useRows } from '@/shared/lib/useTable';
import type { CalEvent } from '@/shared/types/entities';
import type { EngineBlock } from './engine/types';
import { daySteps } from './daySteps';
import { formatClock } from './format';
import { DAY_STEPS as S } from './strings.daySteps';

const ICONS = { done: CheckCircle2, now: CircleDot, upcoming: Circle, skipped: MinusCircle };

export default function DayRoutine({ todayISO, day, now }: {
  todayISO: string; day: { blocks: EngineBlock[]; skipped: CalEvent[] }; now: Date;
}) {
  const events = useRows('events');
  const ideas = useRows('ideas');
  const steps = daySteps(day.blocks, events.data ?? [], day.skipped, now);
  const { done, total } = dayProgress(steps, ideas.data ?? [], todayISO);

  return (
    <section aria-label={S.title}>
      <Card className="space-y-2">
        <div className="flex items-baseline justify-between gap-2">
          <h2 className="font-bold">{S.title}</h2>
          {ideas.data && total > 0 && <span role="status" className="text-sm font-medium text-brand tabular-nums">{S.progress(done, total)}</span>}
        </div>
        {ideas.data && total > 0 && <progress className="h-2 w-full accent-brand" value={done} max={total} aria-hidden />}
        {steps.length === 0 ? <p className="text-sm text-muted">{S.empty}</p> : (
          <ul className="space-y-1">
            {steps.map((s) => {
              const Icon = s.status === 'past' ? null : ICONS[s.status];
              return (
                <li key={s.key} aria-current={s.status === 'now' ? 'step' : undefined}
                  className={`flex items-center gap-2 rounded-lg px-2 py-1 text-sm ${s.status === 'now' ? 'bg-brand-light font-medium' : ''}`}>
                  {Icon ? <Icon size={16} className="shrink-0 text-brand" aria-hidden /> : <span className="w-4 shrink-0" aria-hidden />}
                  <span className="min-w-0 flex-1 truncate">{s.title}</span>
                  {s.status !== 'past' && <span className="text-xs text-muted">{S.status[s.status]}</span>}
                  <span className="text-xs text-muted tabular-nums" dir="ltr">{formatClock(s.start)}</span>
                </li>
              );
            })}
          </ul>
        )}
      </Card>
    </section>
  );
}
