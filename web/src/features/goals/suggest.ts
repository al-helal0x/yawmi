// Member 3 — suggestForGap, implemented per contracts/algorithms.md §3 (web twin of M5's suggest_for_gap.dart).
import type { Activity, Goal } from '@/shared/types/entities';
import type { Suggestion } from '@/shared/types/engine';
import type { GoalDomain } from '@/shared/types/enums';
import { hhmmOn } from '@/shared/lib/time';
import { HABIT_REASON_MIN_COUNT, habitCount, habitFactor, habitItemOf, minuteOfDay, type HabitItem } from './habit';
import { habitStrings } from './strings.habit';
import { goalPaceTenths, pagesForGap, usesPages } from './pace';
import { pagesStrings } from './strings.pages';

export interface GapSuggestionInput { gapMin: number; goals: Goal[]; activities: Activity[]; weekStartISO: string;
  /** Optional (round D): when given, each goal's score is boosted by its habit_count around this time. Without it the result is exactly the old one. */
  now?: Date;
  /** Optional (round E): the usable part of the gap, for the «≈ N صفحة» hint of pages goals (default: gapMin). */
  usableMin?: number;
}

import { MIN_GAP_MIN } from '@/shared/constants/phase4';
export { MIN_GAP_MIN } from '@/shared/constants/phase4';
export const MAX_SUGGESTION_MIN = 120;
export const MAX_RESULTS = 3;
const SHORT_GAP_LT = 30;
const LONG_GAP_GTE = 90;
const SHORT_PREFERRED: GoalDomain[] = ['quran', 'reading'];
const LONG_PREFERRED: GoalDomain[] = ['course', 'study', 'skill'];
const PREFERRED_BOOST = 1.5;

/** domain name with the Arabic definite article, for the sentence «هدف القراءة» */
const DOMAIN_WITH_ARTICLE: Record<GoalDomain, string> = { reading: 'القراءة', skill: 'المهارة', quran: 'القرآن', study: 'الدراسة', course: 'الكورس', other: '' };

const roundTo5 = (n: number) => Math.round(n / 5) * 5;

export function reasonFor(goal: Goal, remaining: number): string {
  const art = DOMAIN_WITH_ARTICLE[goal.domain];
  const what = art ? `هدف ${art}` : `هدف «${goal.title}»`;
  return `متبقي لك ${remaining} دقيقة من ${what} هذا الأسبوع`;
}

export function suggestForGap(i: GapSuggestionInput): Suggestion[] {
  if (i.gapMin < MIN_GAP_MIN) return [];

  const ws = hhmmOn(i.weekStartISO, '00:00');
  const we = new Date(ws.getFullYear(), ws.getMonth(), ws.getDate() + 7);
  const preferred = i.gapMin < SHORT_GAP_LT ? SHORT_PREFERRED : i.gapMin >= LONG_GAP_GTE ? LONG_PREFERRED : [];

  const doneThisWeek = new Map<string, number>(); // goal_id -> minutes
  const lastActivity = new Map<string, number>(); // goal_id -> latest done started_at (ms)
  for (const a of i.activities) {
    if (a.deleted_at || a.status !== 'done' || !a.goal_id) continue;
    const t = new Date(a.started_at).getTime();
    if (Number.isNaN(t)) continue;
    lastActivity.set(a.goal_id, Math.max(lastActivity.get(a.goal_id) ?? -Infinity, t));
    if (t >= ws.getTime() && t < we.getTime()) doneThisWeek.set(a.goal_id, (doneThisWeek.get(a.goal_id) ?? 0) + a.duration_min);
  }

  // habit history per goal (only when `now` is given): days_ago / start_minute in the user's local time
  const habitItems = new Map<string, HabitItem[]>();
  if (i.now) {
    for (const a of i.activities) {
      if (!a.goal_id) continue;
      const it = habitItemOf(a.started_at, a.status, !!a.deleted_at, i.now);
      if (!it) continue;
      const list = habitItems.get(a.goal_id);
      if (list) list.push(it); else habitItems.set(a.goal_id, [it]);
    }
  }
  const nowMinute = i.now ? minuteOfDay(i.now) : 0;

  const ranked = i.goals
    .filter((g) => g.active && !g.deleted_at && g.weekly_target_min > 0)
    .map((g) => {
      const remaining = g.weekly_target_min - (doneThisWeek.get(g.id) ?? 0);
      const count = i.now ? habitCount(habitItems.get(g.id) ?? [], nowMinute) : 0;
      const habitBase = count > 0 ? (remaining / g.weekly_target_min) * habitFactor(count) : remaining / g.weekly_target_min;
      return { g, remaining, count, score: preferred.includes(g.domain) ? habitBase * PREFERRED_BOOST : habitBase, last: lastActivity.get(g.id) ?? -Infinity };
    })
    .filter((x) => x.remaining > 0)
    // highest score first; on a tie the goal whose last activity is the oldest (never done = oldest) goes first
    .sort((a, b) => b.score - a.score || a.last - b.last || a.g.id.localeCompare(b.g.id));

  // pages hint (round E): only for goals counted in pages, only when a pace exists (no invented number); never changes the order
  const hintNow = i.now ?? new Date();
  const usable = i.usableMin ?? i.gapMin;
  const pagesHint = (g: Goal): string => {
    if (!usesPages(g)) return '';
    const tenths = goalPaceTenths(g.id, i.activities, hintNow);
    if (tenths == null) return '';
    const n = pagesForGap(usable, tenths);
    return n >= 1 ? ` — ${pagesStrings.approxPages(n)}` : '';
  };

  return ranked.slice(0, MAX_RESULTS).map(({ g, remaining, count }) => ({
    goalId: g.id,
    title: g.title,
    domain: g.domain,
    minutes: Math.max(5, roundTo5(Math.min(remaining, i.gapMin, MAX_SUGGESTION_MIN))),
    reason: (count >= HABIT_REASON_MIN_COUNT ? `${reasonFor(g, remaining)} — ${habitStrings.habitReason}` : reasonFor(g, remaining)) + pagesHint(g),
  }));
}
