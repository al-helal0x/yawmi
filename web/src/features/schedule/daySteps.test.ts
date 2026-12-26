// OWNER: Member 2 — 2-b acceptance: the four states, and a neutral past without a record.
import { describe, expect, it } from 'vitest';
import type { CalEvent } from '@/shared/types/entities';
import type { EngineBlock } from './engine/types';
import { daySteps } from './daySteps';
import { hhmmOn } from '@/shared/lib/time';

const at = (hm: string) => hhmmOn('2026-11-15', hm).toISOString();
const block = (title: string, start: string, end: string, o: Partial<EngineBlock> = {}) =>
  ({ title, kind: 'work', start: at(start), end: at(end), routineId: title, ...o }) as EngineBlock;
const event = (o: Partial<CalEvent>) => ({ id: 'e', title: 'x', kind: 'work', status: 'done', starts_at: at('07:00'), ends_at: at('08:00'), ...o }) as CalEvent;

describe('daySteps (§2)', () => {
  const blocks = [
    block('منجزة', '07:00', '08:00', { eventId: 'd' }),
    block('مضت', '08:00', '09:00'),
    block('صلاة', '09:00', '09:20', { kind: 'prayer' }),
    block('طريق', '09:20', '09:40', { kind: 'commute' }),
    block('الحالية', '10:00', '11:00'),
    block('لاحقة', '12:00', '13:00'),
  ];
  const skipped = [event({ id: 's', title: 'متخطاة', status: 'skipped', starts_at: at('09:45') }), event({ id: 'p', kind: 'prayer', status: 'skipped' })];
  const steps = daySteps(blocks, [event({ id: 'd' })], skipped, hhmmOn('2026-11-15', '10:30'));

  it('leaves out prayer and the road, orders by start and gives each step its state', () => {
    expect(steps.map((s) => [s.title, s.status])).toEqual([
      ['منجزة', 'done'], ['مضت', 'past'], ['متخطاة', 'skipped'], ['الحالية', 'now'], ['لاحقة', 'upcoming'],
    ]);
  });
  it('a block is current from its start and past from its end', () => {
    const one = (hm: string) => daySteps([blocks[4]], [], [], hhmmOn('2026-11-15', hm))[0].status;
    expect([one('09:59'), one('10:00'), one('11:00')]).toEqual(['upcoming', 'now', 'past']);
  });
});
