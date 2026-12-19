// OWNER: Member 2 — the running session at the top of «اليوم». Soft cues only, no notifications.
import { useState } from 'react';
import { Button, Card } from '@/shared/ui';
import { formatClock, formatDuration } from '../format';
import { TIMER as T } from '../strings.timer';
import { formatElapsed, isStale, planState, pomodoroPhase } from './timerLogic';
import type { StopResult, TimerApi } from './useTimer';

const localInput = (ms: number) => {
  const d = new Date(ms - new Date(ms).getTimezoneOffset() * 60000);
  return d.toISOString().slice(0, 16);
};

export default function TimerCard({ timer, onStopped }: { timer: TimerApi; onStopped: (r: StopResult) => void }) {
  const { session, elapsedS, nowMs } = timer;
  const [endText, setEndText] = useState<string | null>(null);
  const [retry, setRetry] = useState(false);
  if (!session) return null;

  const finish = async (endMs?: number) => {
    const r = await timer.stop(endMs);
    setRetry(!r.ok);
    onStopped(r);
  };
  const startMs = Date.parse(session.startedAt);

  if (isStale(session, nowMs)) {
    const value = endText ?? localInput(startMs);
    const endMs = Date.parse(value);
    const valid = Number.isFinite(endMs) && endMs >= startMs && endMs <= nowMs;
    return (
      <section aria-label={T.old.title}>
        <Card className="space-y-2 !border-brand/30">
          <div className="font-bold text-brand">{T.old.title}</div>
          <p className="text-sm">{T.old.hint(`${new Date(startMs).toLocaleDateString('ar-u-nu-latn')} ${formatClock(new Date(startMs))}`)}</p>
          <label className="block text-sm"><span className="mb-1 block text-muted">{T.old.endLabel}</span>
            <input type="datetime-local" dir="ltr" min={localInput(startMs)} max={localInput(nowMs)} value={value} onChange={(e) => setEndText(e.target.value)}
              className="w-full rounded-xl border border-slate-200 bg-white px-3 py-2 text-sm" />
          </label>
          <div className="flex flex-wrap gap-2">
            <Button disabled={!valid || timer.isPending} onClick={() => void finish(endMs)}>{T.old.save}</Button>
            <Button variant="ghost" onClick={timer.cancel}>{T.old.drop}</Button>
          </div>
          {retry && <p role="alert" className="text-sm text-muted">{T.retry}</p>}
        </Card>
      </section>
    );
  }

  const plan = session.plannedMin ? planState(session.plannedMin, elapsedS) : null;
  const pomo = session.mode === 'pomodoro' ? pomodoroPhase(elapsedS) : null;
  return (
    <section aria-label={T.cardLabel}>
      <Card className="space-y-1 !border-brand/30">
        <div className="flex flex-wrap items-baseline justify-between gap-2">
          <span className="font-medium">{session.goal?.title ?? T.mode[session.mode]}</span>
          {session.goal && <span className="text-xs text-muted">{T.mode[session.mode]}</span>}
        </div>
        <div className="text-xs text-muted">{T.elapsed}</div>
        <div className="text-3xl font-bold tabular-nums text-brand" dir="ltr">{formatElapsed(elapsedS)}</div>
        {pomo && <div className="text-sm">{(pomo.phase === 'focus' ? T.focus : T.rest)(pomo.cycle, formatElapsed(pomo.remaining_s))}</div>}
        {plan && session.plannedMin && (
          <div className="text-sm">{plan.reached ? T.reached : `${T.planned(formatDuration(session.plannedMin))}، ${T.remaining(formatElapsed(plan.remaining_s))}`}</div>
        )}
        <div className="flex flex-wrap gap-2 pt-1">
          <Button disabled={timer.isPending} onClick={() => void finish()}>{T.stop}</Button>
          <Button variant="ghost" onClick={timer.cancel}>{T.cancel}</Button>
        </div>
        {retry && <p role="alert" className="text-sm text-muted">{T.retry}</p>}
      </Card>
    </section>
  );
}
