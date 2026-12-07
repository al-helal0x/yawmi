// Member 3 (phase 3c) — rule T in reports: trip legs derived from a routine are real blocks, counted in the ledger / dashboard exactly like the day screen.
// Judge: contracts/test_vectors/routine_trips.json → ledger_case. Uses schedule's buildDay READ-ONLY.
import { describe, expect, it } from 'vitest';
import vec from '../../../../contracts/test_vectors/routine_trips.json';
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import { buildDay } from '../schedule/engine/buildDay';
import { byKindOfLedger } from './compute';
import { dayLedger, ledgerWindow } from './ledger';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const v = vec as unknown as { routines: Record<string, unknown>[]; events: Record<string, unknown>[]; prayer_times: Record<string, Record<string, string>>; ledger_case: { date: string; window: [string, string]; trip_margin_min: number; safety_margin_pct: number; expected_ledger: { accounts: Record<string, number>; free_min: number; crumbs_min: number; window_min: number; balanced: boolean }; expected_gaps: { start: string; end: string; minutes: number; usable_min: number }[] } };
const lc = v.ledger_case;
const hmm = (x: string) => Number(x.slice(0, 2)) * 60 + Number(x.slice(3));
const fmt = (m: number) => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;

const settings = { ...base, id: 's', display_name: null, locale: 'ar', timezone: 'UTC', city: null, latitude: 0, longitude: 0, prayer_method: 3, theme: 'system', week_start_day: 6,
  bedtime_after_isha_min: 90, safety_margin_pct: lc.safety_margin_pct, trip_margin_min: lc.trip_margin_min, bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: 'fajr', wake_offset_min: 0, target_bedtime: lc.window[1], target_wake_time: null } as unknown as UserSettings;
const routines = v.routines.map((r) => ({ ...base, place_id: null, companion_goal_id: null, color: null, start_prayer: null, start_offset_min: 0, end_prayer: null, end_offset_min: 0, from_place_id: null, to_place_id: null, margin_min: null, anchor_routine_id: null, anchor_side: null, ...r })) as unknown as Routine[];
const events = v.events.map((e) => ({ ...base, place_id: null, notes: null, actual_start_at: null, actual_end_at: null, from_place_id: null, to_place_id: null, ...e, start_at: undefined })) as unknown as CalEvent[];
const prayerOf = (d: string) => ({ ...base, id: d, date: d, latitude: 0, longitude: 0, method: 3, ...v.prayer_times[d] }) as unknown as PrayerDay;

const day = (d: string) => {
  const prayer = prayerOf(d);
  const { blocks } = buildDay(d, routines, events, prayer, settings);
  const win = ledgerWindow(d, prayer, settings);
  return { blocks, win, ledger: dayLedger(blocks, d, win, { tripMarginMin: settings.trip_margin_min, safetyPct: settings.safety_margin_pct }) };
};

describe('routine_trips.json ledger_case (legs are real blocks in reports)', () => {
  const r = day(lc.date);
  it('the day has the anchor and both derived legs', () => {
    expect(r.blocks.map((b) => b.kind).sort()).toEqual(['commute', 'commute', 'university']);
  });
  it('window = the vector window', () => { expect(r.win).toEqual({ start: hmm(lc.window[0]), end: hmm(lc.window[1]) }); });
  it('accounts: commute 240, university 370, margin 30; free 400, crumbs 0, window 1040, balanced', () => {
    expect(r.ledger.accounts).toEqual(lc.expected_ledger.accounts);
    expect([r.ledger.free_min, r.ledger.crumbs_min, r.ledger.window_min, r.ledger.balanced]).toEqual([400, 0, 1040, true]);
  });
  it('gaps match (start / end / minutes / usable)', () => {
    expect(r.ledger.gaps.map((g) => ({ start: fmt(g.start), end: fmt(g.end), minutes: g.minutes, usable_min: g.usable_min }))).toEqual(lc.expected_gaps);
  });
  it('byKindOfLedger (what the donut and KPIs use) agrees', () => {
    const k = byKindOfLedger(r.ledger);
    expect(k).toMatchObject({ commute: 240, university: 370, margin: 30, free: 400, crumbs: 0 });
  });
});
