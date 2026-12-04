// OWNER: Member 2 — tests for the «اربط بوقت الصلاة» draft logic and the block badge.
import { describe, expect, it } from 'vitest';
import { anchorPreview, draftFromEvent, durationFromTimes, emptyEventDraft, eventDraftToPayload, minutesBetween, validateEventDraft } from './eventDraft';
import { anchorBadge, formatClock } from './format';
import type { CalEvent } from '@/shared/types/entities';

const PRAYER = { fajr: '05:10', sunrise: '06:30', dhuhr: '11:40', asr: '14:30', maghrib: '16:55', isha: '18:20' };
const DATE = '2026-11-15';
const hm = (iso: string) => formatClock(iso);
const anchoredDraft = (o = {}) => ({ ...emptyEventDraft(DATE), title: 'مراجعة', anchored: true, anchor_prayer: 'maghrib' as const, anchor_dir: 'before' as const, anchor_offset: '30', duration_min: '20', ...o });

describe('anchored event draft', () => {
  it('preview and stored times are computed from that day\'s prayer times (maghrib − 30, 20 min)', () => {
    const d = anchoredDraft();
    const p = anchorPreview(d, PRAYER)!;
    expect([formatClock(p.start), formatClock(p.end)]).toEqual(['16:25', '16:45']);
    const payload = eventDraftToPayload(d, PRAYER);
    expect([hm(payload.starts_at), hm(payload.ends_at)]).toEqual(['16:25', '16:45']);
    expect(payload).toMatchObject({ anchor_prayer: 'maghrib', anchor_offset_min: -30 });
  });
  it('"after" gives a positive offset', () => {
    expect(eventDraftToPayload(anchoredDraft({ anchor_dir: 'after', anchor_offset: '15', anchor_prayer: 'fajr' }), PRAYER)).toMatchObject({ anchor_prayer: 'fajr', anchor_offset_min: 15 });
  });
  it('changing the date/location (other prayer times) changes the stored times', () => {
    const other = { ...PRAYER, maghrib: '16:40' };
    expect(hm(eventDraftToPayload(anchoredDraft(), other).starts_at)).toBe('16:10');
  });
  it('without prayer times the typed times are stored (algorithms.md §5) but the anchor is kept', () => {
    const payload = eventDraftToPayload(anchoredDraft({ start: '09:00', end: '09:30' }), undefined);
    expect([hm(payload.starts_at), hm(payload.ends_at)]).toEqual(['09:00', '09:30']);
    expect(payload).toMatchObject({ anchor_prayer: 'maghrib', anchor_offset_min: -30 });
  });
  it('a non-anchored draft stores a null anchor and offset 0', () => {
    expect(eventDraftToPayload({ ...emptyEventDraft(DATE), title: 'x' }, PRAYER)).toMatchObject({ anchor_prayer: null, anchor_offset_min: 0 });
  });
  it('validation: offset range; duration only when prayer times are known; typed times otherwise', () => {
    expect(validateEventDraft(anchoredDraft({ anchor_offset: '800' }), { prayerAvailable: true }).anchor).toBeTruthy();
    expect(validateEventDraft(anchoredDraft({ anchor_offset: '-5' }), { prayerAvailable: true }).anchor).toBeTruthy();
    expect(validateEventDraft(anchoredDraft({ duration_min: '0' }), { prayerAvailable: true }).duration).toBeTruthy();
    expect(validateEventDraft(anchoredDraft(), { prayerAvailable: true })).toEqual({});
    expect(validateEventDraft(anchoredDraft({ start: '', end: '' }), { prayerAvailable: false }).times).toBeTruthy();
    expect(validateEventDraft(anchoredDraft(), { prayerAvailable: false })).toEqual({});
  });
  it('round-trips a stored anchored event', () => {
    const e = { id: 'e', user_id: 'u', created_at: '', updated_at: '', deleted_at: null, title: 'مراجعة', kind: 'other', starts_at: new Date('2026-11-15T16:25').toISOString(), ends_at: new Date('2026-11-15T16:45').toISOString(), status: 'planned', place_id: null, routine_id: null, notes: null, is_exception: false, anchor_prayer: 'maghrib', anchor_offset_min: -30 } as CalEvent;
    const d = draftFromEvent(e);
    expect(d).toMatchObject({ anchored: true, anchor_prayer: 'maghrib', anchor_dir: 'before', anchor_offset: '30', duration_min: '20' });
  });
  it('turning anchoring on keeps the current length; minutesBetween rolls over midnight', () => {
    expect(durationFromTimes({ start: '09:00', end: '10:30', duration_min: '60' })).toBe('90');
    expect(minutesBetween('23:00', '01:00')).toBe(120);
    expect(minutesBetween('', '01:00')).toBeNull();
  });
});

describe('anchorBadge', () => {
  it('formats prayer ± minutes', () => {
    expect(anchorBadge('fajr', 15)).toBe('الفجر + 15');
    expect(anchorBadge('maghrib', -30)).toBe('المغرب − 30');
    expect(anchorBadge('asr', 0)).toBe('العصر');
    expect(anchorBadge('isha', undefined)).toBe('العشاء');
  });
});
