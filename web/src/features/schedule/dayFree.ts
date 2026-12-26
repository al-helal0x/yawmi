// OWNER: Member 2 — glue of §4 and §5 (contracts/today_v2.md): which rows each tab shows, the free minutes, what the timer starts. Pure.
import { MIN_GAP_MIN } from '@/shared/constants/phase4';
import type { Idea } from '@/shared/types/entities';
import type { Gap, Suggestion } from '@/shared/types/engine';
import { gapRemaining } from './engine/buildDay';
import type { StartInput } from './timer/useTimer';

export type TaskTab = 'today' | 'tomorrow';

/** A ticked task stays in the tab it was ticked from, so it can be un-ticked on the same row. */
export function tabRows(
  lists: { today: Idea[]; tomorrow: Idea[]; doneToday: Idea[] }, tickedInTomorrow: ReadonlySet<string>, tab: TaskTab,
): Idea[] {
  return [...lists[tab], ...lists.doneToday.filter((i) => tickedInTomorrow.has(i.id) === (tab === 'tomorrow'))];
}

/** Usable minutes left in the gap running now; null outside a gap or under the minimum. */
export function freeMinutes(gaps: Gap[], now: Date, marginPct: number): number | null {
  const t = now.getTime();
  const gap = gaps.find((g) => Date.parse(g.start) <= t && t < Date.parse(g.end));
  const rem = gap ? gapRemaining(gap, now, marginPct) : null;
  return rem && rem.usableMinutes >= MIN_GAP_MIN ? rem.usableMinutes : null;
}

/** The existing timer for a chosen task (no goal row) or goal suggestion. */
export function timerInput(option: { kind: 'task' | 'goal'; id?: string; title: string }, minutes: number, suggestions: Suggestion[]): StartInput {
  const s = option.kind === 'goal' ? suggestions.find((x) => (x.goalId ?? undefined) === option.id && (option.id !== undefined || x.title === option.title)) : undefined;
  return {
    mode: 'whole_gap', plannedMin: minutes,
    goal: { goalId: s?.goalId ?? null, title: option.title, domain: s?.domain ?? 'other' },
  };
}
