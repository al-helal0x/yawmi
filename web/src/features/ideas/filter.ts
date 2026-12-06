// Member 3 — pure helpers for the ideas list (unit-tested in ideas.test.ts)
import type { Idea } from '@/shared/types/entities';
import type { IdeaKind, IdeaStatus } from '@/shared/types/enums';

export interface IdeaFilter { status: IdeaStatus; kind: IdeaKind | 'all'; tags: string[] }

export function parseTags(raw: string): string[] {
  const seen = new Set<string>();
  for (const t of raw.split(/[,،\s]+/)) {
    const clean = t.replace(/^#+/, '').trim();
    if (clean) seen.add(clean);
  }
  return [...seen];
}

/** Local text search used in Demo mode and as fallback when the RPC fails. */
export function localSearch(ideas: Idea[], q: string): Idea[] {
  const terms = q.trim().toLowerCase().split(/\s+/).filter(Boolean);
  if (!terms.length) return ideas;
  return ideas.filter((i) => {
    const hay = `${i.title} ${i.body ?? ''}`.toLowerCase();
    return terms.every((t) => hay.includes(t));
  });
}

export function filterIdeas(ideas: Idea[], f: IdeaFilter): Idea[] {
  // phase 3b §8: tasks live in /tasks, so the default (kind = all) view hides kind='task'
  return ideas.filter((i) => !i.deleted_at && i.status === f.status
    && (f.kind === 'all' ? i.kind !== 'task' : i.kind === f.kind)
    && f.tags.every((t) => (i.tags ?? []).includes(t)));
}

/** pinned first, then higher priority, then most recently updated */
export function sortIdeas(ideas: Idea[]): Idea[] {
  return [...ideas].sort((a, b) =>
    Number(b.pinned) - Number(a.pinned)
    || b.priority - a.priority
    || b.updated_at.localeCompare(a.updated_at));
}

export function countByStatus(ideas: Idea[]): Record<IdeaStatus, number> {
  const out: Record<IdeaStatus, number> = { inbox: 0, active: 0, done: 0, archived: 0 };
  for (const i of ideas) if (!i.deleted_at && i.kind !== 'task') out[i.status] += 1;
  return out;
}

export function allTags(ideas: Idea[]): string[] {
  const s = new Set<string>();
  for (const i of ideas) if (!i.deleted_at) for (const t of i.tags ?? []) s.add(t);
  return [...s].sort((a, b) => a.localeCompare(b, 'ar'));
}

const PRAYER_AR: Record<string, string> = { fajr: 'الفجر', sunrise: 'الشروق', dhuhr: 'الظهر', asr: 'العصر', maghrib: 'المغرب', isha: 'العشاء' };
/** «الفجر + 15 د» / «المغرب − 30 د» / «عند العشاء»; null when the idea has no prayer-linked reminder. */
export function prayerReminderLabel(i: Pick<Idea, 'remind_prayer' | 'remind_offset_min'>): string | null {
  if (!i.remind_prayer) return null;
  const off = i.remind_offset_min ?? 0;
  const name = PRAYER_AR[i.remind_prayer] ?? i.remind_prayer;
  return off === 0 ? `عند ${name}` : `${name} ${off > 0 ? '+' : '−'} ${Math.abs(off)} د`;
}
