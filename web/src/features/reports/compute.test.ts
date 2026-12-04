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
  it('goalsProgress caps each goal at its target and ignores no-target goals', () => {
    expect(goalsProgress([
      { goal_id: 'a', title: '', domain: 'other', target_min: 100, done_min: 150 }, { goal_id: 'b', title: '', domain: 'other', target_min: 100, done_min: 50 }, { goal_id: 'c', title: '', domain: 'other', target_min: 0, done_min: 30 },
    ])).toEqual({ done: 150, target: 200, pct: 75 });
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
    const k = computeKpis(cur, prev, { ...adh, bedtime_rate_pct: 80 }, { ...adh, bedtime_rate_pct: 60 });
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
    expect(buildInsights({ ...base0, goals: [{ ...goals[0], pct: 40 }], elapsed: 6 })).toEqual([]);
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
