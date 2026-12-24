// حساب التقرير الأسبوعي (دالة نقية). الشكل مطابق لـ contracts/edge_functions.md:
// أصفار لا null عند غياب البيانات، و daily يحوي 7 أيام دائماً.

export const DOMAINS = ['reading', 'skill', 'quran', 'study', 'course', 'other'] as const;
export type Domain = (typeof DOMAINS)[number];

export interface TripRow { started_at: string; ended_at: string | null; duration_min: number | null }
export interface EventRow { kind: string; status: string; starts_at: string; ends_at: string }
export interface ActivityRow { goal_id: string | null; domain: string; started_at: string; duration_min: number; status: string; pages?: number | null }
export interface SleepRow { sleep_start: string; sleep_end: string }
export interface JournalRow { entry_date: string; mood: number | null; energy: number | null }
export interface IdeaRow { created_at: string }
export interface GoalRow { id: string; title: string; domain: string; weekly_target_min: number; active: boolean; unit?: string; weekly_target_pages?: number }

/** صفوف غير محذوفة ناعماً، ضمن نافذة مبسّطة حول الأسبوع (التصفية الدقيقة تتم هنا بمنطقة المستخدم). */
export interface ReportData {
  timezone: string;
  trips: TripRow[];
  events: EventRow[];
  activities: ActivityRow[];
  sleep_logs: SleepRow[];
  journal: JournalRow[];
  ideas: IdeaRow[];
  goals: GoalRow[];
}

export interface WeeklyReport {
  week_start: string;
  week_end: string;
  commute_min: number;
  free_min: number;
  invested_min: number;
  activities_count: number;
  ideas_captured: number;
  avg_sleep_min: number;
  /** `pages` لأهداف الصفحات فقط (unit = pages | both)، بالشكل نفسه في حساب الويب المحلي. */
  goals: { goal_id: string; title: string; domain: string; target_min: number; done_min: number; pages?: { target: number; done: number } }[];
  by_domain: Record<Domain, number>;
  daily: { date: string; invested_min: number; sleep_min: number; mood: number | null; energy: number | null }[];
}

const DAY_MS = 86_400_000;
export const DEFAULT_SLEEP_MIN = 480; // افتراض 8 ساعات لليلة بلا تسجيل (لتقدير free_min فقط)

export function isRealDate(s: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  const d = new Date(`${s}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === s;
}

export function addDays(date: string, n: number): string {
  return new Date(Date.parse(`${date}T00:00:00Z`) + n * DAY_MS).toISOString().slice(0, 10);
}

/** نافذة جلب مبسّطة (UTC) تغطي أي منطقة زمنية: من يوم قبل البداية إلى يومين بعد النهاية. */
export function fetchWindow(weekStart: string): { fromIso: string; toIso: string } {
  return { fromIso: `${addDays(weekStart, -1)}T00:00:00Z`, toIso: `${addDays(weekStart, 8)}T00:00:00Z` };
}

export function safeTimezone(tz: string | null | undefined): string {
  if (!tz) return 'UTC';
  try {
    new Intl.DateTimeFormat('en-CA', { timeZone: tz });
    return tz;
  } catch {
    return 'UTC';
  }
}

const fmtCache = new Map<string, Intl.DateTimeFormat>();
/** تاريخ YYYY-MM-DD للحظة زمنية بحسب منطقة المستخدم. */
export function localDate(iso: string, tz: string): string {
  let f = fmtCache.get(tz);
  if (!f) {
    f = new Intl.DateTimeFormat('en-CA', { timeZone: tz, year: 'numeric', month: '2-digit', day: '2-digit' });
    fmtCache.set(tz, f);
  }
  const parts = f.formatToParts(new Date(iso));
  const get = (t: string) => parts.find((p) => p.type === t)?.value ?? '';
  return `${get('year')}-${get('month')}-${get('day')}`;
}

function minutesBetween(startIso: string, endIso: string): number {
  const m = Math.round((Date.parse(endIso) - Date.parse(startIso)) / 60_000);
  return Number.isFinite(m) && m > 0 ? m : 0;
}

function sum(xs: number[]): number {
  return xs.reduce((a, b) => a + b, 0);
}

export function buildReport(weekStart: string, data: ReportData): WeeklyReport {
  const tz = safeTimezone(data.timezone);
  const days = Array.from({ length: 7 }, (_, i) => addDays(weekStart, i));
  const weekEnd = days[6];
  const inWeek = (d: string) => d >= weekStart && d <= weekEnd;

  // ── الأنشطة المنجزة ──
  const done = data.activities.filter((a) => a.status === 'done' && inWeek(localDate(a.started_at, tz)));
  const investedByDay = new Map<string, number>();
  const byDomain = Object.fromEntries(DOMAINS.map((d) => [d, 0])) as Record<Domain, number>;
  const doneByGoal = new Map<string, number>();
  const pagesByGoal = new Map<string, number>();
  for (const a of done) {
    const mins = Math.max(0, a.duration_min || 0);
    const d = localDate(a.started_at, tz);
    investedByDay.set(d, (investedByDay.get(d) ?? 0) + mins);
    const dom = (DOMAINS as readonly string[]).includes(a.domain) ? (a.domain as Domain) : 'other';
    byDomain[dom] += mins;
    if (a.goal_id) doneByGoal.set(a.goal_id, (doneByGoal.get(a.goal_id) ?? 0) + mins);
    if (a.goal_id && a.pages) pagesByGoal.set(a.goal_id, (pagesByGoal.get(a.goal_id) ?? 0) + a.pages);
  }
  const invested = sum(done.map((a) => Math.max(0, a.duration_min || 0)));

  // ── المواصلات: الرحلات، وإن لم توجد فأحداث commute ──
  const trips = data.trips.filter((t) => inWeek(localDate(t.started_at, tz)));
  const tripMin = (t: TripRow) =>
    t.duration_min != null ? Math.max(0, t.duration_min) : t.ended_at ? minutesBetween(t.started_at, t.ended_at) : 0;
  const weekEvents = data.events.filter((e) => e.status !== 'skipped' && inWeek(localDate(e.starts_at, tz)));
  const commute = trips.length > 0
    ? sum(trips.map(tripMin))
    : sum(weekEvents.filter((e) => e.kind === 'commute').map((e) => minutesBetween(e.starts_at, e.ends_at)));

  // ── النوم: تُنسب الليلة ليوم الاستيقاظ ──
  const sleepByDay = new Map<string, number>();
  for (const s of data.sleep_logs) {
    const d = localDate(s.sleep_end, tz);
    if (!inWeek(d)) continue;
    sleepByDay.set(d, (sleepByDay.get(d) ?? 0) + minutesBetween(s.sleep_start, s.sleep_end));
  }
  const sleepTotal = sum([...sleepByDay.values()]);
  const avgSleep = sleepByDay.size > 0 ? Math.round(sleepTotal / sleepByDay.size) : 0;

  // ── الفراغ التقريبي = ساعات اليقظة − اتحاد الأحداث المشغولة (غير sleep/free) ──
  const awake = sum(days.map((d) => 1440 - (sleepByDay.get(d) ?? DEFAULT_SLEEP_MIN)));
  const spans = weekEvents
    .filter((e) => e.kind !== 'sleep' && e.kind !== 'free')
    .map((e) => [Date.parse(e.starts_at), Date.parse(e.ends_at)] as const)
    .filter(([s, e]) => Number.isFinite(s) && Number.isFinite(e) && e > s)
    .sort((a, b) => a[0] - b[0]);
  let busyMs = 0;
  let curStart = 0;
  let curEnd = 0;
  for (const [s, e] of spans) {
    if (curEnd === 0 || s > curEnd) {
      busyMs += curEnd - curStart;
      curStart = s;
      curEnd = e;
    } else if (e > curEnd) {
      curEnd = e;
    }
  }
  busyMs += curEnd - curStart;
  const free = Math.max(0, awake - Math.round(busyMs / 60_000));

  // ── الأفكار الملتقطة هذا الأسبوع ──
  const ideas = data.ideas.filter((i) => inWeek(localDate(i.created_at, tz))).length;

  // ── المزاج والطاقة: متوسط مدوَّر لإدخالات اليوم، وإلا null ──
  const avgOrNull = (xs: (number | null)[]): number | null => {
    const v = xs.filter((x): x is number => typeof x === 'number');
    return v.length ? Math.round(sum(v) / v.length) : null;
  };
  const journalByDay = new Map<string, JournalRow[]>();
  for (const j of data.journal) {
    if (!inWeek(j.entry_date)) continue;
    journalByDay.set(j.entry_date, [...(journalByDay.get(j.entry_date) ?? []), j]);
  }

  // ── الأهداف: النشطة، أو أي هدف له إنجاز هذا الأسبوع ──
  const goals = data.goals
    .filter((g) => g.active || (doneByGoal.get(g.id) ?? 0) > 0 || (pagesByGoal.get(g.id) ?? 0) > 0)
    .map((g) => ({
      goal_id: g.id,
      title: g.title,
      domain: g.domain,
      target_min: g.weekly_target_min,
      done_min: doneByGoal.get(g.id) ?? 0,
      ...(g.unit === 'pages' || g.unit === 'both'
        ? { pages: { target: g.weekly_target_pages ?? 0, done: pagesByGoal.get(g.id) ?? 0 } }
        : {}),
    }));

  return {
    week_start: weekStart,
    week_end: weekEnd,
    commute_min: commute,
    free_min: free,
    invested_min: invested,
    activities_count: done.length,
    ideas_captured: ideas,
    avg_sleep_min: avgSleep,
    goals,
    by_domain: byDomain,
    daily: days.map((date) => {
      const js = journalByDay.get(date) ?? [];
      return {
        date,
        invested_min: investedByDay.get(date) ?? 0,
        sleep_min: sleepByDay.get(date) ?? 0,
        mood: avgOrNull(js.map((j) => j.mood)),
        energy: avgOrNull(js.map((j) => j.energy)),
      };
    }),
  };
}
