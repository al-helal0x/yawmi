// OWNER: Member 2 — Phase 4 engine tests. Judges: contracts/test_vectors/{prayer_blocks,free_gaps_with_prayer,now_and_next}.json.
import { describe, expect, it } from 'vitest';
import blocksVec from '../../../../../contracts/test_vectors/prayer_blocks.json';
import gapsVec from '../../../../../contracts/test_vectors/free_gaps_with_prayer.json';
import nowVec from '../../../../../contracts/test_vectors/now_and_next.json';
import type { PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import type { Gap } from '@/shared/types/engine';
import { PRAYERS } from '@/shared/constants/phase4';
import { buildDay, type DayResult } from './buildDay';
import { nowAndNext } from './nowAndNext';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const hm = (d: string | Date) => { const x = new Date(d); return `${String(x.getHours()).padStart(2, '0')}:${String(x.getMinutes()).padStart(2, '0')}`; };
const settings = (o: object = {}): UserSettings => ({
  ...base, id: 's', display_name: null, locale: 'ar', timezone: 'UTC', city: null, latitude: 0, longitude: 0, prayer_method: 3, theme: 'system',
  week_start_day: 6, bedtime_after_isha_min: 90, safety_margin_pct: 10, bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: null,
  wake_offset_min: 0, trip_margin_min: 15, prayer_settings: null, field_mode: false, field_state: {}, ...o,
} as UserSettings);
const routine = (o: object): Routine => ({
  ...base, start_prayer: null, start_offset_min: 0, end_prayer: null, end_offset_min: 0, place_id: null, companion_goal_id: null, color: null,
  from_place_id: null, to_place_id: null, margin_min: null, anchor_routine_id: null, anchor_side: null, ...o,
} as Routine);
const times = blocksVec.prayer_times;
const prayerDay = (date: string): PrayerDay => ({ ...base, id: 'p', date, latitude: 0, longitude: 0, method: 3, ...times } as PrayerDay);
const build = (date: string, routines: object[], ps: object | null): DayResult =>
  buildDay(date, routines.map(routine), [], prayerDay(date), settings({ ...blocksVec.settings, prayer_settings: ps }));

const gapsOf = (gaps: Gap[]) => gaps.map((g) => ({ start: hm(g.start), end: hm(g.end), minutes: g.minutes, usable_min: g.usableMinutes }));
const ledgerOf = ({ accounts, freeMin, crumbsMin, windowMin, balanced }: DayResult['ledger']) =>
  ({ accounts, free_min: freeMin, crumbs_min: crumbsMin, window_min: windowMin, balanced });
const prayersOf = (d: DayResult) => d.prayers.map((g) => ({
  prayer: g.prayer, jama: hm(g.jama), start: hm(g.start), end: hm(g.end), overlap: g.overlap, visible: g.visible.map((v) => [hm(v.start), hm(v.end)]),
}));

describe('prayer_blocks.json (rule P)', () => {
  for (const s of blocksVec.scenarios) {
    it(s.name, () => {
      const d = build(s.date, s.routines, s.prayer_settings);
      expect([hm(d.dayStart), hm(d.dayEnd)]).toEqual(s.window);
      expect(d.blocks.filter((b) => !b.source).map((b) => [b.title, hm(b.start), hm(b.end)])).toEqual(s.explicit);
      expect(prayersOf(d)).toEqual(s.generated);
      expect(d.suppressed).toEqual(s.suppressed);
      expect(d.blocks.filter((b) => b.source).map((b) => [b.prayer, b.kind, hm(b.start), hm(b.end)]))
        .toEqual(s.generated.flatMap((g) => g.visible.map((v) => [g.prayer, 'prayer', v[0], v[1]])));
      expect(ledgerOf(d.ledger)).toEqual(s.ledger);
      expect(gapsOf(d.gaps)).toEqual(s.gaps);
      expect(gapsOf(d.ledger.gaps)).toEqual(s.gaps);
    });
  }
});

describe('free_gaps_with_prayer.json', () => {
  const allOff = { enabled: Object.fromEntries(PRAYERS.map((p) => [p, false])) };
  for (const c of gapsVec.cases) {
    const s = blocksVec.scenarios.find((x) => x.name === c.scenario)!;
    it(`${c.scenario}: without (null and all disabled) and with prayer`, () => {
      for (const [ps, expected] of [[null, c.without_prayer], [allOff, c.without_prayer], [s.prayer_settings, c.with_prayer]] as const) {
        const d = build(s.date, s.routines, ps);
        expect(gapsOf(d.gaps)).toEqual(expected.gaps);
        expect(ledgerOf(d.ledger)).toEqual(expected.ledger);
      }
    });
  }
});

describe('now_and_next.json (rule N)', () => {
  const day = build(nowVec.date, nowVec.routines, {});
  it('window', () => expect([hm(day.dayStart), hm(day.dayEnd)]).toEqual(nowVec.window));
  for (const { now, ...expected } of nowVec.cases) {
    it(now, () => {
      const [y, mo, d] = nowVec.date.split('-').map(Number);
      const [h, mi, se = 0] = now.split(':').map(Number);
      expect(nowAndNext(day, new Date(y, mo - 1, d, h, mi, se), settings(nowVec.settings))).toEqual(expected);
    });
  }
});

describe('edge cases', () => {
  const friday = '2026-11-20';
  const appointment = { id: 'a', title: 'موعد', kind: 'university', sort_order: 1, day_of_week: 2, days_mask: 2, day_overrides: {}, start_mode: 'fixed',
    start_time: '11:30', end_mode: 'fixed', end_time: '12:30', duration_min: null, active: true, learn: true };

  it('Friday dhuhr uses jumuah, and a venue override does not change it', () => {
    const d = build(friday, [], { venue_overrides: [{ days: [5], prayers: ['dhuhr'], venue: 'home' }] });
    expect(prayersOf(d).find((g) => g.prayer === 'dhuhr')).toMatchObject({ jama: '11:55', start: '11:40', end: '12:33' });
  });
  it('a prayer fully covered by a fixed appointment stays listed but owns nothing', () => {
    const d = build('2026-11-17', [appointment], {});
    expect(prayersOf(d).find((g) => g.prayer === 'dhuhr')).toMatchObject({ overlap: true, visible: [] });
    expect(d.blocks.some((b) => b.prayer === 'dhuhr')).toBe(false);
    expect(d.ledger.balanced).toBe(true);
  });
  it('null turns generation off, {} turns it on with the defaults', () => {
    const off = build(friday, [], null), on = build(friday, [], {});
    expect([off.blocks.length, off.prayers.length, off.suppressed.length]).toEqual([0, 0, 0]);
    expect(on.prayers).toHaveLength(5);
  });
  it('missing prayer times generate nothing', () => {
    expect(buildDay(friday, [], [], undefined, settings({ prayer_settings: {} })).prayers).toEqual([]);
  });
});

describe('round D start rule: start = max(adhan, jama - (prep + walk))', () => {
  const day = '2026-11-17';   // Tuesday
  const at = (d: DayResult, p: string) => d.prayers.find((g) => g.prayer === p)!;
  const longPrep = { venues: { mosque_home: { prep_min: 10, walk_min: 8, prayer_min: 10, return_min: 0 } } };

  it('defaults: iqama is 20/20/20/10/10 minutes after the adhan', () => {
    const d = build(day, [], {});
    expect(d.prayers.map((g) => [g.prayer, (Date.parse(g.jama) - Date.parse(`${day}T${times[g.prayer as keyof typeof times]}:00`)) / 60000]).length).toBe(5);
    expect(d.prayers.map((g) => hm(g.jama))).toEqual(['05:30', '12:00', '14:50', '17:05', '18:30']);
  });
  it('a block starts exactly at the adhan when prep + walk exceed the iqama offset (maghrib, isha)', () => {
    const d = build(day, [], longPrep);
    expect([at(d, 'maghrib').start, at(d, 'isha').start].map(hm)).toEqual(['16:55', '18:20']);
    expect(hm(at(d, 'maghrib').jama)).toBe('17:05');
  });
  it('equal to the offset starts at the adhan; one minute less starts one minute later', () => {
    const eq = build(day, [], { venues: { mosque_home: { prep_min: 5, walk_min: 5, prayer_min: 10, return_min: 0 } } });
    expect(hm(at(eq, 'maghrib').start)).toBe('16:55');
    const less = build(day, [], { venues: { mosque_home: { prep_min: 5, walk_min: 4, prayer_min: 10, return_min: 0 } } });
    expect(hm(at(less, 'maghrib').start)).toBe('16:56');
  });
  it('dhuhr (offset 20) still deducts the part that fits after the adhan', () => {
    expect(hm(at(build(day, [], longPrep), 'dhuhr').start)).toBe('11:42');
  });
  it('minutes between the adhan and the start stay free', () => {
    const d = build(day, [], { venues: { mosque_home: { prep_min: 2, walk_min: 0, prayer_min: 10, return_min: 0 } } });
    expect(hm(at(d, 'maghrib').start)).toBe('17:03');
    expect(d.gaps.some((g) => hm(g.start) <= '16:55' && hm(g.end) === '17:03')).toBe(true);
  });
});
