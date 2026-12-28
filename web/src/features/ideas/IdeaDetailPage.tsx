// Member 3 — idea details/editing + conversion of the idea into a goal.
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useEffect, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { PrayerNameLabelAr, PrayerNameValues, type PrayerName, IdeaKindLabelAr, IdeaKindValues, IdeaStatusLabelAr, IdeaStatusValues, GoalDomainLabelAr, GoalDomainValues, type GoalDomain, type IdeaKind, type IdeaStatus } from '@/shared/types/enums';
import type { Idea } from '@/shared/types/entities';
import { Button, EmptyState, Input, Spinner } from '@/shared/ui';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import { usePrayerTimes } from '@/features/prayer/usePrayerTimes';
import { addMinutes, hhmmOn, toISODate } from '@/shared/lib/time';
import { ideaPayload, useDeleteIdea, useIdeas, useSaveIdea } from './hooks';
import { parseTags } from './filter';
import { detailRemindColumns } from './taskMoment';
import { ErrorNote, Select, Textarea, cardClass, toLocalInput } from './ui';
import { strings as s } from './strings';

const isHttp = (v: string) => /^https?:\/\/\S+$/i.test(v);
const domainForKind = (k: IdeaKind): GoalDomain => (k === 'book' ? 'reading' : k === 'skill' ? 'skill' : 'other');

export default function IdeaDetailPage() {
  const { id } = useParams();
  const nav = useNavigate();
  const { data: ideas = [], isLoading } = useIdeas();
  const idea = ideas.find((i) => i.id === id);
  if (isLoading) return <Spinner />;
  if (!idea) return <div className="mx-auto max-w-2xl"><EmptyState title={s.notFound} /><div className="text-center"><Link className="text-brand" to="/ideas">{s.back}</Link></div></div>;
  return <Editor key={idea.id} idea={idea} onGone={() => nav('/ideas')} />;
}

function Editor({ idea, onGone }: { idea: Idea; onGone: () => void }) {
  const save = useSaveIdea();
  const del = useDeleteIdea();
  const saveGoal = useUpsertRow('goals');
  const { data: goals = [] } = useRows('goals');

  const opened = useOpenedRev(idea);
  const [title, setTitle] = useState(idea.title);
  const [body, setBody] = useState(idea.body ?? '');
  const [kind, setKind] = useState<IdeaKind>(idea.kind);
  const [status, setStatus] = useState<IdeaStatus>(idea.status);
  const [priority, setPriority] = useState(idea.priority);
  const [tags, setTags] = useState((idea.tags ?? []).join(', '));
  const [link, setLink] = useState(idea.link_url ?? '');
  const [remind, setRemind] = useState(toLocalInput(idea.remind_at));
  const [author, setAuthor] = useState(String(idea.meta?.author ?? ''));
  const [pages, setPages] = useState(idea.meta?.pages != null ? String(idea.meta.pages) : '');
  const [pinned, setPinned] = useState(idea.pinned);
  const tomorrow = () => { const d = new Date(); d.setDate(d.getDate() + 1); return toISODate(d); };
  const [rPrayer, setRPrayer] = useState<PrayerName | ''>(idea.remind_prayer ?? '');
  const [rOffset, setROffset] = useState(String(idea.remind_offset_min ?? 0));
  const [rDate, setRDate] = useState(idea.remind_date ?? '');
  const [err, setErr] = useState('');
  const [done, setDone] = useState(false);
  const [goalOpen, setGoalOpen] = useState(false);
  const [domain, setDomain] = useState<GoalDomain>(domainForKind(idea.kind));
  const [target, setTarget] = useState('120');

  useEffect(() => { if (done) { const t = setTimeout(() => setDone(false), 1800); return () => clearTimeout(t); } }, [done]);

  const linkedGoalId = typeof idea.meta?.goal_id === 'string' ? idea.meta.goal_id : null;
  const linkedGoal = linkedGoalId ? goals.find((g) => g.id === linkedGoalId && !g.deleted_at) : undefined;

  const buildMeta = (extra: Record<string, unknown> = {}): Record<string, unknown> => {
    const meta: Record<string, unknown> = { ...(idea.meta ?? {}), ...extra };
    if (kind === 'book') {
      if (author.trim()) meta.author = author.trim(); else delete meta.author;
      const n = Number(pages);
      if (pages.trim() && Number.isFinite(n) && n > 0) meta.pages = Math.round(n); else delete meta.pages;
    }
    return meta;
  };

  const onSave = () => {
    setErr('');
    if (!title.trim()) return setErr(s.titleRequired);
    if (link.trim() && !isHttp(link.trim())) return setErr(s.fieldLinkInvalid);
    const off = Number(rOffset);
    if (rPrayer && !/^\d{4}-\d{2}-\d{2}$/.test(rDate)) return setErr(s.remindDateRequired);
    if (rPrayer && (!Number.isInteger(off) || Math.abs(off) > 720)) return setErr(s.remindOffsetInvalid);
    save.mutate({
      ...opened,
      ...ideaPayload(idea), title: title.trim(), body: body.trim() || null, kind, status, priority, tags: parseTags(tags),
      link_url: link.trim() || null, ...detailRemindColumns(idea, { remindLocal: remind, prayer: rPrayer, offset: off, date: rDate }), meta: buildMeta(), pinned,
    }, { onSuccess: () => setDone(true), onError: (e) => setErr(e instanceof Error ? e.message : String(e)) });
  };

  const onDelete = () => {
    if (!window.confirm(s.confirmDelete)) return;
    del.mutate(idea.id, { onSuccess: onGone });
  };

  const onConvert = async () => {
    setErr('');
    const t = Number(target);
    if (!Number.isFinite(t) || t < 0) return;
    try {
      const goalId = crypto.randomUUID();
      await saveGoal.mutateAsync({ id: goalId, title: title.trim() || idea.title, domain, weekly_target_min: Math.round(t), color: null, active: true });
      await save.mutateAsync({ ...opened, ...ideaPayload(idea), title: title.trim() || idea.title, meta: buildMeta({ goal_id: goalId }) });
      setGoalOpen(false);
    } catch (e) { setErr(e instanceof Error ? e.message : String(e)); }
  };

  return (
    <div className="mx-auto max-w-2xl space-y-3">
      <Link to="/ideas" className="inline-flex min-h-11 items-center text-sm text-brand">← {s.back}</Link>
      <h2 className="break-words text-[15px] font-bold">{idea.title}</h2>
      {kind === 'task' && <div className="rounded-xl bg-brand-light p-3 text-sm text-brand-dark">{s.taskHint}</div>}
      <div className={`${cardClass} space-y-3 p-3.5`}>
        <Input label={s.fieldTitle} value={title} onChange={(e) => setTitle(e.target.value)} />
        <Textarea label={s.fieldBody} rows={5} value={body} onChange={(e) => setBody(e.target.value)} />
        <div className="grid grid-cols-2 gap-3">
          <Select label={s.kind} value={kind} onChange={(e) => setKind(e.target.value as IdeaKind)}>
            {IdeaKindValues.map((k) => <option key={k} value={k}>{IdeaKindLabelAr[k]}</option>)}
          </Select>
          <Select label={s.status} value={status} onChange={(e) => setStatus(e.target.value as IdeaStatus)}>
            {IdeaStatusValues.map((k) => <option key={k} value={k}>{IdeaStatusLabelAr[k]}</option>)}
          </Select>
          <Select label={s.priority} value={priority} onChange={(e) => setPriority(Number(e.target.value))}>
            {s.priorityNames.map((n, i) => <option key={n} value={i}>{n}</option>)}
          </Select>
          <label className="flex items-end gap-2 pb-2 text-sm"><input type="checkbox" checked={pinned} onChange={(e) => setPinned(e.target.checked)} /> {s.pin}</label>
        </div>
        {kind === 'book' && (
          <div className="grid grid-cols-2 gap-3">
            <Input label={s.fieldAuthor} value={author} onChange={(e) => setAuthor(e.target.value)} />
            <Input label={s.fieldPages} type="number" min={1} value={pages} onChange={(e) => setPages(e.target.value)} />
          </div>
        )}
        <Input label={s.tags} value={tags} onChange={(e) => setTags(e.target.value)} placeholder={s.captureTags} />
        <Input label={s.fieldLink} dir="ltr" inputMode="url" placeholder="https://" value={link} onChange={(e) => setLink(e.target.value)} />
        <Input label={s.fieldRemind} type="datetime-local" value={remind} onChange={(e) => setRemind(e.target.value)} />
        <fieldset className="space-y-3 rounded-xl border border-line p-3" data-testid="prayer-reminder">
          <legend className="px-1 text-sm font-medium">🕌 {s.remindPrayerTitle}</legend>
          <div className="grid grid-cols-3 gap-3">
            <Select label={s.remindPrayer} value={rPrayer} onChange={(e) => { const v = e.target.value as PrayerName | ''; setRPrayer(v); if (v && !rDate) setRDate(tomorrow()); }}>
              <option value="">{s.remindNoPrayer}</option>
              {PrayerNameValues.map((p) => <option key={p} value={p}>{PrayerNameLabelAr[p]}</option>)}
            </Select>
            <Input label={s.remindOffset} type="number" step={5} disabled={!rPrayer} value={rOffset} onChange={(e) => setROffset(e.target.value)} />
            <Input label={s.remindDate} type="date" disabled={!rPrayer} value={rDate} onChange={(e) => setRDate(e.target.value)} />
          </div>
          {rPrayer && /^\d{4}-\d{2}-\d{2}$/.test(rDate) && Number.isInteger(Number(rOffset)) && <PrayerPreview date={rDate} prayer={rPrayer} offset={Number(rOffset)} />}
          <p className="text-xs text-muted">{s.remindPrayerHint}</p>
        </fieldset>
        <ErrorNote error={err || null} />
        <div className="flex items-center gap-2">
          <Button className="min-h-11" onClick={onSave} disabled={save.isPending}>{s.save}</Button>
          <Button className="min-h-11" variant="danger" onClick={onDelete}>{s.delete}</Button>
          {done && <span className="text-sm text-brand" aria-live="polite">✓ {s.saved}</span>}
        </div>
      </div>

      <div className={`${cardClass} space-y-3 p-3.5`}>
        <div className="text-[15px] font-bold">{s.toGoal}</div>
        {linkedGoalId ? (
          <div className="text-sm">{s.goalLinked}{linkedGoal ? `: «${linkedGoal.title}»` : ''} — <Link to="/goals" className="text-brand">{s.goalOpen}</Link></div>
        ) : goalOpen ? (
          <div className="space-y-3">
            <div className="grid grid-cols-2 gap-3">
              <Select label={s.goalDomain} value={domain} onChange={(e) => setDomain(e.target.value as GoalDomain)}>
                {GoalDomainValues.map((d) => <option key={d} value={d}>{GoalDomainLabelAr[d]}</option>)}
              </Select>
              <Input label={s.goalTargetMin} type="number" min={0} step={5} value={target} onChange={(e) => setTarget(e.target.value)} />
            </div>
            <div className="flex gap-2"><Button onClick={onConvert}>{s.goalCreate}</Button><Button variant="ghost" onClick={() => setGoalOpen(false)}>{s.cancel}</Button></div>
          </div>
        ) : (
          <div className="flex items-center justify-between gap-2"><span className="text-sm text-muted">{s.toGoalHint}</span><Button onClick={() => setGoalOpen(true)}>{s.toGoal}</Button></div>
        )}
      </div>
    </div>
  );
}

const pad = (n: number) => String(n).padStart(2, '0');
/** Shows the resulting reminder time for the chosen prayer/offset/date (read-only use of the prayer hook). */
function PrayerPreview({ date, prayer, offset }: { date: string; prayer: PrayerName; offset: number }) {
  const { data, isLoading } = usePrayerTimes(date);
  if (isLoading) return <div className="text-xs text-muted">{s.remindLoading}</div>;
  const hhmm = data?.[prayer];
  if (!hhmm) return <div className="text-xs text-muted">{s.remindNoTimes}</div>;
  const at = addMinutes(hhmmOn(date, hhmm.slice(0, 5)), offset);
  return <div className="text-sm text-brand" aria-live="polite">{s.remindWillAt(`${pad(at.getHours())}:${pad(at.getMinutes())}`, toISODate(at) === date ? PrayerNameLabelAr[prayer] : `${PrayerNameLabelAr[prayer]}، ${toISODate(at)}`)}</div>;
}
