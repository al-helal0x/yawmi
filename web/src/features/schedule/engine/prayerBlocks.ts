// OWNER: Member 2 — rule P: generated prayer blocks (contracts/phase4_prayer.md §3, ported from tools/phase4_reference.py).
// Pure. Generated blocks are computed on every build and never stored.
import { mergedPrayerSettings, PRAYERS, venueFor, type PrayerKey } from '@/shared/constants/phase4';
import type { ResolvedBlock } from '@/shared/types/engine';
import type { PrayerDay } from '@/shared/types/entities';
import { hhmmOn, isoDow } from '@/shared/lib/time';
import { PRAYER_BLOCK_TITLES } from '../strings.prayer';
import type { EngineBlock, Span } from './types';

export interface PrayerBlock {
  prayer: PrayerKey;
  /** ISO. `jama`, `start`, `end` are the unclipped, uncut times. */
  jama: string;
  start: string;
  end: string;
  /** True when at least one minute inside the day window was lost to an explicit block. */
  overlap: boolean;
  /** The minutes the prayer really owns (clipped to the window); may be empty. */
  visible: { start: string; end: string }[];
}
export interface PrayerBlocksResult { generated: PrayerBlock[]; suppressed: PrayerKey[] }

const MIN_MS = 60000;
const toMin = (d: string | Date) => Math.round((d instanceof Date ? d.getTime() : Date.parse(d)) / MIN_MS);
const toISO = (m: number) => new Date(m * MIN_MS).toISOString();

/** The legal time of a prayer ends at the next boundary; isha ends with the day window. */
const BOUNDARY: Record<PrayerKey, (keyof PrayerDay)[]> = {
  fajr: ['sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'],
  dhuhr: ['asr', 'maghrib', 'isha'],
  asr: ['maghrib', 'isha'],
  maghrib: ['isha'],
  isha: [],
};

/**
 * `explicit` = the blocks of `resolveDay` for the day. `stored` = `user_settings.prayer_settings`:
 * null/undefined = OFF, `{}` = on with the defaults. A prayer without a valid time that day is skipped.
 */
export function computePrayerBlocks(
  dateISO: string,
  explicit: ResolvedBlock[],
  prayer: PrayerDay | undefined,
  stored: Record<string, unknown> | null | undefined,
  window: Span,
): PrayerBlocksResult {
  const out: PrayerBlocksResult = { generated: [], suppressed: [] };
  if (!stored || !prayer) return out;
  const ps = mergedPrayerSettings(stored);
  const dow = isoDow(hhmmOn(dateISO, '12:00'));
  const ws = toMin(window.start), we = Math.max(ws, toMin(window.end));

  const timeOf = (name: keyof PrayerDay): number | null => {
    const t = prayer[name];
    return typeof t === 'string' && /^\d{1,2}:\d{2}/.test(t) ? toMin(hhmmOn(dateISO, t.slice(0, 5))) : null;
  };
  const legalEnd = (p: PrayerKey): number => {
    for (const name of BOUNDARY[p]) { const m = timeOf(name); if (m !== null) return m; }
    return we;
  };

  // Minute ownership: explicit first, then generated in prayer order. true = explicit, PrayerKey = generated.
  const owner: (true | PrayerKey | null)[] = new Array(we - ws).fill(null);
  for (const b of explicit) {
    for (let m = Math.max(toMin(b.start), ws); m < Math.min(toMin(b.end), we); m++) owner[m - ws] = true;
  }
  const explicitPrayerStarts = explicit.filter((b) => b.kind === 'prayer').map((b) => toMin(b.start));

  for (const p of PRAYERS) {
    const adhan = timeOf(p);
    if (ps.enabled[p] === false || adhan === null) continue;
    const boundary = legalEnd(p);
    if (explicitPrayerStarts.some((s) => s >= adhan && s < boundary)) { out.suppressed.push(p); continue; }

    const jumuah = p === 'dhuhr' && dow === 5;
    const prm = jumuah ? ps.jumuah : (ps.venues[venueFor(dow, p, ps)] ?? ps.venues.mosque_home);
    const jama = adhan + (jumuah ? ps.jumuah.iqama_offset_min : ps.iqama_offset_min[p]);
    const start = Math.max(adhan, jama - (prm.prep_min + prm.walk_min)); // nothing is deducted before the adhan (contract §3)
    const end = jama + prm.prayer_min + prm.return_min;

    let overlap = false;
    for (let m = Math.max(start, ws); m < Math.min(end, we); m++) {
      if (owner[m - ws] === null) owner[m - ws] = p;
      else if (owner[m - ws] === true) overlap = true;
    }
    out.generated.push({ prayer: p, jama: toISO(jama), start: toISO(start), end: toISO(end), overlap, visible: [] });
  }

  for (const g of out.generated) {
    for (let i = 0; i < owner.length; ) {
      if (owner[i] !== g.prayer) { i++; continue; }
      let j = i;
      while (j < owner.length && owner[j] === g.prayer) j++;
      g.visible.push({ start: toISO(ws + i), end: toISO(ws + j) });
      i = j;
    }
  }
  return out;
}

/** One engine block per visible segment, so generated blocks never overlap an explicit one. */
export function prayerEngineBlocks(generated: PrayerBlock[]): EngineBlock[] {
  return generated.flatMap((g) => g.visible.map((v): EngineBlock => ({
    routineId: null, eventId: null, title: PRAYER_BLOCK_TITLES[g.prayer], kind: 'prayer',
    start: v.start, end: v.end, placeId: null, companionGoalId: null, marginMin: null,
    source: 'generated', prayer: g.prayer,
  })));
}
