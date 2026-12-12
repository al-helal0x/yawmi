// Member 3 (phase 3) — Rules M + A of contracts/phase3_routines.md. Pure TS twin of `ledger()` in tools/phase3_reference.py.
// The balancing account is FREE time: Σ accounts + free + crumbs = window length (always).
import type { UserSettings, PrayerDay } from '@/shared/types/entities';
import type { ResolvedBlock } from '@/shared/types/engine';
import { hhmmOn } from '@/shared/lib/time';
import { dayBounds } from '../schedule/engine/computeGaps';

import { MIN_GAP_MIN } from '@/shared/constants/phase4';
export { MIN_GAP_MIN } from '@/shared/constants/phase4';
/** Account names: every block kind + the computed `margin`. `free` and `crumbs` are reported next to them. */
export const MARGIN_ACCOUNT = 'margin';

/** Minutes are counted from 00:00 of the day (may exceed 1440 when the window runs past midnight). */
export interface LedgerBlock { kind: string; start: number; end: number; margin_min?: number | null }
export interface LedgerGap { start: number; end: number; minutes: number; usable_min: number }
export interface Ledger { accounts: Record<string, number>; free_min: number; crumbs_min: number; window_min: number; gaps: LedgerGap[]; balanced: boolean }

export function ledger(blocks: LedgerBlock[], winStart: number, winEnd: number, tripMargin: number, safetyPct: number): Ledger {
  const len = Math.max(0, winEnd - winStart);
  const owner: (string | null)[] = new Array(len).fill(null);
  // 1) blocks: the earliest start wins an overlap (stable for equal starts)
  [...blocks].sort((a, b) => a.start - b.start).forEach((b) => {
    for (let m = Math.max(b.start, winStart); m < Math.min(b.end, winEnd); m++) if (owner[m - winStart] === null) owner[m - winStart] = b.kind;
  });
  // 2) margins around commute blocks yield to every block and to the window edges
  for (const b of blocks) {
    if (b.kind !== 'commute') continue;
    const mg = b.margin_min ?? tripMargin;
    for (const [lo, hi] of [[b.start - mg, b.start], [b.end, b.end + mg]] as const) {
      for (let m = Math.max(lo, winStart); m < Math.min(hi, winEnd); m++) if (owner[m - winStart] === null) owner[m - winStart] = MARGIN_ACCOUNT;
    }
  }
  // 3) remaining holes: ≥15 min → free gaps, shorter → crumbs
  const accounts: Record<string, number> = {}, gaps: LedgerGap[] = [];
  let crumbs = 0, i = 0;
  while (i < len) {
    if (owner[i] === null) {
      let j = i; while (j < len && owner[j] === null) j++;
      const n = j - i;
      if (n >= MIN_GAP_MIN) gaps.push({ start: winStart + i, end: winStart + j, minutes: n, usable_min: Math.floor((n * (100 - safetyPct)) / 100) });
      else crumbs += n;
      i = j;
    } else { const k = owner[i] as string; accounts[k] = (accounts[k] ?? 0) + 1; i++; }
  }
  const free = gaps.reduce((s, g) => s + g.minutes, 0);
  const sum = Object.values(accounts).reduce((s, v) => s + v, 0);
  return { accounts, free_min: free, crumbs_min: crumbs, window_min: len, gaps, balanced: sum + free + crumbs === len };
}

type WindowSettings = Pick<UserSettings, 'bedtime_after_isha_min'> & Partial<Pick<UserSettings, 'target_bedtime' | 'target_wake_time' | 'bedtime_prayer' | 'bedtime_offset_min' | 'wake_prayer' | 'wake_offset_min'>>;
const hm = (v: string | null | undefined) => { const x = /^(\d{1,2}):(\d{2})/.exec(v ?? ''); return x ? Number(x[1]) * 60 + Number(x[2]) : null; };

/**
 * Day window [wake target .. bedtime target] in minutes from 00:00 of `dateISO` (contract §5):
 * wake = prayer+offset when anchored, else target_wake_time, else the engine's dayStart (Fajr / 05:00);
 * bedtime = prayer+offset when anchored, else the engine's dayEnd (target_bedtime, or Isha + bedtime_after_isha_min).
 */
export function ledgerWindow(dateISO: string, prayer: PrayerDay | undefined, settings: WindowSettings): { start: number; end: number } {
  const base = dayBounds(dateISO, prayer, settings);
  const mid = hhmmOn(dateISO, '00:00').getTime();
  const rel = (d: Date) => Math.round((d.getTime() - mid) / 60000);
  let start = rel(base.dayStart), end = rel(base.dayEnd);
  const p = (name: string | null | undefined) => hm(name ? (prayer as unknown as Record<string, string> | undefined)?.[name] : null);
  const wp = p(settings.wake_prayer);
  if (wp != null) start = wp + (settings.wake_offset_min ?? 0);
  else { const w = hm(settings.target_wake_time); if (w != null) start = w; }
  const bp = p(settings.bedtime_prayer);
  if (bp != null) end = bp + (settings.bedtime_offset_min ?? 0);
  return { start, end };
}

/** Ledger of one engine day. A block's own `marginMin` (EngineBlock from buildDay) wins; else `marginOf(routineId)` supplies routine.margin_min. */
export function dayLedger(
  blocks: ResolvedBlock[], dateISO: string, win: { start: number; end: number },
  o: { tripMarginMin: number; safetyPct: number; marginOf?: (routineId: string | null) => number | null | undefined },
): Ledger {
  const mid = hhmmOn(dateISO, '00:00').getTime();
  const rel = (iso: string) => Math.round((new Date(iso).getTime() - mid) / 60000);
  const lb: LedgerBlock[] = blocks.map((b) => ({ kind: b.kind, start: rel(b.start), end: rel(b.end), margin_min: b.kind === 'commute' ? (b as { marginMin?: number | null }).marginMin ?? o.marginOf?.(b.routineId) ?? null : null }))
    .filter((b) => Number.isFinite(b.start) && Number.isFinite(b.end) && b.end > b.start);
  return ledger(lb, win.start, win.end, o.tripMarginMin, o.safetyPct);
}
