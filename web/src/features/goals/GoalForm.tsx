// Member 3 — create/edit goal dialog.
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useState } from 'react';
import { GoalDomainLabelAr, GoalDomainValues, type GoalDomain } from '@/shared/types/enums';
import type { Goal } from '@/shared/types/entities';
import { Button, Input } from '@/shared/ui';
import { ErrorNote, Modal, Select } from '../ideas/ui';
import { goalPayload, useSaveGoal } from './hooks';
import { strings as s } from './strings';
import { pagesStrings as ps } from './strings.pages';
import { usesMinutes, usesPages } from './pace';

const COLORS = ['#0f766e', '#2563eb', '#7c3aed', '#ea580c', '#16a34a', '#f59e0b', '#64748b'];

export default function GoalForm({ goal, onClose }: { goal?: Goal; onClose: () => void }) {
  const save = useSaveGoal();
  const opened = useOpenedRev(goal);
  const [title, setTitle] = useState(goal?.title ?? '');
  const [domain, setDomain] = useState<GoalDomain>(goal?.domain ?? 'other');
  const [target, setTarget] = useState(String(goal?.weekly_target_min ?? 120));
  const [unit, setUnit] = useState<'minutes' | 'pages' | 'both'>((goal?.unit as 'minutes' | 'pages' | 'both' | undefined) ?? 'minutes');
  const [targetPages, setTargetPages] = useState(String(goal?.weekly_target_pages ?? 0));
  const [color, setColor] = useState<string | null>(goal?.color ?? null);
  const [err, setErr] = useState('');

  const submit = () => {
    const t = usesMinutes({ unit }) ? Number(target) : 0;
    const tp = usesPages({ unit }) ? Number(targetPages) : 0;
    if (!title.trim()) return setErr(s.titleRequired);
    if (!Number.isInteger(t) || t < 0) return setErr(s.targetInvalid);
    if (!Number.isInteger(tp) || tp < 0) return setErr(ps.targetPagesInvalid);
    const row = goal ? goalPayload(goal) : { active: true };
    save.mutate({ ...row, ...opened, title: title.trim(), domain, weekly_target_min: t, unit, weekly_target_pages: tp, color }, { onSuccess: onClose, onError: (e) => setErr(e instanceof Error ? e.message : String(e)) });
  };

  return (
    <Modal title={goal ? s.formEdit : s.formNew} onClose={onClose}>
      <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); submit(); }}>
        <Input label={s.fTitle} value={title} onChange={(e) => setTitle(e.target.value)} autoFocus />
        <Select label={s.fDomain} value={domain} onChange={(e) => setDomain(e.target.value as GoalDomain)}>
          {GoalDomainValues.map((d) => <option key={d} value={d}>{GoalDomainLabelAr[d]}</option>)}
        </Select>
        <Select label={ps.fUnit} value={unit} onChange={(e) => setUnit(e.target.value as 'minutes' | 'pages' | 'both')}>
          <option value="minutes">{ps.unitMinutes}</option>
          <option value="pages">{ps.unitPages}</option>
          <option value="both">{ps.unitBoth}</option>
        </Select>
        {usesMinutes({ unit }) && <Input label={s.fTarget} type="number" min={0} step={5} value={target} onChange={(e) => setTarget(e.target.value)} />}
        {usesPages({ unit }) && <Input label={ps.fTargetPages} type="number" min={0} step={5} value={targetPages} onChange={(e) => setTargetPages(e.target.value)} />}
        <div>
          <span className="mb-1 block text-sm text-muted">{s.fColor}</span>
          <div className="flex flex-wrap">
            {COLORS.map((c) => (
              <button key={c} type="button" aria-label={c} aria-pressed={color === c} onClick={() => setColor(color === c ? null : c)}
                className="flex h-11 w-11 items-center justify-center">
                <span className={`h-7 w-7 rounded-full border-2 ${color === c ? 'border-ink' : 'border-transparent'}`} style={{ background: c }} />
              </button>
            ))}
          </div>
        </div>
        <ErrorNote error={err || null} />
        <div className="flex justify-end gap-2">
          <Button type="button" variant="ghost" className="min-h-11" onClick={onClose}>{s.cancel}</Button>
          <Button type="submit" className="min-h-11" disabled={save.isPending}>{s.save}</Button>
        </div>
      </form>
    </Modal>
  );
}
