// OWNER: Member 2 — judges: field_questions.json, field_answers.json, tasks_for_moment.json (every case).
import { describe, expect, it } from 'vitest';
import qVec from '../../../../../contracts/test_vectors/field_questions.json';
import aVec from '../../../../../contracts/test_vectors/field_answers.json';
import tVec from '../../../../../contracts/test_vectors/tasks_for_moment.json';
import { blockAnswer, normalizeGroup, pendingQuestions, splitPrayer, tasksForMoment, type FieldItem } from './fieldLogic';

describe('field_questions.json', () => {
  it.each(qVec.cases)('$name', (c) => {
    expect(pendingQuestions(c.field_mode, c.skipped, c.now_min, c.items as FieldItem[])).toEqual({ now: c.now, missed: c.missed });
  });
  it('a skipped ref never comes back, from "now" or from "missed"', () => {
    const items: FieldItem[] = [{ kind: 'block', ref: 'a', block_kind: 'work', end_min: 100, state: 'open' }, { kind: 'block', ref: 'b', block_kind: 'work', end_min: 0, state: 'open' }];
    expect(pendingQuestions(true, ['a', 'b'], 120, items)).toEqual({ now: [], missed: [] });
    expect(pendingQuestions(true, new Set(['b']), 120, items).now).toEqual([{ type: 'block', ref: 'a' }]);
  });
});

describe('field_answers.json', () => {
  it.each(aVec.block_answer)('block_answer: $name', (c) => {
    expect(blockAnswer({ answer: c.answer as 'planned', planned_start: c.planned_start, planned_end: c.planned_end, now: c.now,
      end_choice: c.end_choice as 'now', at_end: c.at_end, at_start: c.at_start })).toEqual({ event: c.event, activity: c.activity });
  });
  it.each(aVec.split_prayer)('split_prayer $depart→$done', (c) => {
    expect(splitPrayer(c.depart, c.done, c.walk_min, c.prayer_min, c.return_min)).toEqual(c.split);
  });
});

describe('tasks_for_moment.json', () => {
  for (const c of tVec.cases) {
    it(c.name, () => {
      expect(tasksForMoment(c.now_min, c.prayer_end as Parameters<typeof tasksForMoment>[1], c.tasks as Parameters<typeof tasksForMoment>[2])).toEqual({ ids: c.ids, more: c.more });
    });
  }
});

describe('normalizeGroup', () => {
  it('trims, collapses spaces, cuts to 60, empty → null', () => {
    expect(normalizeGroup('  امتحان   نهائي ')).toBe('امتحان نهائي');
    expect(normalizeGroup('x'.repeat(80))).toHaveLength(60);
    expect([normalizeGroup('   '), normalizeGroup(null)]).toEqual([null, null]);
  });
});
