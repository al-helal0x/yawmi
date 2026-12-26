// Member 3 (round I, 3-d) — «ماذا أفعل؟» (contracts/today_v2.md §5 and §6). Pure.
// `today` / `tomorrow` arrive already ordered (dayTasks). Tasks have no duration, so `minutes` does not filter them;
// `gapSuggestions` are the existing free-time suggestions, computed by the caller for those minutes.
import type { Idea } from '@/shared/types/entities';
import type { Suggestion } from '@/shared/types/engine';
import { todayStrings } from './strings';

export interface Option { kind: 'task' | 'quran' | 'goal' | 'rest'; id?: string; title: string }
export interface FreeOptionsInput {
  minutes: number;
  today: readonly Idea[];
  tomorrow: readonly Idea[];
  /** How many items of today's ward are still left (0 = nothing to offer). */
  quranRemaining: number;
  gapSuggestions: readonly Pick<Suggestion, 'goalId' | 'title'>[];
}

const MAX_TODAY = 3;
const MAX_TOMORROW = 3;
const MAX_GOALS = 2;

const taskOption = (t: Idea): Option => ({ kind: 'task', id: t.id, title: t.title });

export function freeOptions(i: FreeOptionsInput): Option[] {
  const quran: Option[] = i.quranRemaining > 0 ? [{ kind: 'quran', title: todayStrings.quranOption(i.quranRemaining) }] : [];
  return [
    ...i.today.slice(0, MAX_TODAY).map(taskOption),
    ...i.tomorrow.slice(0, MAX_TOMORROW).map(taskOption),
    ...quran,
    ...i.gapSuggestions.slice(0, MAX_GOALS).map((g): Option => ({ kind: 'goal', id: g.goalId ?? undefined, title: g.title })),
    { kind: 'rest', title: todayStrings.restOption },
  ];
}
