// Member 3 (round L) — add / edit a habit (design: AddHabit), with delete.
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useState, type ReactNode } from 'react';
import { useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { toISODate } from '@/shared/lib/time';
import { PrayerNameLabelAr, type PrayerName } from '@/shared/types/enums';
import type { Habit } from '@/shared/types/entities';
import { Button, Input } from '@/shared/ui';
import { ErrorNote, Modal, Select } from '../ideas/ui';
import { HABIT_COLORS, HABIT_PRAYERS, SUGGESTIONS, draftOf, fieldsOf, newHabitRow, type Draft, type Freq, type Measure, type TimeMode } from './form';
import { strings as s } from './strings';

function Choice({ on, onClick, children, label }: { on: boolean; onClick: () => void; children: ReactNode; label?: string }) {
  return (
    <button type="button" aria-pressed={on} aria-label={label} onClick={onClick}
      className={`min-h-11 flex-1 rounded-xl px-1 text-sm ${on ? 'border-2 border-brand bg-brand-light font-semibold' : 'border border-line bg-surface'}`}>
      {children}
    </button>
  );
}

function Group({ title, note, children }: { title: string; note?: string; children: ReactNode }) {
  return (
    <fieldset className="space-y-2">
      <legend className="mb-2 flex w-full justify-between text-[15px] font-bold">
        <span>{title}</span>
        {note && <span className="text-xs font-normal text-muted">{note}</span>}
      </legend>
      {children}
    </fieldset>
  );
}

export default function HabitForm({ habit, habits, onClose }: { habit?: Habit; habits: readonly Habit[]; onClose: () => void }) {
  const save = useUpsertRow('habits');
  const del = useSoftDelete('habits');
  const opened = useOpenedRev(habit);
  const [d, setDraft] = useState<Draft>(() => draftOf(habit));
  const [err, setErr] = useState('');
  const set = (patch: Partial<Draft>) => setDraft((old) => ({ ...old, ...patch }));

  const submit = () => {
    const result = fieldsOf(d);
    if ('error' in result) return setErr(result.error);
    const row = habit ? { ...habit, ...result.fields } : newHabitRow(result.fields, habits, toISODate(new Date()));
    save.mutate({ ...row, ...opened }, { onSuccess: onClose });
  };
  const remove = () => {
    if (habit && window.confirm(s.confirmDelete)) del.mutate(habit.id, { onSuccess: onClose });
  };
  // A prayer saved by another client that is not offered here stays selectable.
  const prayers: PrayerName[] = HABIT_PRAYERS.includes(d.prayer) ? HABIT_PRAYERS : [d.prayer, ...HABIT_PRAYERS];

  return (
    <Modal title={habit ? s.formEdit : s.formNew} onClose={onClose}>
      <form className="space-y-4" noValidate onSubmit={(e) => { e.preventDefault(); submit(); }}>
        <Input label={s.fTitle} value={d.title} onChange={(e) => set({ title: e.target.value })} autoFocus={!habit} />
        {!habit && (
          <div className="flex gap-1.5">
            {SUGGESTIONS.map((x) => <Choice key={x.title} on={d.title === x.title} onClick={() => set({ title: x.title, ...x.patch })}>{x.title}</Choice>)}
          </div>
        )}

        <Group title={s.howOften}>
          <div className="flex gap-1.5">
            {(['daily', 'days', 'weekly'] as Freq[]).map((f) => <Choice key={f} on={d.freq === f} onClick={() => set({ freq: f })}>{s.freq[f]}</Choice>)}
          </div>
          {d.freq === 'days' && (
            <div className="flex gap-1">
              {[6, 7, 1, 2, 3, 4, 5].map((dow) => (
                <Choice key={dow} label={s.dayName[dow]} on={(d.daysMask & (1 << (dow - 1))) !== 0} onClick={() => set({ daysMask: d.daysMask ^ (1 << (dow - 1)) })}>
                  {s.dayLetter[dow]}
                </Choice>
              ))}
            </div>
          )}
          {d.freq === 'weekly' && <Input label={s.fWeeklyCount} type="number" min={1} max={7} inputMode="numeric" value={d.weeklyCount} onChange={(e) => set({ weeklyCount: e.target.value })} />}
        </Group>

        <Group title={s.when} note={s.optional}>
          <div className="flex gap-1.5">
            {(['any', 'prayer', 'time'] as TimeMode[]).map((m) => <Choice key={m} on={d.timeMode === m} onClick={() => set({ timeMode: m })}>{s.timeMode[m]}</Choice>)}
          </div>
          {d.timeMode === 'prayer' && (
            <Select label={s.fPrayer} value={d.prayer} onChange={(e) => set({ prayer: e.target.value as PrayerName })}>
              {prayers.map((p) => <option key={p} value={p}>{PrayerNameLabelAr[p]}</option>)}
            </Select>
          )}
          {d.timeMode === 'time' && <Input label={s.fTime} type="time" value={d.time} onChange={(e) => set({ time: e.target.value })} />}
        </Group>

        <Group title={s.how}>
          <div className="flex gap-1.5">
            {(['check', 'count', 'minutes'] as Measure[]).map((m) => <Choice key={m} on={d.measure === m} onClick={() => set({ measure: m })}>{s.measure[m]}</Choice>)}
          </div>
          {d.measure !== 'check' && (
            <Input label={d.measure === 'count' ? s.fTargetCount : s.fTargetMinutes} type="number" min={1} inputMode="numeric" value={d.target} onChange={(e) => set({ target: e.target.value })} />
          )}
          {d.measure === 'count' && <Input label={s.fUnit} value={d.unit} onChange={(e) => set({ unit: e.target.value })} />}
        </Group>

        <Group title={s.color}>
          <div className="flex justify-between">
            {HABIT_COLORS.map((c, i) => (
              <button key={c} type="button" aria-label={s.colorN(i + 1)} aria-pressed={d.color === c} onClick={() => set({ color: c })}
                className={`h-11 w-11 rounded-full border-[3px] ${d.color === c ? 'border-ink' : 'border-transparent'}`} style={{ background: c }} />
            ))}
          </div>
        </Group>

        <ErrorNote error={err || save.error || del.error} />
        <Button type="submit" className="min-h-11 w-full" disabled={save.isPending || del.isPending}>{habit ? s.save : s.create}</Button>
        <div className="flex justify-between">
          {habit
            ? <button type="button" className="min-h-11 px-3 text-sm text-red-700" disabled={del.isPending} onClick={remove}>{s.delete}</button>
            : <span />}
          <Button type="button" variant="ghost" className="min-h-11" onClick={onClose}>{s.cancel}</Button>
        </div>
      </form>
    </Modal>
  );
}
