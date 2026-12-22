import { describe, expect, it } from 'vitest';
import type { Idea } from '@/shared/types/entities';
import { tasksStrings } from './strings.tasks';
import { batchPayloads, batchTitles, draftOf, emptyDraft, groupTasks, patchOfDraft, reminderInputOf, toggleBefore, upcomingTasks } from './taskMoment';
import { reminderInstants } from './reminders';

const mk = (o: Partial<Idea>): Idea => ({
  id: 'x', user_id: 'u', created_at: '2026-12-01T08:00:00Z', updated_at: '2026-12-01T08:00:00Z', deleted_at: null,
  title: 't', body: null, kind: 'task', status: 'active', priority: 0, tags: [], source: 'typed', remind_at: null, link_url: null, meta: {}, pinned: false,
  remind_prayer: null, remind_offset_min: 0, remind_date: null, remind_before_min: [], group_name: null, ...o,
} as Idea);
const PRAYER_MIN: Record<string, number> = { fajr: 300, dhuhr: 727, asr: 900, maghrib: 1020, isha: 1100 };
const pm = (_d: string, p: string) => PRAYER_MIN[p] ?? null;

describe('moment draft ⇄ columns', () => {
  it('«بدون» clears every moment column and the lead times', () => {
    expect(patchOfDraft({ ...emptyDraft(), before: [60] })).toEqual({ ok: true, patch: { remind_at: null, remind_prayer: null, remind_offset_min: 0, remind_date: null, remind_before_min: [] } });
  });
  it('date only', () => {
    expect(patchOfDraft({ ...emptyDraft(), choice: 'date', date: '2026-12-28', before: [60, 1440, 60] })).toEqual({ ok: true, patch: { remind_at: null, remind_prayer: null, remind_offset_min: 0, remind_date: '2026-12-28', remind_before_min: [1440, 60] } });
    expect(patchOfDraft({ ...emptyDraft(), choice: 'date' })).toEqual({ ok: false, error: 'dateRequired' });
  });
  it('after a prayer (negative offset allowed, bounded)', () => {
    const r = patchOfDraft({ ...emptyDraft(), choice: 'prayer', prayer: 'asr', offset: '-30', date: '2026-12-21', before: [10] });
    expect(r).toEqual({ ok: true, patch: { remind_at: null, remind_prayer: 'asr', remind_offset_min: -30, remind_date: '2026-12-21', remind_before_min: [10] } });
    expect(patchOfDraft({ ...emptyDraft(), choice: 'prayer', offset: '900', date: '2026-12-21' })).toEqual({ ok: false, error: 'offsetInvalid' });
    expect(patchOfDraft({ ...emptyDraft(), choice: 'prayer', offset: '1.5', date: '2026-12-21' })).toEqual({ ok: false, error: 'offsetInvalid' });
    expect(patchOfDraft({ ...emptyDraft(), choice: 'prayer', offset: '0' })).toEqual({ ok: false, error: 'dateRequired' });
  });
  it('exact time: a datetime-local value becomes remind_at; invalid is rejected', () => {
    const r = patchOfDraft({ ...emptyDraft(), choice: 'at', at: '2026-12-21T15:00' });
    expect(r.ok && r.patch.remind_at).toBe(new Date(2026, 11, 21, 15, 0).toISOString());
    expect(patchOfDraft({ ...emptyDraft(), choice: 'at', at: '' })).toEqual({ ok: false, error: 'atInvalid' });
  });
  it('draftOf reads the columns back (prayer wins over time, then date)', () => {
    expect(draftOf(mk({ remind_prayer: 'dhuhr', remind_offset_min: 15, remind_date: '2026-12-21', remind_at: '2026-12-21T10:00:00Z', remind_before_min: [60] }))).toMatchObject({ choice: 'prayer', prayer: 'dhuhr', offset: '15', date: '2026-12-21', before: [60] });
    expect(draftOf(mk({ remind_at: new Date(2026, 11, 21, 15, 0).toISOString() }))).toMatchObject({ choice: 'at', at: '2026-12-21T15:00' });
    expect(draftOf(mk({ remind_date: '2026-12-28' }))).toMatchObject({ choice: 'date', date: '2026-12-28' });
    expect(draftOf(mk({}))).toMatchObject({ choice: 'none' });
    expect(draftOf({ remind_at: null, remind_prayer: null, remind_offset_min: 0, remind_date: null } as Idea).before).toEqual([]); // old rows without the new columns
  });
  it('lead-time presets toggle, at most 5', () => {
    expect(toggleBefore([], 60)).toEqual([60]);
    expect(toggleBefore([60, 10], 60)).toEqual([10]);
    expect(toggleBefore([10, 60, 1440, 2880, 10080], 10)).toEqual([60, 1440, 2880, 10080]);
  });
});

describe('batches', () => {
  it('one task per non-empty line, spaces collapsed', () => {
    expect(batchTitles('  حليب  \n\nخبز   طازج\r\n   \nأرز')).toEqual(['حليب', 'خبز طازج', 'أرز']);
    expect(batchTitles('')).toEqual([]);
    expect(batchTitles(Array.from({ length: 80 }, (_, i) => `م${i}`).join('\n'))).toHaveLength(50);
  });
  it('N tasks share one group and one moment; every other column is the quick-task default', () => {
    const moment = { remind_at: null, remind_prayer: 'dhuhr' as const, remind_offset_min: 15, remind_date: '2026-12-21', remind_before_min: [60] };
    const rows = batchPayloads('حليب\nخبز\nأرز', '  مشتريات   الظهر ', moment);
    expect(rows).toHaveLength(3);
    for (const r of rows) expect(r).toMatchObject({ kind: 'task', status: 'active', group_name: 'مشتريات الظهر', ...moment });
    expect(rows.map((r) => r.title)).toEqual(['حليب', 'خبز', 'أرز']);
    expect(batchPayloads('x', '   ', moment)[0].group_name).toBeNull();
  });
});

describe('grouping', () => {
  it('groups by normalized name in first-appearance order, ungrouped last; the group itself carries no state', () => {
    const l = [mk({ id: '1', group_name: 'ب' }), mk({ id: '2' }), mk({ id: '3', group_name: ' أ ' }), mk({ id: '4', group_name: 'ب' }), mk({ id: '5', group_name: '   ' })];
    const g = groupTasks(l);
    expect(g.map((x) => [x.name, x.tasks.map((t) => t.id)])).toEqual([['ب', ['1', '4']], ['أ', ['3']], [null, ['2', '5']]]);
    expect(l.every((t) => t.status === 'active')).toBe(true);
  });
});

describe('upcoming tasks («قادم» on the web)', () => {
  const NOW = new Date(2026, 11, 20, 10, 0);
  it('maps a task to the vector input and its due moment', () => {
    const t = mk({ remind_prayer: 'dhuhr', remind_offset_min: 15, remind_date: '2026-12-21', remind_before_min: [60] });
    const inp = reminderInputOf(t, NOW, pm)!;
    expect(inp).toMatchObject({ kind: 'prayer', date: '2026-12-21', minute: 727, offset_min: 15, before_min: [60], now_date: '2026-12-20', now_min: 600 });
    expect(reminderInstants(inp).map((i) => [i.at, i.before_min])).toEqual([['2026-12-21T11:22', 60], ['2026-12-21T12:22', 0]]);
  });
  it('lists open tasks due within 7 days, soonest first; skips done, deleted, past, far and moment-less ones', () => {
    const l = [
      mk({ id: 'far', remind_date: '2026-12-29' }), mk({ id: 'edge', remind_date: '2026-12-27' }), mk({ id: 'soon', remind_date: '2026-12-21' }),
      mk({ id: 'past', remind_date: '2026-12-19' }), mk({ id: 'done', remind_date: '2026-12-21', status: 'done' }), mk({ id: 'del', remind_date: '2026-12-21', deleted_at: 'x' }),
      mk({ id: 'none' }), mk({ id: 'at', remind_at: new Date(2026, 11, 20, 15, 0).toISOString() }), mk({ id: 'idea', kind: 'other', remind_date: '2026-12-21' }),
      mk({ id: 'noTimes', remind_prayer: 'asr', remind_date: '2026-12-21' }),
    ];
    expect(upcomingTasks(l, NOW, (d, p) => (p === 'asr' ? null : pm(d, p))).map((u) => u.task.id)).toEqual(['at', 'soon', 'edge']);
  });
});

describe('language', () => {
  it('task strings contain no accounting/punishing wording and say the notification arrives on the phone', () => {
    const banned = ['فشل', 'تأخر', 'ضاع', 'فات', 'تقصير', 'عقاب', 'خسر', 'متأخر', 'late', 'missed', 'lost', 'failed'];
    const all = Object.values(tasksStrings).map((v) => (typeof v === 'function' ? (v as (a: never, b: never) => string)(1 as never, 2 as never) : v)).join(' ');
    for (const w of banned) expect(all).not.toContain(w);
    expect(tasksStrings.webNote).toContain('الهاتف');
    expect(tasksStrings.webNote).toContain('قادم');
  });
});
