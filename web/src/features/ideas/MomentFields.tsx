// Member 3 (phase 4, round E) — «متى؟» chips + «ذكّرني قبل» presets, shared by the task form and the batch form.
import { PRAYERS } from '@/shared/constants/phase4';
import { PrayerNameLabelAr } from '@/shared/types/enums';
import { Input } from '@/shared/ui';
import { BEFORE_PRESETS } from './reminders';
import { toggleBefore, type MomentChoice, type MomentDraft } from './taskMoment';
import { Chip, Select } from './ui';
import { tasksStrings as t } from './strings.tasks';

const CHOICES: { v: MomentChoice; label: string }[] = [
  { v: 'none', label: t.whenNone }, { v: 'prayer', label: t.whenPrayer }, { v: 'at', label: t.whenAt }, { v: 'date', label: t.whenDate },
];

export default function MomentFields({ draft, onChange }: { draft: MomentDraft; onChange: (d: MomentDraft) => void }) {
  const set = (p: Partial<MomentDraft>) => onChange({ ...draft, ...p });
  return (
    <div className="space-y-3">
      <div>
        <span className="mb-1 block text-sm text-muted">{t.when}</span>
        <div className="flex flex-wrap gap-2" role="group" aria-label={t.when}>
          {CHOICES.map((c) => <Chip key={c.v} active={draft.choice === c.v} onClick={() => set({ choice: c.v })}>{c.label}</Chip>)}
        </div>
      </div>
      {draft.choice === 'prayer' && (
        <div className="grid grid-cols-2 gap-3">
          <Select label={t.prayerLabel} value={draft.prayer} onChange={(e) => set({ prayer: e.target.value as MomentDraft['prayer'] })}>
            {PRAYERS.map((p) => <option key={p} value={p}>{PrayerNameLabelAr[p]}</option>)}
          </Select>
          <Input label={t.offsetLabel} type="number" dir="ltr" inputMode="numeric" value={draft.offset} onChange={(e) => set({ offset: e.target.value })} />
          <div className="col-span-2"><Input label={t.dateLabel} type="date" dir="ltr" value={draft.date} onChange={(e) => set({ date: e.target.value })} /></div>
        </div>
      )}
      {draft.choice === 'at' && <Input label={t.atLabel} type="datetime-local" dir="ltr" value={draft.at} onChange={(e) => set({ at: e.target.value })} />}
      {draft.choice === 'date' && <Input label={t.dateLabel} type="date" dir="ltr" value={draft.date} onChange={(e) => set({ date: e.target.value })} />}
      {draft.choice !== 'none' ? (
        <div>
          <span className="mb-1 block text-sm text-muted">{t.remindBefore}</span>
          <div className="flex flex-wrap gap-2" role="group" aria-label={t.remindBefore}>
            {BEFORE_PRESETS.map((m) => <Chip key={m} active={draft.before.includes(m)} onClick={() => set({ before: toggleBefore(draft.before, m) })}>{t.before(m)}</Chip>)}
          </div>
        </div>
      ) : <p className="text-xs text-muted">{t.beforeNeedsMoment}</p>}
      <p className="text-xs text-muted" data-testid="web-reminder-note">{t.webNote}</p>
    </div>
  );
}
