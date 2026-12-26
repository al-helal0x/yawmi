// Member 3 — ideas inbox: status tabs, kind/tag filters, RPC search, pin & priority.
import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { Search } from 'lucide-react';
import { IdeaKindLabelAr, IdeaKindValues, IdeaStatusLabelAr, IdeaStatusValues, type IdeaKind, type IdeaStatus } from '@/shared/types/enums';
import type { Idea } from '@/shared/types/entities';
import { Button, EmptyState, PageHeader, Spinner } from '@/shared/ui';
import IdeaCard from './IdeaCard';
import { openQuickCapture } from './QuickCapture';
import { useOpenOnNew } from './openOnNew';
import { allTags, countByStatus, filterIdeas, sortIdeas } from './filter';
import { ideaPayload, useDebounced, useIdeaSearch, useIdeas, useSaveIdea } from './hooks';
import { Chip, ErrorNote } from './ui';
import { strings as s } from './strings';

export default function IdeasPage() {
  const { data: ideas = [], isLoading, error } = useIdeas();
  const save = useSaveIdea();
  const [status, setStatus] = useState<IdeaStatus>('inbox');
  const [kind, setKind] = useState<IdeaKind | 'all'>('all');
  const [tags, setTags] = useState<string[]>([]);
  const [q, setQ] = useState('');
  const dq = useDebounced(q, 300);
  const search = useIdeaSearch(dq, ideas);
  useOpenOnNew(openQuickCapture);

  const counts = useMemo(() => countByStatus(ideas), [ideas]);
  const tagList = useMemo(() => allTags(ideas), [ideas]);
  const visible = useMemo(() => sortIdeas(filterIdeas(search.results, { status, kind, tags })), [search.results, status, kind, tags]);

  const update = (i: Idea, patch: Partial<Idea>) => save.mutate({ ...ideaPayload(i), ...patch });
  const toggleTag = (t: string) => setTags((cur) => (cur.includes(t) ? cur.filter((x) => x !== t) : [...cur, t]));
  const filtered = q.trim() !== '' || kind !== 'all' || tags.length > 0;

  return (
    <div className="mx-auto max-w-3xl space-y-4">
      <PageHeader title={s.title} actions={<div className="flex items-center gap-3"><Link to="/tasks" className="text-sm text-brand">{s.tasksLink}</Link><Button onClick={openQuickCapture}>{s.add}</Button></div>} />

      <div className="relative">
        <Search size={16} className="pointer-events-none absolute start-3 top-1/2 -translate-y-1/2 text-muted" />
        <input value={q} onChange={(e) => setQ(e.target.value)} placeholder={s.search} aria-label={s.search}
          className="w-full rounded-xl border border-slate-200 bg-white py-2 pe-3 ps-9 text-sm outline-none focus:border-brand" />
      </div>
      {search.loading && <div className="text-sm text-muted">{s.searching}</div>}
      {search.failed && <div className="text-sm text-amber-600">{s.searchError}</div>}

      <div className="flex gap-2 overflow-x-auto pb-1" role="tablist" aria-label={s.status}>
        {IdeaStatusValues.map((v) => (
          <Chip key={v} active={status === v} onClick={() => setStatus(v)}>{IdeaStatusLabelAr[v]} ({counts[v]})</Chip>
        ))}
      </div>
      <div className="flex flex-wrap gap-2" aria-label={s.kind}>
        <Chip active={kind === 'all'} onClick={() => setKind('all')}>{s.all}</Chip>
        {IdeaKindValues.map((k) => <Chip key={k} active={kind === k} onClick={() => setKind(k)}>{IdeaKindLabelAr[k]}</Chip>)}
      </div>
      {tagList.length > 0 && (
        <div className="flex flex-wrap gap-2" aria-label={s.tags}>
          {tagList.map((t) => <Chip key={t} active={tags.includes(t)} onClick={() => toggleTag(t)}>#{t}</Chip>)}
        </div>
      )}

      <ErrorNote error={error ?? save.error} />
      {isLoading ? <Spinner /> : visible.length === 0 ? (
        filtered ? <EmptyState title={s.emptyFiltered} hint={s.emptyFilteredHint} /> : <EmptyState title={s.empty} hint={s.emptyHint} />
      ) : (
        <ul className="space-y-3">
          {visible.map((i) => (
            <li key={i.id}>
              <IdeaCard idea={i}
                onTogglePin={(x) => update(x, { pinned: !x.pinned })}
                onCyclePriority={(x) => update(x, { priority: (x.priority + 1) % 4 })}
                onStatusChange={(x, st) => update(x, { status: st })} />
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
