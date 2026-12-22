// OWNER: Member 2 — builds the `items` of contract §3 from the plan of today and yesterday, the events and the sleep logs. Pure.
import { PRAYERS, type PrayerKey } from '@/shared/constants/phase4';
import type { CalEvent, PrayerDay, SleepLog } from '@/shared/types/entities';
import { hhmmOn, toISODate } from '@/shared/lib/time';
import type { DayResult } from '../engine/buildDay';
import { ASKED_BLOCK_KINDS, type FieldItem } from './fieldLogic';

export type FieldDetail =
  | { type: 'block'; routineId: string; dateISO: string; title: string; kind: string; start: Date; end: Date; occurrence: CalEvent | null }
  | { type: 'prayer'; prayer: PrayerKey; plannedStart: Date; plannedEnd: Date; event: CalEvent | null }
  | { type: 'wake'; dateISO: string; plannedWake: Date };

export interface DayInput { dateISO: string; day: Pick<DayResult, 'blocks' | 'prayers' | 'suppressed' | 'dayStart' | 'dayEnd'>; prayer: PrayerDay | undefined }
export interface FieldItems { items: FieldItem[]; details: Map<string, FieldDetail>; todayMidnight: Date }

const minutesFrom = (midnight: Date, d: Date | string) => Math.round((new Date(d).getTime() - midnight.getTime()) / 60000);

/** The prayer a hand-written prayer event belongs to: the last one whose adhan is not after the event start. */
export function prayerOfEvent(e: Pick<CalEvent, 'starts_at'>, prayer: PrayerDay | undefined, dateISO: string): PrayerKey | null {
  if (!prayer) return null;
  const start = new Date(e.starts_at).getTime();
  let found: PrayerKey | null = null;
  for (const p of PRAYERS) {
    const t = prayer[p];
    if (typeof t === 'string' && /^\d{1,2}:\d{2}/.test(t) && hhmmOn(dateISO, t.slice(0, 5)).getTime() <= start) found = p;
  }
  return found;
}

export function buildFieldItems(a: { todayISO: string; today: DayInput; yesterday: DayInput | null; events: CalEvent[]; sleepLogs: SleepLog[] }): FieldItems {
  const midnight = hhmmOn(a.todayISO, '00:00');
  const items: FieldItem[] = [];
  const details = new Map<string, FieldDetail>();
  const live = a.events.filter((e) => !e.deleted_at);

  // blocks: every occurrence of a routine, yesterday and today
  for (const d of [a.yesterday, a.today]) {
    if (!d) continue;
    for (const b of d.day.blocks) {
      if (b.source === 'generated' || !b.routineId || !(ASKED_BLOCK_KINDS as readonly string[]).includes(b.kind)) continue;
      const ref = `${b.routineId}:${d.dateISO}`;
      if (details.has(ref)) continue;
      const occ = live.find((e) => e.is_exception && e.routine_id === b.routineId && toISODate(new Date(e.starts_at)) === d.dateISO) ?? null;
      const answered = !!occ && (occ.status === 'done' || occ.status === 'skipped');
      items.push({ kind: 'block', ref, block_kind: b.kind, end_min: minutesFrom(midnight, b.end), state: answered ? 'answered' : 'open' });
      details.set(ref, { type: 'block', routineId: b.routineId, dateISO: d.dateISO, title: b.title, kind: b.kind, start: new Date(b.start), end: new Date(b.end), occurrence: occ });
    }
  }

  // prayers of today: a generated block, or the explicit event that replaced it
  const t = a.today;
  const explicit = new Map<PrayerKey, CalEvent>();
  for (const e of live) {
    if (e.kind !== 'prayer' || e.routine_id || e.status === 'skipped' || toISODate(new Date(e.starts_at)) !== a.todayISO) continue;
    const p = prayerOfEvent(e, t.prayer, a.todayISO);
    if (p && !explicit.has(p)) explicit.set(p, e);
  }
  for (const p of PRAYERS) {
    const ref = `${a.todayISO}:${p}`;
    const ev = explicit.get(p) ?? null;
    if (ev) {
      const state = ev.status === 'done' || ev.actual_end_at ? 'answered' : ev.actual_start_at ? 'departed' : 'none';
      items.push({ kind: 'prayer', ref, start_min: minutesFrom(midnight, ev.starts_at), end_min: minutesFrom(midnight, ev.ends_at), state });
      details.set(ref, { type: 'prayer', prayer: p, plannedStart: new Date(ev.starts_at), plannedEnd: new Date(ev.ends_at), event: ev });
      continue;
    }
    const g = t.day.prayers.find((x) => x.prayer === p);
    if (!g) continue;
    items.push({ kind: 'prayer', ref, start_min: minutesFrom(midnight, g.start), end_min: minutesFrom(midnight, g.end), state: 'none' });
    details.set(ref, { type: 'prayer', prayer: p, plannedStart: new Date(g.start), plannedEnd: new Date(g.end), event: null });
  }

  // wake of today
  const wakeAnswered = a.sleepLogs.some((s) => !s.deleted_at && toISODate(new Date(s.sleep_end)) === a.todayISO);
  items.push({ kind: 'wake', ref: a.todayISO, wake_min: minutesFrom(midnight, t.day.dayStart), state: wakeAnswered ? 'answered' : 'open' });
  details.set(a.todayISO, { type: 'wake', dateISO: a.todayISO, plannedWake: new Date(t.day.dayStart) });

  return { items, details, todayMidnight: midnight };
}
