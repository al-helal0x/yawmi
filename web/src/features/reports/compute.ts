// Member 3 — local weekly report (Demo mode, and fallback when the Edge Function is unreachable).
// Output shape = contracts/edge_functions.md `weekly-report` response, field for field.
import type { Activity, CalEvent, Goal, Idea, JournalEntry, SleepLog, Trip } from '@/shared/types/entities';
import type { GoalDomain } from '@/shared/types/enums';
import { GoalDomainValues } from '@/shared/types/enums';
import { hhmmOn, toISODate } from '@/shared/lib/time';
import { sleepMinutes } from '../sleep/sleepStats';
import { tripMinutes } from '../places/tripStats';
import type { Gap, ResolvedBlock } from '@/shared/types/engine';
import type { BlockKind, IdeaStatus } from '@/shared/types/enums';
import { BlockKindValues } from '@/shared/types/enums';
import type { Adherence } from '../sleep/sleepAdherence';
import { routeStats, type RouteStat } from '../places/tripStats';
import type { PrayerDay } from '@/shared/types/entities';
import type { PrayerName } from '@/shared/types/enums';

export interface WeeklyReport {
  week_start: string; week_end: string;
  commute_min: number; free_min: number; invested_min: number;
  activities_count: number; ideas_captured: number; avg_sleep_min: number;
  goals: { goal_id: string; title: string; domain: GoalDomain; target_min: number; done_min: number }[];
  by_domain: Record<GoalDomain, number>;
  daily: { date: string; invested_min: number; sleep_min: number; mood: number | null; energy: number | null }[];
}

export interface ReportData {
  goals: Goal[]; activities: Activity[]; sleep: SleepLog[]; journal: JournalEntry[]; ideas: Idea[]; trips: Trip[]; events: CalEvent[];
}

export const addDaysISO = (iso: string, n: number): string => {
  const d = hhmmOn(iso, '00:00');
  return toISODate(new Date(d.getFullYear(), d.getMonth(), d.getDate() + n));
};

export function computeWeeklyReport(data: ReportData, weekStart: string): WeeklyReport {
  const dates = Array.from({ length: 7 }, (_, i) => addDaysISO(weekStart, i));
  const inWeek = (iso: string) => dates.includes(toISODate(new Date(iso)));
  const live = <T extends { deleted_at: string | null }>(xs: T[]) => xs.filter((x) => !x.deleted_at);

  const done = live(data.activities).filter((a) => a.status === 'done' && inWeek(a.started_at));
  const by_domain = Object.fromEntries(GoalDomainValues.map((d) => [d, 0])) as Record<GoalDomain, number>;
  const perGoal = new Map<string, number>();
  for (const a of done) {
    by_domain[a.domain] += a.duration_min;
    if (a.goal_id) perGoal.set(a.goal_id, (perGoal.get(a.goal_id) ?? 0) + a.duration_min);
  }

  const sleepByDay = new Map<string, number>(); // keyed by wake-up date
  for (const l of live(data.sleep)) if (inWeek(l.sleep_end)) { const k = toISODate(new Date(l.sleep_end)); sleepByDay.set(k, (sleepByDay.get(k) ?? 0) + sleepMinutes(l)); }
  const journalByDay = new Map(live(data.journal).map((j) => [j.entry_date, j]));

  const daily = dates.map((date) => ({
    date,
    invested_min: done.filter((a) => toISODate(new Date(a.started_at)) === date).reduce((n, a) => n + a.duration_min, 0),
    sleep_min: sleepByDay.get(date) ?? 0,
    mood: journalByDay.get(date)?.mood ?? null,
    energy: journalByDay.get(date)?.energy ?? null,
  }));

  const tripsInWeek = live(data.trips).filter((t) => inWeek(t.started_at));
  let commute_min = tripsInWeek.reduce((n, t) => n + (tripMinutes(t) ?? 0), 0);
  if (tripsInWeek.length === 0) {
    commute_min = live(data.events).filter((e) => e.kind === 'commute' && e.status !== 'skipped' && inWeek(e.starts_at))
      .reduce((n, e) => n + Math.max(0, Math.round((new Date(e.ends_at).getTime() - new Date(e.starts_at).getTime()) / 60000)), 0);
  }

  const sleepDays = [...sleepByDay.values()];
  return {
    week_start: weekStart, week_end: dates[6],
    commute_min, free_min: 0, // free_min needs the schedule engine; the contract allows clients to ignore it
    invested_min: done.reduce((n, a) => n + a.duration_min, 0),
    activities_count: done.length,
    ideas_captured: live(data.ideas).filter((i) => inWeek(i.created_at)).length,
    avg_sleep_min: sleepDays.length ? Math.round(sleepDays.reduce((a, b) => a + b, 0) / sleepDays.length) : 0,
    goals: live(data.goals).filter((g) => g.active).map((g) => ({ goal_id: g.id, title: g.title, domain: g.domain, target_min: g.weekly_target_min, done_min: perGoal.get(g.id) ?? 0 })),
    by_domain, daily,
  };
}

/** total progress across goals that have a target; each goal is capped at its target */
export function goalsProgress(goals: WeeklyReport['goals']): { done: number; target: number; pct: number } {
  const withTarget = goals.filter((g) => g.target_min > 0);
  const target = withTarget.reduce((n, g) => n + g.target_min, 0);
  const done = withTarget.reduce((n, g) => n + Math.min(g.done_min, g.target_min), 0);
  return { done, target, pct: target ? Math.round((done / target) * 100) : 0 };
}

export const hasAnyData = (r: WeeklyReport) => r.invested_min > 0 || r.avg_sleep_min > 0 || r.ideas_captured > 0 || r.commute_min > 0 || r.daily.some((d) => d.mood != null || d.energy != null);

export function delta(cur: number, prev: number): { diff: number; pct: number | null } {
  return { diff: cur - prev, pct: prev > 0 ? Math.round(((cur - prev) / prev) * 100) : null };
}

// ───────────────────────── Phase 2 — dashboard aggregations (contracts/dashboard_spec.md, algorithms.md §7) ─────────────────────────
const MS_MIN = 60000;
const minutesOf = (a: string | Date, b: string | Date) => Math.round((new Date(b).getTime() - new Date(a).getTime()) / MS_MIN);

/** §7 time_by_kind: minutes per block kind for ONE day. Overlaps: the block that starts first wins; gaps count as `free`. */
export function timeByKindForDay(blocks: ResolvedBlock[], gaps: Gap[]): Record<BlockKind, number> {
  const out = Object.fromEntries(BlockKindValues.map((k) => [k, 0])) as Record<BlockKind, number>;
  const sorted = blocks
    .map((b, i) => ({ b, i, s: new Date(b.start).getTime(), e: new Date(b.end).getTime() }))
    .filter((x) => Number.isFinite(x.s) && Number.isFinite(x.e) && x.e > x.s)
    .sort((a, b) => a.s - b.s || a.i - b.i);
  let cursor = -Infinity; // end of everything already claimed (earlier-starting blocks cover [their start, cursor])
  for (const x of sorted) {
    const from = Math.max(x.s, cursor);
    if (x.e > from) out[x.b.kind] += Math.round((x.e - from) / MS_MIN);
    cursor = Math.max(cursor, x.e);
  }
  out.free += gaps.reduce((n, g) => n + g.minutes, 0);
  return out;
}

export function timeByKind(days: { blocks: ResolvedBlock[]; gaps: Gap[] }[]): Record<BlockKind, number> {
  const total = Object.fromEntries(BlockKindValues.map((k) => [k, 0])) as Record<BlockKind, number>;
  for (const d of days) { const r = timeByKindForDay(d.blocks, d.gaps); for (const k of BlockKindValues) total[k] += r[k]; }
  return total;
}

export type DomainStackRow = { date: string } & Record<GoalDomain, number>;
/** Widget 3: 7 days × domain minutes (done activities). */
export function dailyDomainStack(activities: Activity[], weekStart: string): DomainStackRow[] {
  const rows = Array.from({ length: 7 }, (_, i) => ({ date: addDaysISO(weekStart, i), ...Object.fromEntries(GoalDomainValues.map((d) => [d, 0])) } as DomainStackRow));
  for (const a of activities) {
    if (a.deleted_at || a.status !== 'done') continue;
    const row = rows.find((r) => r.date === toISODate(new Date(a.started_at)));
    if (row) row[a.domain] += a.duration_min;
  }
  return rows;
}

/** Days of the week that have passed, counting today (0 for a future week, 7 for a past week). */
export function elapsedDays(weekStart: string, today: string): number {
  if (today < weekStart) return 0;
  const end = addDaysISO(weekStart, 6);
  if (today > end) return 7;
  return Math.round((hhmmOn(today, '12:00').getTime() - hhmmOn(weekStart, '12:00').getTime()) / 86400000) + 1;
}

export interface GoalBar { goal_id: string; title: string; domain: GoalDomain; target_min: number; done_min: number; expected_min: number; pct: number }
/** Widget 4: goals with a target, most behind first (lowest done/target), with the “expected by today” mark. */
export function goalBars(goals: WeeklyReport['goals'], weekStart: string, today: string): GoalBar[] {
  const el = elapsedDays(weekStart, today);
  return goals.filter((g) => g.target_min > 0)
    .map((g) => ({ ...g, expected_min: Math.round((g.target_min * el) / 7), pct: Math.round((g.done_min / g.target_min) * 100) }))
    .sort((a, b) => a.done_min / a.target_min - b.done_min / b.target_min || a.title.localeCompare(b.title, 'ar'));
}

// ---- Widget 7: Gantt ----
export interface GanttSegment { type: 'block' | 'gap'; kind?: BlockKind; title: string; startMin: number; endMin: number }
export interface GanttRow { date: string; segments: GanttSegment[]; prayers: { name: PrayerName; min: number }[] }
const hhmmToMin = (v: string) => { const [h, m] = v.slice(0, 5).split(':').map(Number); return h * 60 + m; };

/** One row per date on a 0–1440 axis; items crossing midnight are split between the two rows. */
export function ganttRows(dates: string[], items: { blocks: ResolvedBlock[]; gaps: Gap[] }[], prayers: (PrayerDay | undefined)[]): GanttRow[] {
  const rows: GanttRow[] = dates.map((date, i) => ({
    date, segments: [],
    prayers: prayers[i] ? (['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as PrayerName[]).map((name) => ({ name, min: hhmmToMin(prayers[i]![name]) })) : [],
  }));
  const place = (s: Date, e: Date, seg: Omit<GanttSegment, 'startMin' | 'endMin'>) => {
    for (const row of rows) {
      const ds = hhmmOn(row.date, '00:00'), de = new Date(ds.getFullYear(), ds.getMonth(), ds.getDate() + 1);
      const a = Math.max(s.getTime(), ds.getTime()), b = Math.min(e.getTime(), de.getTime());
      if (b > a) row.segments.push({ ...seg, startMin: Math.round((a - ds.getTime()) / MS_MIN), endMin: Math.round((b - ds.getTime()) / MS_MIN) });
    }
  };
  const seen = new Set<string>();
  for (const it of items) {
    for (const b of it.blocks) {
      const key = `b|${b.routineId}|${b.eventId}|${b.start}|${b.end}`;
      if (seen.has(key)) continue; seen.add(key);
      place(new Date(b.start), new Date(b.end), { type: 'block', kind: b.kind, title: b.title });
    }
    for (const g of it.gaps) place(new Date(g.start), new Date(g.end), { type: 'gap', title: '' });
  }
  for (const r of rows) r.segments.sort((x, y) => x.startMin - y.startMin);
  return rows;
}

// ---- Widget 1: KPIs ----
export interface Kpi { value: number | null; prev: number | null; diff: number | null; pct: number | null }
export interface Kpis { invested_min: Kpi; adherence_pct: Kpi; goals_pct: Kpi; commute_hours: Kpi }
const kpi = (value: number | null, prev: number | null, relative: boolean): Kpi => {
  if (value == null || prev == null) return { value, prev, diff: null, pct: null };
  const d = delta(value, prev);
  return { value, prev, diff: d.diff, pct: relative ? d.pct : d.diff }; // adherence/goals are already % → change in points
};
const round1 = (n: number) => Math.round(n * 10) / 10;
export function computeKpis(cur: WeeklyReport, prev: WeeklyReport, curAdh: Adherence, prevAdh: Adherence): Kpis {
  return {
    invested_min: kpi(cur.invested_min, prev.invested_min, true),
    adherence_pct: kpi(curAdh.bedtime_rate_pct ?? null, prevAdh.bedtime_rate_pct ?? null, false),
    goals_pct: kpi(goalsProgress(cur.goals).target ? goalsProgress(cur.goals).pct : null, goalsProgress(prev.goals).target ? goalsProgress(prev.goals).pct : null, false),
    commute_hours: kpi(round1(cur.commute_min / 60), round1(prev.commute_min / 60), true),
  };
}

// ---- Widget 9: ideas funnel ----
export function ideasFunnel(ideas: Idea[]): Record<IdeaStatus, number> {
  const out: Record<IdeaStatus, number> = { inbox: 0, active: 0, done: 0, archived: 0 };
  for (const i of ideas) if (!i.deleted_at) out[i.status] += 1;
  return out;
}

// ---- Widget 10: trips per route ----
export function weekTripRoutes(trips: Trip[], weekStart: string): RouteStat[] {
  const days = Array.from({ length: 7 }, (_, i) => addDaysISO(weekStart, i));
  return routeStats(trips.filter((t) => days.includes(toISODate(new Date(t.started_at)))));
}

// ---- Widget 11: insights (rules verbatim from dashboard_spec.md) ----
export type InsightId = 'bedtime_late' | 'bedtime_streak' | 'goal_behind' | 'best_day' | 'free_unused' | 'inbox_backlog' | 'commute_up';
export interface Insight { id: InsightId; priority: number; text: string }
export interface InsightInput {
  adherence: Adherence; hasBedtimeTarget: boolean;
  goals: GoalBar[]; elapsed: number;
  daily: WeeklyReport['daily']; freeMin: number; investedMin: number;
  inboxCount: number; commuteMin: number; prevCommuteMin: number;
  dayName: (dateISO: string) => string;
}
const MAX_INSIGHTS = 4;

export function buildInsights(i: InsightInput): Insight[] {
  const out: Insight[] = [];
  const a = i.adherence;
  // 1 — late bedtime
  if (i.hasBedtimeTarget && a.tracked_nights >= 3 && (a.bedtime_rate_pct ?? 100) < 60) {
    const missed = a.nights.filter((n) => n.bedtime_met === false);
    const late = missed.filter((n) => (n.bedtime_dev_min ?? 0) > 0);
    if (late.length) {
      const avgLate = Math.round(late.reduce((s, n) => s + (n.bedtime_dev_min as number), 0) / late.length);
      out.push({ id: 'bedtime_late', priority: 1, text: `تأخرتَ عن موعد نومك في ${missed.length} من ${a.tracked_nights} ليالٍ، بمتوسط ${avgLate} دقيقة.` });
    }
  }
  // 2 — streak
  if ((a.bedtime_streak ?? 0) >= 3) out.push({ id: 'bedtime_streak', priority: 2, text: `التزمتَ بموعد نومك ${a.bedtime_streak} ليالٍ متتالية. استمر!` });
  // 3 — a goal far behind late in the week (the most behind one)
  if (i.elapsed >= 5) {
    const g = i.goals.find((x) => x.target_min > 0 && x.pct < 40);
    if (g) out.push({ id: 'goal_behind', priority: 3, text: `هدف «${g.title}» متأخر: أنجزتَ ${g.pct}% والأسبوع يوشك على الانتهاء.` });
  }
  // 4 — best day
  const best = [...i.daily].sort((x, y) => y.invested_min - x.invested_min || x.date.localeCompare(y.date))[0];
  if (best && best.invested_min > 0) out.push({ id: 'best_day', priority: 4, text: `أفضل أيامك إنجازاً هو ${i.dayName(best.date)} (${best.invested_min} دقيقة).` });
  // 5 — unused free time
  if (i.freeMin - i.investedMin >= 300) out.push({ id: 'free_unused', priority: 5, text: `لديك حوالي ${Math.round((i.freeMin - i.investedMin) / 60)} ساعات فراغ لم تُسجّل لها نشاطاً هذا الأسبوع.` });
  // 6 — inbox backlog
  if (i.inboxCount >= 10) out.push({ id: 'inbox_backlog', priority: 6, text: `لديك ${i.inboxCount} فكرة في الوارد؛ خصص 10 دقائق لفرزها.` });
  // 7 — commute up ≥ 20 %
  if (i.prevCommuteMin > 0) {
    const pct = Math.round(((i.commuteMin - i.prevCommuteMin) / i.prevCommuteMin) * 100);
    if (pct >= 20) out.push({ id: 'commute_up', priority: 7, text: `زادت مواصلاتك ${pct}% عن الأسبوع الماضي.` });
  }
  return out.sort((x, y) => x.priority - y.priority).slice(0, MAX_INSIGHTS);
}
