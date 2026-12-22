// OWNER: Member 2 — the field-mode question inside the now-and-next card (contract §2, §4, §5). One question at a time, no dialog, no notification.
// Every answer is at most two taps (answer, then when it ended); «شيء آخر» and «شيء خارج الروتينات» also need what was done.
import { useEffect, useState } from 'react';
import { Button } from '@/shared/ui';
import { GoalDomainLabelAr, GoalDomainValues, type GoalDomain } from '@/shared/types/enums';
import { useRows } from '@/shared/lib/useTable';
import { toISODate } from '@/shared/lib/time';
import { isOpenTask } from '../todayTasks';
import RoutineForm from '../RoutineForm';
import { formatClock } from '../format';
import { FIELD as T } from '../strings.field';
import { PRAYER_BLOCK_TITLES } from '../strings.prayer';
import type { FieldDetail } from './fieldItems';
import type { BlockAnswerKind } from './fieldLogic';
import type { DepartChoice, EndSpec } from './fieldWrites';
import { useField, type ActivityTarget, type Question } from './useField';
import type { UseDay } from '../hooks';

const opt = 'border border-brand/30 !px-3 !py-1 !text-sm';
type Api = ReturnType<typeof useField>;

function TimeEntry({ label, onPick }: { label: string; onPick: (hhmm: string) => void }) {
  const [t, setT] = useState('');
  return (
    <div className="flex items-end gap-2">
      <label className="block text-sm"><span className="mb-1 block text-muted">{label}</span>
        <input type="time" dir="ltr" value={t} onChange={(e) => setT(e.target.value)} className="rounded-xl border border-slate-200 bg-white px-3 py-1.5 text-sm" />
      </label>
      <Button disabled={!t} onClick={() => onPick(t)}>{T.confirm}</Button>
    </div>
  );
}

function EndPicker({ onPick, disabled }: { onPick: (e: EndSpec) => void; disabled?: boolean }) {
  const [custom, setCustom] = useState(false);
  return (
    <div className="space-y-2">
      <div className="text-sm text-muted">{T.block.endAsk}</div>
      <div className="flex flex-wrap gap-1.5">
        <Button variant="ghost" className={opt} disabled={disabled} onClick={() => onPick({ choice: 'now' })}>{T.block.now}</Button>
        <Button variant="ghost" className={opt} disabled={disabled} onClick={() => onPick({ choice: 'planned_end' })}>{T.block.plannedEnd}</Button>
        <Button variant="ghost" className={opt} disabled={disabled} onClick={() => setCustom(true)}>{T.block.at}</Button>
      </div>
      {custom && <TimeEntry label={T.block.timeLabel} onPick={(hhmm) => onPick({ choice: 'at', at: hhmm })} />}
    </div>
  );
}

function BlockQuestion({ q, d, api, today, onDone }: { q: Question; d: Extract<FieldDetail, { type: 'block' }>; api: Api; today: UseDay; onDone: () => void }) {
  const [mode, setMode] = useState<BlockAnswerKind | null>(null);
  const [target, setTarget] = useState<ActivityTarget | null>(null);
  const [title, setTitle] = useState('');
  const [domain, setDomain] = useState<GoalDomain>('other');
  const [error, setError] = useState(false);
  const [offerRoutine, setOfferRoutine] = useState<null | { title: string; start: string; minutes: number }>(null);
  const [form, setForm] = useState<null | { title: string; start: string; minutes: number }>(null);
  const goals = useRows('goals').data ?? [];
  const ideas = useRows('ideas').data ?? [];
  const choices = [
    ...goals.filter((g) => g.active).map((g) => ({ key: `g:${g.id}`, group: T.block.groups.goals, t: { title: g.title, domain: g.domain, goalId: g.id } })),
    ...api.routines.filter((r) => r.active && r.id !== d.routineId && r.kind !== 'commute' && r.kind !== 'prayer').map((r) => ({ key: `r:${r.id}`, group: T.block.groups.routines, t: { title: r.title, domain: 'other' as GoalDomain, goalId: null } })),
    ...ideas.filter(isOpenTask).map((i) => ({ key: `t:${i.id}`, group: T.block.groups.tasks, t: { title: i.title, domain: 'other' as GoalDomain, goalId: null } })),
  ];

  const finish = async (end: EndSpec) => {
    if (!mode) return;
    const t = mode === 'other' ? target : mode === 'outside' ? { title: title.trim(), domain, goalId: null } : undefined;
    if (mode !== 'planned' && !t?.title) return;
    setError(false);
    const ok = await api.answerBlock(d, mode, end, t ?? undefined);
    if (!ok) { setError(true); return; }
    if (mode === 'outside' && t) {
      const hhmm = formatClock(d.start);
      const mins = Math.max(1, Math.round((d.end.getTime() - d.start.getTime()) / 60000));
      setOfferRoutine({ title: t.title, start: hhmm, minutes: mins });
    } else onDone();
  };

  if (form) {
    const dow = ((new Date().getDay() + 6) % 7) + 1;
    return <RoutineForm defaultDay={dow} initial={{ title: form.title, kind: 'other', days: [dow], start_mode: 'fixed', start_time: form.start, end_mode: 'duration', duration_min: String(form.minutes) }} onClose={onDone} />;
  }
  if (offerRoutine) {
    return (
      <div className="space-y-2">
        <div className="font-medium">{T.block.addRoutine}</div>
        <div className="flex gap-2">
          <Button onClick={() => setForm(offerRoutine)}>{T.block.yes}</Button>
          <Button variant="ghost" className={opt} onClick={onDone}>{T.block.no}</Button>
        </div>
      </div>
    );
  }
  void today; void q;
  return (
    <div className="space-y-2">
      <div className="font-medium">{T.block.ask}</div>
      <div className="text-xs text-muted">{T.block.about(d.title)}</div>
      {!mode && (
        <div className="flex flex-wrap gap-1.5">
          <Button variant="ghost" className={opt} onClick={() => setMode('planned')}>{T.block.planned}</Button>
          <Button variant="ghost" className={opt} onClick={() => setMode('other')}>{T.block.other}</Button>
          <Button variant="ghost" className={opt} onClick={() => setMode('outside')}>{T.block.outside}</Button>
        </div>
      )}
      {mode === 'other' && (
        <select aria-label={T.block.pickLabel} value={target ? choices.find((c) => c.t === target)?.key ?? '' : ''} onChange={(e) => setTarget(choices.find((c) => c.key === e.target.value)?.t ?? null)}
          className="w-full rounded-xl border border-slate-200 bg-white px-3 py-2 text-sm">
          <option value="">{T.block.pickLabel}</option>
          {[T.block.groups.goals, T.block.groups.routines, T.block.groups.tasks].map((g) => {
            const items = choices.filter((c) => c.group === g);
            return items.length ? <optgroup key={g} label={g}>{items.map((c) => <option key={c.key} value={c.key}>{c.t.title}</option>)}</optgroup> : null;
          })}
        </select>
      )}
      {mode === 'outside' && (
        <div className="flex flex-wrap gap-2">
          <input aria-label={T.block.nameLabel} placeholder={T.block.nameLabel} value={title} onChange={(e) => setTitle(e.target.value)} className="min-w-0 flex-1 rounded-xl border border-slate-200 bg-white px-3 py-2 text-sm" />
          <select aria-label={T.block.domainLabel} value={domain} onChange={(e) => setDomain(e.target.value as GoalDomain)} className="rounded-xl border border-slate-200 bg-white px-3 py-2 text-sm">
            {GoalDomainValues.map((g) => <option key={g} value={g}>{GoalDomainLabelAr[g]}</option>)}
          </select>
        </div>
      )}
      {mode && <EndPicker disabled={api.isPending || (mode === 'other' && !target) || (mode === 'outside' && !title.trim())} onPick={(e) => void finish(e)} />}
      {mode && <Button variant="ghost" className="!py-0.5 !text-xs" onClick={() => { setMode(null); setError(false); }}>{T.back}</Button>}
      {error && <p role="alert" className="text-sm text-muted">{T.saveRetry}</p>}
    </div>
  );
}

function PrayerQuestion({ q, d, api }: { q: Question; d: Extract<FieldDetail, { type: 'prayer' }>; api: Api }) {
  const [custom, setCustom] = useState(false);
  const [error, setError] = useState(false);
  const run = async (p: Promise<boolean>) => { setError(!(await p)); };
  const name = PRAYER_BLOCK_TITLES[d.prayer];
  if (q.type === 'prayer_depart') {
    const go = (c: DepartChoice) => void run(api.prayerDepart(d, c));
    return (
      <div className="space-y-2">
        <div className="font-medium">{T.prayer.depart}</div>
        <div className="text-xs text-muted">{name}</div>
        <div className="flex flex-wrap gap-1.5">
          <Button variant="ghost" className={opt} disabled={api.isPending} onClick={() => go({ kind: 'now' })}>{T.prayer.now}</Button>
          {[5, 10, 15].map((n) => <Button key={n} variant="ghost" className={opt} disabled={api.isPending} onClick={() => go({ kind: 'before', minutes: n })}>{T.prayer.before(n)}</Button>)}
          <Button variant="ghost" className={opt} onClick={() => setCustom(true)}>{T.prayer.at}</Button>
          <Button variant="ghost" className={opt} disabled={api.isPending} onClick={() => go({ kind: 'home' })}>{T.prayer.home}</Button>
        </div>
        {custom && <TimeEntry label={T.prayer.timeLabel} onPick={(hhmm) => go({ kind: 'at', hhmm })} />}
        {error && <p role="alert" className="text-sm text-muted">{T.saveRetry}</p>}
      </div>
    );
  }
  const done = (at: Date) => void run(api.prayerDone(d, at));
  return (
    <div className="space-y-2">
      <div className="font-medium">{T.prayer.done}</div>
      <div className="text-xs text-muted">{name}</div>
      <div className="flex flex-wrap gap-1.5">
        <Button variant="ghost" className={opt} disabled={api.isPending} onClick={() => done(new Date())}>{T.prayer.now}</Button>
        <Button variant="ghost" className={opt} onClick={() => setCustom(true)}>{T.prayer.at}</Button>
      </div>
      {custom && <TimeEntry label={T.prayer.timeLabel} onPick={(hhmm) => { const t = api.wakeTime(hhmm, toISODate(d.plannedStart)); if (t) done(t); else setError(true); }} />}
      {error && <p role="alert" className="text-sm text-muted">{T.saveRetry}</p>}
    </div>
  );
}

function WakeQuestion({ d, api }: { d: Extract<FieldDetail, { type: 'wake' }>; api: Api }) {
  const [custom, setCustom] = useState(false);
  const [error, setError] = useState(false);
  const go = async (at: Date | null) => { setError(!at || !(await api.wake(d, at))); };
  return (
    <div className="space-y-2">
      <div className="font-medium">{T.wake.ask}</div>
      <div className="flex flex-wrap gap-1.5">
        <Button variant="ghost" className={opt} disabled={api.isPending} onClick={() => void go(new Date())}>{T.wake.now}</Button>
        <Button variant="ghost" className={opt} onClick={() => setCustom(true)}>{T.wake.at}</Button>
      </div>
      {custom && <TimeEntry label={T.wake.timeLabel} onPick={(hhmm) => void go(api.wakeTime(hhmm, d.dateISO))} />}
      {error && <p role="alert" className="text-sm text-muted">{T.saveRetry}</p>}
    </div>
  );
}

export default function FieldQuestionPanel({ todayISO, day, now }: { todayISO: string; day: UseDay; now: Date }) {
  const api = useField(todayISO, day, now);
  const [openMissed, setOpenMissed] = useState(false);
  const [openRef, setOpenRef] = useState<string | null>(null);
  const [skipError, setSkipError] = useState(false);
  const shown: Question | null = openRef ? api.missed.find((m) => m.ref === openRef) ?? null : api.current;
  useEffect(() => { if (openRef && !api.missed.some((m) => m.ref === openRef)) setOpenRef(null); }, [openRef, api.missed]);
  if (!api.enabled) return null;

  const close = () => setOpenRef(null);
  const skip = async (ref: string) => { setSkipError(!(await api.skip(ref))); close(); };

  return (
    <div className="mt-2 space-y-2 border-t border-slate-100 pt-2" role="group" aria-label={T.label}>
      {shown && (
        <div key={shown.ref} className="space-y-2">
          {shown.detail.type === 'block' && <BlockQuestion q={shown} d={shown.detail} api={api} today={day} onDone={close} />}
          {shown.detail.type === 'prayer' && <PrayerQuestion q={shown} d={shown.detail} api={api} />}
          {shown.detail.type === 'wake' && <WakeQuestion d={shown.detail} api={api} />}
          <Button variant="ghost" className="!py-0.5 !text-xs" disabled={api.isPending} onClick={() => void skip(shown.ref)}>{T.skip}</Button>
        </div>
      )}
      {skipError && <p role="alert" className="text-sm text-muted">{T.saveRetry}</p>}
      {api.missed.length > 0 && !openRef && (
        <div>
          <button type="button" className="text-sm text-brand hover:underline" onClick={() => setOpenMissed((v) => !v)}>{T.missed.link(api.missed.length)}</button>
          {openMissed && (
            <ul className="mt-1 space-y-1">
              {api.missed.map((m) => (
                <li key={m.ref}>
                  <button type="button" className="w-full rounded-lg bg-canvas px-3 py-1.5 text-start text-sm" onClick={() => setOpenRef(m.ref)}>
                    {m.detail.type === 'block' ? `${m.detail.title} · ${formatClock(m.detail.end)}` : m.ref}
                  </button>
                </li>
              ))}
            </ul>
          )}
        </div>
      )}
    </div>
  );
}
