// OWNER: Member 2 — the day's steps and «أنجزت X من Y» (contracts/today_v2.md §2).
import { Card } from '@/shared/ui';
import { useRows } from '@/shared/lib/useTable';
import type { CalEvent } from '@/shared/types/entities';
import type { EngineBlock } from './engine/types';
import { daySteps } from './daySteps';
import { formatClock } from './format';
import { DAY_STEPS as S } from './strings.daySteps';

const MARK = {
  done: ['✓', 'border-brand bg-brand text-white'], now: ['●', 'border-brand bg-brand-light text-brand'],
  skipped: ['–', 'border-line bg-fill text-muted'], upcoming: ['', 'border-line'], past: ['', 'border-line'],
} as const;

export default function DayRoutine({ day, now, onShowAll }: {
  onShowAll?: () => void; day: { blocks: EngineBlock[]; skipped: CalEvent[] }; now: Date;
}) {
  const events = useRows('events');
  const steps = daySteps(day.blocks, events.data ?? [], day.skipped, now);

  return (
    <section aria-label={S.title}>
      <Card className="!rounded-2xl !border-0 !shadow-none">
        <div className="flex items-center justify-between gap-2">
          <h2 className="text-[15px] font-bold">{S.title}</h2>
          {onShowAll && <button type="button" onClick={onShowAll} className="min-h-11 text-xs text-muted">{S.all}</button>}
        </div>
        {steps.length === 0 ? <p className="text-sm text-muted">{S.empty}</p> : (
          <ul>
            {steps.map((s) => (
              <li key={s.key} aria-current={s.status === 'now' ? 'step' : undefined} className={`flex min-h-11 items-center gap-3 text-sm ${s.status === 'now' ? 'font-bold' : ''}`}>
                <span className="w-9 shrink-0 text-xs font-normal text-muted tabular-nums" dir="ltr">{formatClock(s.start)}</span>
                <span className={`flex h-6 w-6 shrink-0 items-center justify-center rounded-full border-2 text-xs ${MARK[s.status][1]}`} aria-hidden>{MARK[s.status][0]}</span>
                <span className="min-w-0 flex-1 truncate">{s.title}</span>
                {s.status !== 'past' && <span className={s.status === 'upcoming' ? 'sr-only' : 'text-xs font-normal text-muted'}>{S.status[s.status]}</span>}
              </li>
            ))}
          </ul>
        )}
      </Card>
    </section>
  );
}
