import { describe, expect, it } from 'vitest';
import type { Activity, Goal, JournalEntry, SleepLog, Trip } from '@/shared/types/entities';
import { addDaysISO, computeWeeklyReport, delta, goalsProgress, hasAnyData, type ReportData } from './compute';

const base = { user_id: 'u', created_at: '2026-11-16T09:00:00', updated_at: '', deleted_at: null };
const empty: ReportData = { goals: [], activities: [], sleep: [], journal: [], ideas: [], trips: [], events: [] };
const W = '2026-11-14';
const act = (o: Partial<Activity>): Activity => ({ ...base, id: Math.random().toString(), goal_id: null, title: 't', domain: 'other', started_at: new Date('2026-11-15T10:00:00').toISOString(), duration_min: 30, status: 'done', event_id: null, notes: null, ...o });

describe('computeWeeklyReport', () => {
  it('has the contract shape for an empty week', () => {
    const r = computeWeeklyReport(empty, W);
    expect(r).toMatchObject({ week_start: '2026-11-14', week_end: '2026-11-20', commute_min: 0, invested_min: 0, activities_count: 0, ideas_captured: 0, avg_sleep_min: 0, goals: [] });
    expect(r.daily).toHaveLength(7);
    expect(r.daily[0]).toEqual({ date: '2026-11-14', invested_min: 0, sleep_min: 0, mood: null, energy: null });
    expect(Object.keys(r.by_domain).sort()).toEqual(['course', 'other', 'quran', 'reading', 'skill', 'study']);
    expect(hasAnyData(r)).toBe(false);
  });
  it('sums only done activities inside the week, by domain / goal / day', () => {
    const g: Goal = { ...base, id: 'g1', title: 'قراءة', domain: 'reading', weekly_target_min: 100, color: null, active: true };
    const r = computeWeeklyReport({ ...empty, goals: [g], activities: [
      act({ goal_id: 'g1', domain: 'reading', duration_min: 40 }),
      act({ goal_id: 'g1', domain: 'reading', duration_min: 20, started_at: new Date('2026-11-16T08:00:00').toISOString() }),
      act({ status: 'planned' }), act({ deleted_at: 'x' }),
      act({ started_at: new Date('2026-11-21T08:00:00').toISOString() }), // next week
    ] }, W);
    expect(r.invested_min).toBe(60); expect(r.activities_count).toBe(2);
    expect(r.by_domain.reading).toBe(60); expect(r.goals[0]).toMatchObject({ goal_id: 'g1', target_min: 100, done_min: 60 });
    expect(r.daily[1].invested_min).toBe(40); expect(r.daily[2].invested_min).toBe(20);
  });
  it('sleep is attributed to the wake-up day and averaged over days with data', () => {
    const l = (s: string, e: string): SleepLog => ({ ...base, id: s, sleep_start: new Date(s).toISOString(), sleep_end: new Date(e).toISOString(), source: 'manual', quality: null, notes: null });
    const r = computeWeeklyReport({ ...empty, sleep: [l('2026-11-14T23:00:00', '2026-11-15T07:00:00'), l('2026-11-15T23:00:00', '2026-11-16T05:00:00')] }, W);
    expect(r.daily[1].sleep_min).toBe(480); expect(r.daily[2].sleep_min).toBe(360); expect(r.avg_sleep_min).toBe(420);
  });
  it('mood/energy come from the journal; commute from trips else commute events', () => {
    const j: JournalEntry = { ...base, id: 'j', entry_date: '2026-11-15', body: '', mood: 4, energy: 2, audio_path: null };
    const trip: Trip = { ...base, id: 't', from_place_id: null, to_place_id: null, started_at: new Date('2026-11-15T07:00:00').toISOString(), ended_at: null, duration_min: 35, distance_m: null, source: 'manual', notes: null };
    const r = computeWeeklyReport({ ...empty, journal: [j], trips: [trip] }, W);
    expect(r.daily[1]).toMatchObject({ mood: 4, energy: 2 }); expect(r.commute_min).toBe(35);
    const ev = { ...base, id: 'e', title: 'x', kind: 'commute' as const, starts_at: new Date('2026-11-15T07:00:00').toISOString(), ends_at: new Date('2026-11-15T07:50:00').toISOString(), status: 'planned' as const, place_id: null, routine_id: null, notes: null, is_exception: false };
    expect(computeWeeklyReport({ ...empty, events: [ev] }, W).commute_min).toBe(50);
  });
  it('addDaysISO crosses months', () => { expect(addDaysISO('2026-11-28', 7)).toBe('2026-12-05'); expect(addDaysISO('2026-11-14', -7)).toBe('2026-11-07'); });
  it('goalsProgress = Σ done ÷ Σ target, NO per-goal cap, half rounded up', () => {
    const g = (target_min: number, done_min: number) => ({ goal_id: 'x', title: '', domain: 'other' as const, target_min, done_min });
    expect(goalsProgress([g(100, 150), g(100, 50)])).toEqual({ done: 200, target: 200, pct: 100 });
    expect(goalsProgress([g(100, 150), g(100, 0)])).toEqual({ done: 150, target: 200, pct: 75 }); // surplus of one goal covers another
    expect(goalsProgress([g(160, 132)]).pct).toBe(83); // 82.5 → 83
    expect(goalsProgress([]).pct).toBe(0);
  });
  it('delta', () => { expect(delta(150, 100)).toEqual({ diff: 50, pct: 50 }); expect(delta(10, 0)).toEqual({ diff: 10, pct: null }); });
});

// ───────── Phase 2 ─────────
import vector from '../../../../contracts/test_vectors/sleep_adherence.json';
import { sleepAdherence } from '../sleep/sleepAdherence';
import type { Gap, ResolvedBlock } from '@/shared/types/engine';
import { buildInsights, computeKpis, dailyDomainStack, elapsedDays, ganttRows, goalBars, ideasFunnel, timeByKind, timeByKindForDay, weekTripRoutes, type InsightInput } from './compute';

const blk = (kind: ResolvedBlock['kind'], s: string, e: string, title = 't'): ResolvedBlock => ({ routineId: title, eventId: null, title, kind, start: new Date(s).toISOString(), end: new Date(e).toISOString(), placeId: null, companionGoalId: null });
const gap = (s: string, e: string): Gap => { const minutes = Math.round((new Date(e).getTime() - new Date(s).getTime()) / 60000); return { start: new Date(s).toISOString(), end: new Date(e).toISOString(), minutes, usableMinutes: minutes }; };

describe('timeByKind (§7)', () => {
  it('sums per kind and adds gaps as free', () => {
    const r = timeByKindForDay([blk('university', '2026-11-15T08:00', '2026-11-15T10:00'), blk('commute', '2026-11-15T07:00', '2026-11-15T08:00')], [gap('2026-11-15T10:00', '2026-11-15T11:30')]);
    expect(r).toMatchObject({ university: 120, commute: 60, free: 90, sleep: 0 });
  });
  it('overlap: the block that starts first wins the overlapped minutes', () => {
    const r = timeByKindForDay([blk('university', '2026-11-15T08:00', '2026-11-15T10:00'), blk('work', '2026-11-15T09:00', '2026-11-15T11:00')], []);
    expect(r.university).toBe(120); expect(r.work).toBe(60);
  });
  it('a block fully inside an earlier one adds nothing; a later one after a hole still counts fully', () => {
    const r = timeByKindForDay([blk('sleep', '2026-11-15T01:00', '2026-11-15T05:00'), blk('other', '2026-11-15T02:00', '2026-11-15T03:00'), blk('work', '2026-11-15T09:00', '2026-11-15T10:00')], []);
    expect(r).toMatchObject({ sleep: 240, other: 0, work: 60 });
  });
  it('week total adds days', () => {
    const d = { blocks: [blk('course', '2026-11-15T08:00', '2026-11-15T09:00')], gaps: [] };
    expect(timeByKind([d, d, d]).course).toBe(180);
  });
});

describe('daily stack / goals / week math', () => {
  it('dailyDomainStack stacks done activities per day & domain', () => {
    const rows = dailyDomainStack([act({ domain: 'reading', duration_min: 20 }), act({ domain: 'quran', duration_min: 10 }), act({ status: 'planned' })], W);
    expect(rows).toHaveLength(7);
    expect(rows[1]).toMatchObject({ date: '2026-11-15', reading: 20, quran: 10, other: 0 });
  });
  it('elapsedDays counts today, clamps for past/future weeks', () => {
    expect(elapsedDays('2026-11-14', '2026-11-14')).toBe(1); expect(elapsedDays('2026-11-14', '2026-11-18')).toBe(5);
    expect(elapsedDays('2026-11-14', '2026-11-30')).toBe(7); expect(elapsedDays('2026-11-14', '2026-11-10')).toBe(0);
  });
  it('goalBars sorts most-behind first and computes the expected-to-date mark', () => {
    const g = (id: string, target: number, done: number) => ({ goal_id: id, title: id, domain: 'other' as const, target_min: target, done_min: done });
    const r = goalBars([g('a', 100, 80), g('b', 100, 10), g('z', 0, 5)], W, '2026-11-17'); // 4 days elapsed
    expect(r.map((x) => x.goal_id)).toEqual(['b', 'a']);
    expect(r[0]).toMatchObject({ pct: 10, expected_min: 57 });
  });
  it('ideasFunnel and weekTripRoutes', () => {
    const idea = (status: 'inbox' | 'done', del = false) => ({ ...base, id: Math.random().toString(), title: '', body: null, kind: 'other' as const, status, priority: 0, tags: [], source: 'typed' as const, remind_at: null, link_url: null, meta: {}, pinned: false, ...(del ? { deleted_at: 'x' } : {}) });
    expect(ideasFunnel([idea('inbox'), idea('inbox'), idea('done'), idea('inbox', true)])).toEqual({ inbox: 2, active: 0, done: 1, archived: 0 });
    const trip = (d: string, m: number): Trip => ({ ...base, id: d + m, from_place_id: 'a', to_place_id: 'b', started_at: new Date(d).toISOString(), ended_at: null, duration_min: m, distance_m: null, source: 'manual', notes: null });
    expect(weekTripRoutes([trip('2026-11-15T07:00', 30), trip('2026-11-16T07:00', 50), trip('2026-11-30T07:00', 99)], W)[0]).toMatchObject({ count: 2, avgMin: 40 });
  });
});

describe('ganttRows', () => {
  it('splits a block crossing midnight into two rows and adds prayer markers', () => {
    const rows = ganttRows(['2026-11-15', '2026-11-16'], [{ blocks: [blk('sleep', '2026-11-15T23:00', '2026-11-16T06:00')], gaps: [gap('2026-11-15T10:00', '2026-11-15T11:00')] }], [{ ...base, id: 'p', date: '2026-11-15', latitude: 0, longitude: 0, method: 3, fajr: '05:10', sunrise: '06:30', dhuhr: '11:40', asr: '14:30', maghrib: '16:55', isha: '18:20' }, undefined]);
    expect(rows[0].segments).toContainEqual({ type: 'block', kind: 'sleep', title: 't', startMin: 1380, endMin: 1440 });
    expect(rows[1].segments).toContainEqual({ type: 'block', kind: 'sleep', title: 't', startMin: 0, endMin: 360 });
    expect(rows[0].segments.find((s) => s.type === 'gap')).toMatchObject({ startMin: 600, endMin: 660 });
    expect(rows[0].prayers[0]).toEqual({ name: 'fajr', min: 310 }); expect(rows[1].prayers).toEqual([]);
  });
});

describe('KPIs', () => {
  it('compares with the previous week (relative for minutes, points for %), null when unknown', () => {
    const cur = computeWeeklyReport({ ...empty, activities: [act({ duration_min: 60 })] }, W);
    const prev = computeWeeklyReport({ ...empty, activities: [act({ duration_min: 30, started_at: new Date('2026-11-09T10:00:00').toISOString() })] }, '2026-11-07');
    const adh = sleepAdherence({ target_bedtime: '23:00' }, []);
    const k = computeKpis(cur, prev, { ...adh, tracked_nights: 4, bedtime_rate_pct: 80 }, { ...adh, tracked_nights: 3, bedtime_rate_pct: 60 });
    expect(k.invested_min).toMatchObject({ value: 60, prev: 30, pct: 100 });
    expect(k.adherence_pct).toMatchObject({ value: 80, diff: 20, pct: 20 });
    expect(k.goals_pct.value).toBeNull();
  });
});

describe('insights (dashboard_spec rules)', () => {
  const adh0 = sleepAdherence({ target_bedtime: '23:00' }, []);
  const base0: InsightInput = { adherence: adh0, hasBedtimeTarget: true, goals: [], elapsed: 3, daily: computeWeeklyReport(empty, W).daily, freeMin: 0, investedMin: 0, inboxCount: 0, commuteMin: 0, prevCommuteMin: 0, dayName: (d) => d };
  const vecCase = (vector as { cases: { settings: object; logs: { sleep_start: string; sleep_end: string }[] }[] }).cases[0];

  it('rule 1 fires on sleep_adherence.json case 1 (tracked 4, rate 50 %)', () => {
    const adherence = sleepAdherence(vecCase.settings, vecCase.logs);
    const r = buildInsights({ ...base0, adherence });
    expect(r[0]).toMatchObject({ id: 'bedtime_late', priority: 1, text: 'تأخرتَ عن موعد نومك في 2 من 4 ليالٍ، بمتوسط 63 دقيقة.' });
  });
  it('rule 1 needs ≥ 3 tracked nights and a rate < 60 and a bedtime target', () => {
    const adherence = sleepAdherence(vecCase.settings, vecCase.logs.slice(0, 4));
    expect(buildInsights({ ...base0, adherence: { ...adherence, tracked_nights: 2 } }).some((i) => i.id === 'bedtime_late')).toBe(false);
    expect(buildInsights({ ...base0, adherence: { ...adherence, bedtime_rate_pct: 60 } }).some((i) => i.id === 'bedtime_late')).toBe(false);
    expect(buildInsights({ ...base0, adherence, hasBedtimeTarget: false }).some((i) => i.id === 'bedtime_late')).toBe(false);
  });
  it('rule 2 streak ≥ 3', () => {
    expect(buildInsights({ ...base0, adherence: { ...adh0, bedtime_streak: 3 } })[0].text).toBe('التزمتَ بموعد نومك 3 ليالٍ متتالية. استمر!');
    expect(buildInsights({ ...base0, adherence: { ...adh0, bedtime_streak: 2 } })).toEqual([]);
  });
  it('rule 3 goal behind only once ≥ 5 days elapsed and < 40 %', () => {
    const goals = [{ goal_id: 'g', title: 'القراءة', domain: 'reading' as const, target_min: 100, done_min: 30, expected_min: 71, pct: 30 }];
    expect(buildInsights({ ...base0, goals, elapsed: 5 })[0].text).toBe('هدف «القراءة» متأخر: أنجزتَ 30% والأسبوع يوشك على الانتهاء.');
    expect(buildInsights({ ...base0, goals, elapsed: 4 })).toEqual([]);
    expect(buildInsights({ ...base0, goals: [{ ...goals[0], done_min: 40, pct: 40 }], elapsed: 6 })).toEqual([]); // exactly 40% is NOT < 40
    // strict on the exact ratio: 99/250 = 39.6% qualifies even though it displays as 40%
    const bars = goalBars([{ goal_id: 'g', title: 'القراءة', domain: 'reading', target_min: 250, done_min: 99 }], W, '2026-11-19');
    expect(bars[0].pct).toBe(40);
    expect(buildInsights({ ...base0, goals: bars, elapsed: 6 })[0].id).toBe('goal_behind');
  });
  it('rule 3 considers only the most-behind goal', () => {
    const bars = goalBars([
      { goal_id: 'a', title: 'أ', domain: 'reading', target_min: 100, done_min: 50 },   // 50 %: not behind
      { goal_id: 'b', title: 'ب', domain: 'study', target_min: 100, done_min: 60 },
    ], W, '2026-11-19');
    expect(buildInsights({ ...base0, goals: bars, elapsed: 6 })).toEqual([]);
  });
  it('rule 4 best day, rule 5 free time, rule 6 inbox, rule 7 commute', () => {
    const daily = base0.daily.map((d, i) => (i === 2 ? { ...d, invested_min: 90 } : d));
    const r = buildInsights({ ...base0, daily, investedMin: 90, freeMin: 600, inboxCount: 12, commuteMin: 120, prevCommuteMin: 100, dayName: () => 'الإثنين' });
    expect(r.map((i) => i.id)).toEqual(['best_day', 'free_unused', 'inbox_backlog', 'commute_up']);
    expect(r[0].text).toBe('أفضل أيامك إنجازاً هو الإثنين (90 دقيقة).');
    expect(r[1].text).toBe('لديك حوالي 9 ساعات فراغ لم تُسجّل لها نشاطاً هذا الأسبوع.');
    expect(r[2].text).toBe('لديك 12 فكرة في الوارد؛ خصص 10 دقائق لفرزها.');
    expect(r[3].text).toBe('زادت مواصلاتك 20% عن الأسبوع الماضي.');
  });
  it('shows at most 4, in priority order', () => {
    const adherence = { ...sleepAdherence(vecCase.settings, vecCase.logs), bedtime_streak: 4 };
    const goals = [{ goal_id: 'g', title: 'x', domain: 'other' as const, target_min: 100, done_min: 0, expected_min: 80, pct: 0 }];
    const daily = base0.daily.map((d, i) => (i === 0 ? { ...d, invested_min: 10 } : d));
    const r = buildInsights({ ...base0, adherence, goals, elapsed: 6, daily, freeMin: 900, inboxCount: 20, commuteMin: 200, prevCommuteMin: 100 });
    expect(r).toHaveLength(4); expect(r.map((i) => i.priority)).toEqual([1, 2, 3, 4]);
  });
  it('nothing to say → empty list (UI shows the “start logging” hint)', () => { expect(buildInsights(base0)).toEqual([]); });
});


// ───────── Correction round: parity with mobile/test/stats/stats_compute_test.dart (same data, same numbers) ─────────
import { buildDashboard, commuteSourceFor, type EngineDay } from './compute';
import { strings as S } from './strings';

const L = (s: string) => new Date(s); // naive ISO → local time, like Dart's DateTime(...)
const WS = '2026-11-14';
const tripOf = (started: string, min: number | null): Trip => ({ ...base, id: `t${started}${min}`, from_place_id: null, to_place_id: null, started_at: L(started).toISOString(), ended_at: null, duration_min: min, distance_m: null, source: 'manual', notes: null });
const goalOf = (id: string, target: number, active = true): Goal => ({ ...base, id, title: `هدف ${id}`, domain: 'other', weekly_target_min: target, color: null, active });
const actOf = (gid: string | null, min: number, at: string, over: Partial<Activity> = {}): Activity => act({ goal_id: gid, duration_min: min, started_at: L(at).toISOString(), ...over });
const nightOf = (a: string, b: string): SleepLog => ({ ...base, id: a, sleep_start: a, sleep_end: b, source: 'manual', quality: null, notes: null });
const settingsOf = (bed?: string) => ({ target_bedtime: bed ?? null, bedtime_tolerance_min: 30, target_wake_time: null, wake_tolerance_min: 30 });
const eng = (d: string, blocks: ResolvedBlock[], gaps: Gap[] = []): EngineDay => ({ dateISO: d.slice(0, 10), blocks, gaps, dayStart: L(`${d.slice(0, 10)}T05:00`), dayEnd: L(`${d.slice(0, 10)}T23:00`) });
const bounds = (d: string) => ({ dayStart: L(`${d}T05:00`), dayEnd: L(`${d}T23:00`) });
type DashOpts = Partial<Omit<Parameters<typeof buildDashboard>[0], 'data'>> & { data?: Partial<ReportData> };
const dash = (o: DashOpts = {}) =>
  buildDashboard({ settings: settingsOf(), days: [], prevDays: [], weekStart: WS, today: '2026-11-17', dayName: S.weekday, ...o, data: { ...empty, ...(o.data ?? {}) } });
const commuteDay = (d: string, min: number): EngineDay => eng(d, [blk('commute', `${d}T07:00`, new Date(L(`${d}T07:00`).getTime() + min * 60000).toISOString())]);

describe('parity · timeByKind', () => {
  it('clips blocks to the day window and adds gaps as free', () => {
    const r = timeByKind([{ ...bounds('2026-11-14'), blocks: [blk('university', '2026-11-14T08:00', '2026-11-14T12:00'), blk('sleep', '2026-11-14T22:00', '2026-11-15T06:00')], gaps: [gap('2026-11-14T12:00', '2026-11-14T14:00')] }]);
    expect([r.university, r.sleep, r.free, r.work]).toEqual([240, 60, 120, 0]); // sleep clipped at 23:00
  });
  it('overlap counted once, the earlier block wins', () => {
    const r = timeByKind([{ ...bounds('2026-11-14'), blocks: [blk('course', '2026-11-14T09:00', '2026-11-14T11:00'), blk('commute', '2026-11-14T10:00', '2026-11-14T12:00')], gaps: [] }]);
    expect([r.course, r.commute]).toEqual([120, 60]);
  });
  it('blocks before dayStart are clipped too; without bounds nothing is clipped', () => {
    const night = blk('sleep', '2026-11-14T03:00', '2026-11-14T06:00');
    expect(timeByKind([{ ...bounds('2026-11-14'), blocks: [night], gaps: [] }]).sleep).toBe(60);
    expect(timeByKindForDay([night], []).sleep).toBe(180);
  });
});

describe('parity · activities and goals', () => {
  const acts = [actOf('a', 30, '2026-11-14T09:00'), actOf('a', 20, '2026-11-15T09:00', { domain: 'quran' }), actOf('a', 99, '2026-11-21T09:00'), actOf('a', 50, '2026-11-16T00:00', { status: 'planned' })];
  it('invested = done activities inside the week only', () => { expect(computeWeeklyReport({ ...empty, activities: acts }, WS).invested_min).toBe(50); });
  it('daily stack: 7 days by domain', () => {
    const d = dailyDomainStack(acts, WS);
    expect([d.length, d[0].other + d[0].quran, d[1].quran, d[2].other + d[2].quran]).toEqual([7, 30, 20, 0]);
  });
  it('elapsedDays: current / past / future week', () => {
    expect([elapsedDays(WS, '2026-11-14'), elapsedDays(WS, '2026-11-18'), elapsedDays(WS, '2026-12-30'), elapsedDays(WS, '2026-11-10')]).toEqual([1, 5, 7, 0]);
  });
  it('goal bars: most behind first, active goals with a target only, expected-to-date', () => {
    const rep = computeWeeklyReport({ ...empty, goals: [goalOf('x', 70), goalOf('y', 70), goalOf('off', 70, false), goalOf('z', 0)], activities: [actOf('x', 70, '2026-11-15T10:00'), actOf('y', 7, '2026-11-15T10:00')] }, WS);
    const bars = goalBars(rep.goals, WS, '2026-11-16');
    expect(bars.map((b) => b.goal_id)).toEqual(['y', 'x']);
    expect([bars[0].expected_min, bars[0].pct, bars[1].done_min / bars[1].target_min]).toEqual([30, 10, 1]);
  });
  it('goals achievement % = Σ done ÷ Σ target (literal); null when there are no targets', () => {
    const rep = computeWeeklyReport({ ...empty, goals: [goalOf('x', 100), goalOf('y', 100)], activities: [actOf('x', 100, '2026-11-15T10:00')] }, WS);
    expect(goalsProgress(rep.goals).pct).toBe(50);
    expect(goalsProgress(computeWeeklyReport({ ...empty, goals: [goalOf('z', 0)] }, WS).goals).target).toBe(0);
    // a zero-target goal's minutes are NOT counted (mobile skips goals without a target)
    const z = computeWeeklyReport({ ...empty, goals: [goalOf('x', 100), goalOf('z', 0)], activities: [actOf('z', 500, '2026-11-15T10:00')] }, WS);
    expect(goalsProgress(z.goals)).toEqual({ done: 0, target: 100, pct: 0 });
  });
});

describe('parity · insights', () => {
  const late = () => sleepAdherence({ target_bedtime: '23:00' }, [
    nightOf('2026-11-09T23:50', '2026-11-10T06:00'), nightOf('2026-11-10T23:40', '2026-11-11T06:00'), nightOf('2026-11-11T23:00', '2026-11-12T06:00'), nightOf('2026-11-12T23:30', '2026-11-13T06:00'),
  ]);
  const input = (o: Partial<InsightInput> = {}): InsightInput => ({ ...base0for(), ...o });
  it('no data → no insights', () => expect(buildInsights(input())).toEqual([]));
  it('1: late bedtime, literal text (2 of 4, avg 45)', () => {
    const w = late();
    expect([w.tracked_nights, w.bedtime_rate_pct]).toEqual([4, 50]);
    expect(buildInsights(input({ adherence: w }))[0].text).toBe('تأخرتَ عن موعد نومك في 2 من 4 ليالٍ، بمتوسط 45 دقيقة.');
    const two = sleepAdherence({ target_bedtime: '23:00' }, [nightOf('2026-11-09T23:50', '2026-11-10T06:00'), nightOf('2026-11-10T23:50', '2026-11-11T06:00')]);
    expect(buildInsights(input({ adherence: two })).some((i) => i.id === 'bedtime_late')).toBe(false);
  });
  it('2: streak of 3', () => {
    const w = sleepAdherence({ target_bedtime: '23:00' }, [nightOf('2026-11-09T23:00', '2026-11-10T06:00'), nightOf('2026-11-10T23:00', '2026-11-11T06:00'), nightOf('2026-11-11T23:10', '2026-11-12T06:00')]);
    expect(buildInsights(input({ adherence: w }))[0].text).toBe('التزمتَ بموعد نومك 3 ليالٍ متتالية. استمر!');
  });
  it('3: behind goal after 5 days and < 40 % (39 % shows, exactly 40 % does not)', () => {
    const bars = (done: number) => goalBars(computeWeeklyReport({ ...empty, goals: [goalOf('x', 100)], activities: [actOf('x', done, '2026-11-15T10:00')] }, WS).goals, WS, '2026-11-18');
    expect(buildInsights(input({ goals: bars(39), elapsed: 5 })).map((i) => i.text)).toEqual(['هدف «هدف x» متأخر: أنجزتَ 39% والأسبوع يوشك على الانتهاء.']);
    expect(buildInsights(input({ goals: bars(39), elapsed: 4 }))).toEqual([]);
    expect(buildInsights(input({ goals: bars(40), elapsed: 6 }))).toEqual([]);
  });
  it('4: best day', () => {
    const daily = computeWeeklyReport({ ...empty, activities: [actOf('a', 30, '2026-11-14T09:00'), actOf('a', 80, '2026-11-16T09:00')] }, WS).daily;
    expect(buildInsights(input({ daily, dayName: S.weekday }))[0].text).toBe('أفضل أيامك إنجازاً هو الإثنين (80 دقيقة).');
  });
  it('5: idle free time ≥ 300 min', () => {
    expect(buildInsights(input({ freeMin: 700, investedMin: 100 }))[0].text).toBe('لديك حوالي 10 ساعات فراغ لم تُسجّل لها نشاطاً هذا الأسبوع.');
    expect(buildInsights(input({ freeMin: 399, investedMin: 100 }))).toEqual([]);
  });
  it('6: inbox ≥ 10', () => {
    expect(buildInsights(input({ inboxCount: 10 }))[0].text).toBe('لديك 10 فكرة في الوارد؛ خصص 10 دقائق لفرزها.');
    expect(buildInsights(input({ inboxCount: 9 }))).toEqual([]);
  });
  it('7: commute up ≥ 20 %', () => {
    expect(buildInsights(input({ commuteMin: 150, prevCommuteMin: 100 }))[0].text).toBe('زادت مواصلاتك 50% عن الأسبوع الماضي.');
    expect(buildInsights(input({ commuteMin: 110, prevCommuteMin: 100 }))).toEqual([]);
    expect(buildInsights(input({ commuteMin: 110, prevCommuteMin: 0 }))).toEqual([]);
  });
  it('priority: top 4 only, in rule order', () => {
    const rep = computeWeeklyReport({ ...empty, goals: [goalOf('x', 100)], activities: [actOf('x', 10, '2026-11-15T10:00')] }, WS);
    const r = buildInsights(input({ adherence: late(), goals: goalBars(rep.goals, WS, '2026-11-19'), elapsed: 6, daily: rep.daily, freeMin: 900, investedMin: 10, inboxCount: 12, commuteMin: 200, prevCommuteMin: 100 }));
    expect(r.map((x) => x.priority)).toEqual([1, 3, 4, 5]);
  });
});

describe('parity · buildDashboard (≙ buildStats)', () => {
  it('empty data → no data anywhere', () => {
    const m = dash();
    expect([m.kpis.adherence_pct.value, m.kpis.goals_pct.value, m.kpis.invested_min.value, m.insights.length]).toEqual([null, null, 0, 0]);
  });
  it('previous-week comparison: relative % for time, points for rates', () => {
    const m = dash({ today: '2026-11-17', settings: settingsOf('23:00'), data: {
      goals: [goalOf('x', 100)], activities: [actOf('x', 60, '2026-11-15T10:00'), actOf('x', 30, '2026-11-08T10:00')],
      sleep: [nightOf('2026-11-14T23:00', '2026-11-15T06:00'), nightOf('2026-11-15T23:50', '2026-11-16T06:00'), nightOf('2026-11-07T23:00', '2026-11-08T06:00')],
      trips: [tripOf('2026-11-15T08:00', 30), tripOf('2026-11-09T08:00', 20)], ideas: [],
    } });
    expect(m.kpis.invested_min).toMatchObject({ value: 60, pct: 100 });
    expect(m.kpis.adherence_pct).toMatchObject({ value: 50, diff: -50, pct: -50 });
    expect(m.kpis.goals_pct).toMatchObject({ value: 60, diff: 30, pct: 30 });
    expect(m.report.commute_min).toBe(30);
    expect(m.kpis.commute_hours.pct).toBe(50);
  });
  it('20 % after 10 % = +10 points (not +100 %)', () => {
    const m = dash({ data: { goals: [goalOf('x', 100)], activities: [actOf('x', 20, '2026-11-15T10:00'), actOf('x', 10, '2026-11-08T10:00')] } });
    expect(m.kpis.goals_pct).toMatchObject({ value: 20, diff: 10, pct: 10 });
  });
  it('late-bedtime insight uses the DISPLAYED week only, the chart window spans 14 nights', () => {
    const m = dash({ settings: settingsOf('23:00'), data: { sleep: [
      nightOf('2026-11-08T23:50', '2026-11-09T06:00'), nightOf('2026-11-09T23:50', '2026-11-10T06:00'), nightOf('2026-11-10T23:50', '2026-11-11T06:00'), nightOf('2026-11-15T23:50', '2026-11-16T06:00'),
    ] } });
    expect(m.insights.some((i) => i.id === 'bedtime_late')).toBe(false);
    expect(m.last14.tracked_nights).toBe(4);
  });
  it('late / streak insights appear with ≥ 3 nights in the displayed week', () => {
    const lateM = dash({ today: '2026-11-18', settings: settingsOf('23:00'), data: { sleep: [nightOf('2026-11-14T23:50', '2026-11-15T06:00'), nightOf('2026-11-15T23:50', '2026-11-16T06:00'), nightOf('2026-11-16T23:00', '2026-11-17T06:00')] } });
    expect(lateM.insights[0].text).toBe('تأخرتَ عن موعد نومك في 2 من 3 ليالٍ، بمتوسط 50 دقيقة.');
    const okM = dash({ today: '2026-11-18', settings: settingsOf('23:00'), data: { sleep: [nightOf('2026-11-14T23:00', '2026-11-15T06:00'), nightOf('2026-11-15T23:05', '2026-11-16T06:00'), nightOf('2026-11-16T22:55', '2026-11-17T06:00')] } });
    expect(okM.insights[0].text).toBe('التزمتَ بموعد نومك 3 ليالٍ متتالية. استمر!');
  });
  it('commute from trips when present (never added to engine blocks)', () => {
    const m = dash({ data: { trips: [tripOf('2026-11-15T08:00', 40)] }, days: [commuteDay('2026-11-14', 90)] });
    expect([m.report.commute_min, m.commuteSource]).toEqual([40, 'trips']);
  });
  it('no trips in the displayed week: engine commute blocks, previous week from the same source (a trip last week must not mix in)', () => {
    const m = dash({ data: { trips: [tripOf('2026-11-09T08:00', 500)] }, days: [commuteDay('2026-11-14', 60), commuteDay('2026-11-15', 60)], prevDays: [commuteDay('2026-11-07', 50), commuteDay('2026-11-08', 50)] });
    expect([m.report.commute_min, m.prev.commute_min, m.kpis.commute_hours.pct, m.commuteSource]).toEqual([120, 100, 20, 'blocks']);
    expect(m.insights.some((i) => i.id === 'commute_up')).toBe(true);
  });
  it('a trip without duration does not make trips the source; deleted trips are ignored', () => {
    expect(commuteSourceFor([tripOf('2026-11-15T08:00', null)], WS)).toBe('blocks');
    expect(commuteSourceFor([{ ...tripOf('2026-11-15T08:00', 30), deleted_at: 'x' }], WS)).toBe('blocks');
    expect(commuteSourceFor([tripOf('2026-11-15T08:00', 30)], WS)).toBe('trips');
  });
});

function base0for(): InsightInput {
  return { adherence: sleepAdherence({ target_bedtime: '23:00' }, []), hasBedtimeTarget: true, goals: [], elapsed: 3, daily: [], freeMin: 0, investedMin: 0, inboxCount: 0, commuteMin: 0, prevCommuteMin: 0, dayName: (d) => d };
}
