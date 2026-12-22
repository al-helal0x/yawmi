// OWNER: Member 2 — round E optional backup columns: user_settings.field_mode/field_state, goals.unit/weekly_target_pages,
// activities.pages, ideas.remind_before_min/group_name. Round trip + old files import with the DB defaults.
import { describe, expect, it } from 'vitest';
import { SPECS } from './tableSpec';
import { sanitizeRow } from './planImport';

const base = { id: '11111111-1111-4111-8111-111111111111', updated_at: '2026-12-01T00:00:00Z' };
const goal = { ...base, title: 'قراءة', domain: 'reading', weekly_target_min: 120, active: true };
const activity = { ...base, title: 'قراءة', domain: 'reading', started_at: '2026-12-01T08:00:00Z', duration_min: 25, status: 'done' };
const idea = { ...base, title: 'امتحان', kind: 'task', status: 'inbox', priority: 1, tags: [], source: 'typed', meta: {}, pinned: false };

describe('round E columns: round trip', () => {
  it('user_settings', () => {
    const row = { ...base, field_mode: true, field_state: { skipped: { 'r1:2026-12-01': '2026-12-01T10:00:00Z' } } };
    expect(sanitizeRow('user_settings', row, [])).toMatchObject({ field_mode: true, field_state: row.field_state });
  });
  it('goals', () => {
    for (const unit of ['minutes', 'pages', 'both']) expect(sanitizeRow('goals', { ...goal, unit, weekly_target_pages: 70 }, [])).toMatchObject({ unit, weekly_target_pages: 70 });
  });
  it('activities (pages may be null)', () => {
    expect(sanitizeRow('activities', { ...activity, pages: 10 }, [])).toMatchObject({ pages: 10 });
    expect(sanitizeRow('activities', { ...activity, pages: null }, [])).toMatchObject({ pages: null });
  });
  it('ideas', () => {
    expect(sanitizeRow('ideas', { ...idea, remind_before_min: [10080, 1440, 60], group_name: 'الاختبارات' }, [])).toMatchObject({ remind_before_min: [10080, 1440, 60], group_name: 'الاختبارات' });
    expect(sanitizeRow('ideas', { ...idea, remind_before_min: [], group_name: null }, [])).toMatchObject({ remind_before_min: [], group_name: null });
  });
  it('the new columns are in the specs', () => {
    const names = (t: Parameters<typeof sanitizeRow>[0]) => SPECS[t].map((c) => c.name);
    expect([names('user_settings'), names('goals'), names('activities'), names('ideas')].flat()).toEqual(expect.arrayContaining(
      ['field_mode', 'field_state', 'unit', 'weekly_target_pages', 'pages', 'remind_before_min', 'group_name']));
  });
});

describe('an old file without the columns imports with the defaults', () => {
  it.each([['user_settings', base], ['goals', goal], ['activities', activity], ['ideas', idea]] as const)('%s', (table, row) => {
    const out = sanitizeRow(table, row, []);
    expect(out).not.toBeNull();
    for (const k of ['field_mode', 'field_state', 'unit', 'weekly_target_pages', 'pages', 'remind_before_min', 'group_name']) expect(out).not.toHaveProperty(k);
  });
});

describe('values the database would refuse are rejected', () => {
  it('bad unit, bad lead times, more than five, non-array', () => {
    expect(sanitizeRow('goals', { ...goal, unit: 'hours' }, [])).toBeNull();
    for (const v of [[0], [43201], [1.5], ['10'], [1, 2, 3, 4, 5, 6], 'x', null]) expect(sanitizeRow('ideas', { ...idea, remind_before_min: v }, [])).toBeNull();
    expect(sanitizeRow('user_settings', { ...base, field_state: [] }, [])).toBeNull();
  });
});
