import { beforeEach, describe, expect, it } from 'vitest';
import { ADD_ITEMS, SECTIONS, rememberTab, resetTabMemory, sectionFor, sectionTarget, tabFor } from './nav';

const byId = (id: string) => SECTIONS.find((s) => s.id === id)!;

describe('sectionFor', () => {
  it.each([
    ['/today', 'today'],
    ['/week', 'schedule'], ['/routines', 'schedule'], ['/places', 'schedule'],
    ['/goals', 'goals'], ['/quran', 'goals'], ['/quran/today', 'goals'], ['/sleep', 'goals'], ['/reports', 'goals'],
    ['/tasks', 'notebook'], ['/ideas', 'notebook'], ['/ideas/x', 'notebook'], ['/journal', 'notebook'],
    ['/tasks?new=1', 'notebook'], ['/week/', 'schedule'],
  ])('%s → %s', (path, id) => expect(sectionFor(path)).toBe(id));

  it.each(['/', '/settings', '/settings/day', '/login', '/onboarding', '/weekly', '/ideasx'])('%s has no section', (path) => {
    expect(sectionFor(path)).toBeNull();
  });

  it('keeps /quran/today under the Quran tab', () => expect(tabFor('/quran/today')).toBe('/quran'));
});

describe('section order and tab memory', () => {
  beforeEach(resetTabMemory);

  it('lists sections and tabs in contract order', () => {
    expect(SECTIONS.map((s) => [s.id, s.tabs.map((t) => t.to)])).toEqual([
      ['today', []],
      ['schedule', ['/week', '/routines', '/places']],
      ['goals', ['/goals', '/quran', '/sleep', '/reports']],
      ['notebook', ['/tasks', '/ideas', '/journal']],
    ]);
  });

  it('opens the first tab, then the last one visited', () => {
    expect(sectionTarget(byId('notebook'))).toBe('/tasks');
    rememberTab('/ideas/x');
    rememberTab('/week');
    rememberTab('/settings');
    expect(sectionTarget(byId('notebook'))).toBe('/ideas');
    expect(sectionTarget(byId('schedule'))).toBe('/week');
  });
});

describe('(+) menu', () => {
  it('has the five options and their targets', () => {
    expect(ADD_ITEMS.map((i) => [i.id, i.to])).toEqual([
      ['task', '/tasks?new=1'], ['idea', null], ['event', '/today?new=1'], ['done', '/goals?new=1'], ['journal', '/journal?new=1'],
    ]);
  });
});
