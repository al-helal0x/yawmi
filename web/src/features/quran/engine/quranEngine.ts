// OWNER: Member 2 — Quran memorisation engine (contracts/quran_memory.md; executable spec tools/quran_reference.py).
// Pure, integers only, NUMBERS ONLY (no Quran text). The append-only test log is replayed; nothing derived is stored.

export interface QuranSettings {
  sec_per_page: number; near_min: number; far_min: number; ordered_pct: number; prompts: number;
  errors_minor_max: number; errors_struggle_max: number; rest_dow: number[]; focus: Record<string, number[]>;
  gap_days: number; assess_days: number; assess_prompts: number; weak_below: number; pause_factor: number; new_passes: number; week_days: number;
}
export const DEFAULTS: QuranSettings = {
  sec_per_page: 120, near_min: 8, far_min: 12, ordered_pct: 70, prompts: 3, errors_minor_max: 2, errors_struggle_max: 5, rest_dow: [5], focus: {},
  gap_days: 14, assess_days: 3, assess_prompts: 8, weak_below: 800, pause_factor: 3, new_passes: 3, week_days: 6,
};
export const S_MIN = 10;
export const S_MAX = 1800;

export interface Segment { id: string; surah: number; page: number; ayah_from: number; halves: number; rating10: number; memorized_on: string; is_new?: boolean }
export type StartResult = 'direct' | 'cued' | 'none';
export interface QuranTest { id: string; segment: string; tested_on: string; at: string; errors?: number | null; start?: StartResult | null; other?: boolean }
export type Grade = 'fluent' | 'minor' | 'struggled' | 'forgot';
export interface SegmentState {
  s10_cont: number; s10_start: number; r_cont: number; r_start: number; r: number; pass_days: number; failing: boolean; retry_cont: boolean; retry_start: boolean;
}
export type PausedReason = 'assess' | 'rest_day' | 'stabilize_new' | 'consolidate';
export interface DayPlan { mode: 'assess' | 'normal'; near: string[]; block: string[]; prompts: string[]; new_allowed: boolean; new_paused_reason: PausedReason | null }

/** floor((2n + d) / (2d)) for n >= 0, d > 0. */
export const halfUp = (n: number, d: number): number => Math.floor((2 * n + d) / (2 * d));

const MS_DAY = 86400000;
const utcDay = (iso: string): number => Math.floor(Date.UTC(Number(iso.slice(0, 4)), Number(iso.slice(5, 7)) - 1, Number(iso.slice(8, 10))) / MS_DAY);
/** Days from `a` to `b` ('YYYY-MM-DD'), by UTC date. */
export const daysBetween = (a: string, b: string): number => utcDay(b) - utcDay(a);
/** Python's date.toordinal(): days since 0001-01-01 (1970-01-01 = 719163). */
const ordinal = (iso: string): number => utcDay(iso) + 719163;
/** ISO weekday 1..7 (Monday = 1). */
const isoWeekday = (iso: string): number => { const d = new Date(utcDay(iso) * MS_DAY).getUTCDay(); return d === 0 ? 7 : d; };
const cmp = (a: string, b: string): number => (a < b ? -1 : a > b ? 1 : 0);

/** Initial stability (tenths of a day) from the owner's own rating (×10). */
export function initialS10(rating10: number): number {
  const steps: [number, number][] = [[55, 30], [70, 60], [75, 100], [80, 140], [85, 210], [90, 300]];
  for (const [below, s] of steps) if (rating10 < below) return s;
  return 450;
}

/** Retrievability in permille after `t` days. */
export function retrievability(s10: number, t: number): number {
  return halfUp(9000 * s10, 9 * s10 + 10 * Math.max(t, 0));
}

export function gradeErrors(errors: number, halves: number, cfg: Pick<QuranSettings, 'errors_minor_max' | 'errors_struggle_max'>): Grade {
  const e = Math.floor((errors * 2) / halves);   // per full page
  if (e === 0) return 'fluent';
  if (e <= cfg.errors_minor_max) return 'minor';
  if (e <= cfg.errors_struggle_max) return 'struggled';
  return 'forgot';
}

const START_GRADE: Record<StartResult, Grade> = { direct: 'fluent', cued: 'struggled', none: 'forgot' };

export function nextS10(s10: number, grade: Grade, r: number, other = false): number {
  let inc: number;
  if (grade === 'fluent') inc = Math.min(1500, 10 * (1000 - r));
  else if (grade === 'minor') inc = Math.min(500, 4 * (1000 - r));
  else if (grade === 'struggled') inc = 0;
  else inc = -600;
  if (other && inc > 0) inc = halfUp(inc * 12, 10);
  return Math.max(S_MIN, Math.min(S_MAX, halfUp(s10 * (1000 + inc), 1000)));
}

/** Replays the log of one segment. Entries after `today` are ignored. */
export function segmentState(seg: Segment, tests: QuranTest[], today: string, cfg: QuranSettings = DEFAULTS): SegmentState {
  const s = { c: initialS10(seg.rating10), s: initialS10(seg.rating10) };
  const last = { c: seg.memorized_on, s: seg.memorized_on };
  const retry: { c: string | null; s: string | null } = { c: null, s: null };
  const passed = new Set<string>();
  let failing = false;
  const log = tests
    .filter((x) => x.segment === seg.id && x.tested_on <= today)
    .sort((a, b) => cmp(a.tested_on, b.tested_on) || cmp(a.at, b.at) || cmp(a.id, b.id));
  for (const x of log) {
    const updates: ['c' | 's', Grade][] = [];
    if (x.errors !== undefined && x.errors !== null) {
      const g = gradeErrors(x.errors, seg.halves, cfg);
      updates.push(['c', g]);
      failing = g === 'struggled' || g === 'forgot';
      if (!failing) passed.add(x.tested_on);
    }
    if (x.start !== undefined && x.start !== null) updates.push(['s', START_GRADE[x.start]]);
    for (const [k, g] of updates) {
      const r = retrievability(s[k], daysBetween(last[k], x.tested_on));
      s[k] = nextS10(s[k], g, r, !!x.other);
      last[k] = x.tested_on;
      retry[k] = g === 'struggled' || g === 'forgot' ? x.tested_on : null;
    }
  }
  const rc = retrievability(s.c, daysBetween(last.c, today));
  const rs = retrievability(s.s, daysBetween(last.s, today));
  return {
    s10_cont: s.c, s10_start: s.s, r_cont: rc, r_start: rs, r: Math.min(rc, rs), pass_days: passed.size, failing,
    retry_cont: !!retry.c && retry.c < today, retry_start: !!retry.s && retry.s < today,
  };
}

/** Return after a break: true for `assess_days` test days after a gap of `gap_days` or more. */
function assessing(tests: QuranTest[], today: string, cfg: QuranSettings): boolean {
  const seen = [...new Set(tests.filter((x) => x.tested_on < today).map((x) => x.tested_on))].sort(cmp);
  if (seen.length === 0) return false;
  if (daysBetween(seen[seen.length - 1], today) >= cfg.gap_days) return true;
  for (let i = seen.length - 1; i > 0; i--) {
    if (daysBetween(seen[i - 1], seen[i]) >= cfg.gap_days) return seen.length - i < cfg.assess_days;
  }
  return false;
}

export function planDay(segments: Segment[], tests: QuranTest[], today: string, settings?: Partial<QuranSettings> | null): DayPlan {
  const cfg: QuranSettings = { ...DEFAULTS, ...(settings ?? {}) };
  const dow = isoWeekday(today);
  const segs = [...segments].sort((a, b) => a.page - b.page || a.ayah_from - b.ayah_from || cmp(a.id, b.id));
  const st = new Map<string, SegmentState>(segs.map((g) => [g.id, segmentState(g, tests, today, cfg)]));
  const S = (g: Segment): SegmentState => st.get(g.id) as SegmentState;
  const assess = assessing(tests, today, cfg);
  const cap = (minutes: number): number => Math.floor((minutes * 120) / cfg.sec_per_page);   // half pages
  const restDay = cfg.rest_dow.includes(dow);

  // 1. near
  const isNear = (g: Segment): boolean => {
    const age = daysBetween(g.memorized_on, today);
    if (!g.is_new || age < 0) return false;
    if (S(g).pass_days < cfg.new_passes) return true;   // however long the gap
    return restDay && age <= cfg.week_days;
  };
  const near = segs.filter(isNear).sort((a, b) => ordinal(b.memorized_on) - ordinal(a.memorized_on) || a.page - b.page);
  const picked: Segment[] = [];
  let used = 0;
  for (const g of near) {
    if (used + g.halves > cap(cfg.near_min)) break;
    picked.push(g);
    used += g.halves;
  }
  const nearIds = new Set(picked.map((g) => g.id));

  // 2. far ordered block
  const far = segs.filter((g) => !nearIds.has(g.id));
  const farCap = cap(cfg.far_min);
  let budget = halfUp(farCap * cfg.ordered_pct, 100);
  if (assess) budget = Math.floor(budget / 2);
  let block: Segment[] = [];
  if (far.length > 0) {
    // weakest: retry_cont first, then lowest r, then page, then ayah_from (first wins on a tie)
    const weaker = (a: Segment, b: Segment): boolean => {
      const ka = [S(a).retry_cont ? 0 : 1, S(a).r, a.page, a.ayah_from];
      const kb = [S(b).retry_cont ? 0 : 1, S(b).r, b.page, b.ayah_from];
      for (let i = 0; i < 4; i++) if (ka[i] !== kb[i]) return ka[i] < kb[i];
      return false;
    };
    const focus = cfg.focus[String(dow)] ?? [];
    let pool = far.filter((g) => focus.includes(g.surah) && S(g).r < 950);
    if (pool.length === 0 || far.some((g) => S(g).retry_cont || S(g).r < 600)) pool = far;
    let seed = pool[0];
    for (const g of pool) if (weaker(g, seed)) seed = g;
    const i = far.indexOf(seed);
    let lo = i, hi = i;
    let sum = seed.halves;
    for (;;) {   // forward first, then backward
      if (hi + 1 < far.length && far[hi + 1].page - far[hi].page <= 1 && sum + far[hi + 1].halves <= budget) { hi += 1; sum += far[hi].halves; }
      else if (lo > 0 && far[lo].page - far[lo - 1].page <= 1 && sum + far[lo - 1].halves <= budget) { lo -= 1; sum += far[lo].halves; }
      else break;
    }
    block = far.slice(lo, hi + 1);
  }

  // 4. prompts: positions outside the block, in a fixed pseudo-random order for the day
  const inBlock = new Set(block.map((g) => g.id));
  const seedN = ordinal(today);
  const key = (g: Segment): number => (seedN * 131 + g.page * 7919) % 9973;
  const rest = far.filter((g) => !inBlock.has(g.id)).sort((a, b) =>
    Number(!S(a).retry_start) - Number(!S(b).retry_start) || key(a) - key(b) || cmp(a.id, b.id));
  const prompts = rest.slice(0, assess ? cfg.assess_prompts : cfg.prompts);

  // 6. when new memorisation pauses
  const weak = segs.filter((g) => S(g).r < cfg.weak_below).reduce((n, g) => n + g.halves, 0);
  let reason: PausedReason | null;
  if (assess) reason = 'assess';
  else if (restDay) reason = 'rest_day';
  else if (segs.some((g) => g.is_new && S(g).pass_days < cfg.new_passes && S(g).failing)) reason = 'stabilize_new';
  else if (weak > cfg.pause_factor * farCap) reason = 'consolidate';
  else reason = null;

  return {
    mode: assess ? 'assess' : 'normal', near: picked.map((g) => g.id), block: block.map((g) => g.id), prompts: prompts.map((g) => g.id),
    new_allowed: reason === null, new_paused_reason: reason,
  };
}
