// Member 3 (phase 4, round C) — the /reports ledger of a day with generated prayer blocks equals the engine ledger (vector free_gaps_with_prayer.json).
import { describe, expect, it } from 'vitest';
import blocksVec from '../../../../contracts/test_vectors/prayer_blocks.json';
import gapsVec from '../../../../contracts/test_vectors/free_gaps_with_prayer.json';
import type { PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import { buildDay } from '../schedule/engine/buildDay';
import { byKindOfLedger, sumByKind } from './compute';
import { dayLedger, ledgerWindow } from './ledger';
import { prayerStrings } from './strings.prayer';
import { strings } from './strings';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const settings = (o: object = {}): UserSettings => ({
  ...base, id: 's', display_name: null, locale: 'ar', timezone: 'UTC', city: null, latitude: 0, longitude: 0, prayer_method: 3, theme: 'system',
  week_start_day: 6, bedtime_after_isha_min: 90, safety_margin_pct: 10, bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: null,
  wake_offset_min: 0, trip_margin_min: 15, prayer_settings: null, field_mode: false, field_state: {}, ...o,
} as UserSettings);
const routine = (o: object): Routine => ({
  ...base, start_prayer: null, start_offset_min: 0, end_prayer: null, end_offset_min: 0, place_id: null, companion_goal_id: null, color: null,
  from_place_id: null, to_place_id: null, margin_min: null, anchor_routine_id: null, anchor_side: null, ...o,
} as Routine);
const prayerDay = (date: string): PrayerDay => ({ ...base, id: 'p', date, latitude: 0, longitude: 0, method: 3, ...blocksVec.prayer_times } as PrayerDay);
const hm = (m: number) => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;

/** What the reports page does: engine blocks -> dayLedger over the reports window (ledgerWindow). */
function reportLedger(date: string, routines: object[], ps: object | null) {
  const st = settings({ ...blocksVec.settings, prayer_settings: ps });
  const pd = prayerDay(date);
  const day = buildDay(date, routines.map(routine), [], pd, st);
  const win = ledgerWindow(date, pd, st);
  return { day, win, ledger: dayLedger(day.blocks, date, win, { tripMarginMin: st.trip_margin_min, safetyPct: st.safety_margin_pct }) };
}

describe('free_gaps_with_prayer.json — reports ledger', () => {
  for (const c of gapsVec.cases) {
    const s = blocksVec.scenarios.find((x) => x.name === c.scenario)!;
    for (const [label, ps, exp] of [['with_prayer', s.prayer_settings, c.with_prayer], ['without_prayer (null)', null, c.without_prayer]] as const) {
      it(`${c.scenario}: ${label}`, () => {
        const { day, win, ledger } = reportLedger(s.date, s.routines, ps);
        expect({ start: hm(win.start), end: hm(win.end) }).toEqual({ start: hm(day.dayStart.getHours() * 60 + day.dayStart.getMinutes()), end: hm(day.dayEnd.getHours() * 60 + day.dayEnd.getMinutes()) });
        expect(ledger.accounts).toEqual(exp.ledger.accounts);
        expect([ledger.free_min, ledger.crumbs_min, ledger.window_min, ledger.balanced]).toEqual([exp.ledger.free_min, exp.ledger.crumbs_min, exp.ledger.window_min, true]);
        expect(ledger.gaps.map((g) => ({ start: hm(g.start), end: hm(g.end), minutes: g.minutes, usable_min: g.usable_min }))).toEqual(exp.gaps);
        // the sum constraint: Σ accounts + free + crumbs = window length, also through the flat byKind map the charts read
        const k = byKindOfLedger(ledger);
        expect(Object.values(k).reduce((n, x) => n + x, 0)).toBe(ledger.window_min);
        expect(k.prayer).toBe(exp.ledger.accounts.prayer ?? 0);
      });
    }
  }
  it('the prayer account is summed under the same key `prayer` across days', () => {
    const s = blocksVec.scenarios.find((x) => x.name === 'home_day')!;
    const one = byKindOfLedger(reportLedger(s.date, s.routines, s.prayer_settings).ledger);
    expect(sumByKind([one, one]).prayer).toBe(318);
  });
});

describe('prayer account label', () => {
  it('is the display label «الصلاة وما يتصل بها»', () => { expect(prayerStrings.prayerAndRelated).toBe('الصلاة وما يتصل بها'); });
  it('prayer strings contain no negative evaluation and no "missing/short" state', () => {
    const banned = ['فشل', 'تأخر', 'ضاع', 'فات', 'تقصير', 'عقاب', 'خسر', 'ناقص', 'نقص', 'متأخر', 'تحذير', 'late', 'missed', 'lost', 'failed', 'short'];
    for (const v of Object.values(prayerStrings)) for (const w of banned) expect(v).not.toContain(w);
  });
  it('a day with zero prayer minutes yields no message: prayer is just 0 (settings off)', () => {
    const s = blocksVec.scenarios.find((x) => x.name === 'home_day')!;
    const off = reportLedger(s.date, s.routines, null).ledger;
    expect(byKindOfLedger(off).prayer).toBe(0);
    expect(Object.keys(prayerStrings)).toEqual(['prayerAndRelated']);
    expect(typeof strings.ledgerMargin).toBe('string');
  });
});
