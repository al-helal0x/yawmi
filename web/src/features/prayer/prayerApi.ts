// OWNER: Member 2 — prayer-times fetching (pure-ish, injectable for tests).
//   1) in-memory cache  2) Edge Function `prayer-times` (signed-in)  3) Demo only: Aladhan directly (there is no server in Demo).
// Round E, contract phase4_field.md §7: a failure of the function NEVER makes the app call Aladhan (it would send the coordinates to a third party).
// On failure: the `prayer_cache` row of the SAME date if there is one, otherwise an error (no prayer blocks for that date, nothing extrapolated).
import { supabase } from '@/shared/lib/supabase';
import { isDemo } from '@/shared/lib/env';
import type { PrayerDay } from '@/shared/types/entities';
import { PrayerNameValues, type PrayerName } from '@/shared/types/enums';

export interface PrayerQuery { dateISO: string; latitude: number; longitude: number; method: number }
export type Timings = Record<PrayerName, string>;

const cache = new Map<string, PrayerDay>();
export const clearPrayerCache = () => cache.clear();
/** 2 decimals ≈ 1 km: close locations share an entry (the server uses < 0.05°). */
export const prayerCacheKey = (q: PrayerQuery) => `${q.dateISO}|${q.latitude.toFixed(2)}|${q.longitude.toFixed(2)}|${q.method}`;

/** '05:10 (EET)' | '5:10' | '05:10:00' → '05:10'; anything else → null. */
export function normalizeHHMM(v: unknown): string | null {
  if (typeof v !== 'string') return null;
  const m = v.match(/^\s*(\d{1,2}):(\d{2})/);
  if (!m) return null;
  const h = Number(m[1]), mi = Number(m[2]);
  if (h > 23 || mi > 59) return null;
  return `${String(h).padStart(2, '0')}:${m[2]}`;
}

function pick(src: Record<string, unknown>, keys: Record<PrayerName, string>): Timings | null {
  const out = {} as Timings;
  for (const n of PrayerNameValues) {
    const t = normalizeHHMM(src[keys[n]]);
    if (!t) return null;
    out[n] = t;
  }
  return out;
}

const ALADHAN_KEYS: Record<PrayerName, string> = { fajr: 'Fajr', sunrise: 'Sunrise', dhuhr: 'Dhuhr', asr: 'Asr', maghrib: 'Maghrib', isha: 'Isha' };
const ROW_KEYS: Record<PrayerName, string> = { fajr: 'fajr', sunrise: 'sunrise', dhuhr: 'dhuhr', asr: 'asr', maghrib: 'maghrib', isha: 'isha' };

/** Aladhan response → timings (suffixes such as « (EET)» are stripped). */
export function parseAladhanTimings(json: unknown): Timings | null {
  const timings = (json as { data?: { timings?: Record<string, unknown> } } | null)?.data?.timings;
  return timings ? pick(timings, ALADHAN_KEYS) : null;
}

/** Edge-function response (a prayer_cache row) → timings. */
export function parseEdgeRow(json: unknown): Timings | null {
  return json && typeof json === 'object' ? pick(json as Record<string, unknown>, ROW_KEYS) : null;
}

const ddmmyyyy = (iso: string) => iso.split('-').reverse().join('-');

function toRow(q: PrayerQuery, t: Timings, id?: string): PrayerDay {
  const now = new Date().toISOString();
  return {
    id: id ?? `local:${prayerCacheKey(q)}`, user_id: 'local', created_at: now, updated_at: now, deleted_at: null,
    date: q.dateISO, latitude: q.latitude, longitude: q.longitude, method: q.method, ...t,
  };
}

export interface PrayerDeps {
  fetchImpl?: typeof fetch;
  /** Calls the `prayer-times` Edge Function; return null/throw to fall back. Defaults to supabase when not in Demo. */
  invokeEdge?: ((body: { date: string; latitude: number; longitude: number; method: number }) => Promise<unknown>) | null;
  /** Reads the `prayer_cache` row of the same date (any location) after a function failure; null = none. Defaults to supabase when not in Demo. */
  readSameDay?: ((dateISO: string) => Promise<unknown>) | null;
}

const defaultInvoke: NonNullable<PrayerDeps['invokeEdge']> = async (body) => {
  const { data, error } = await supabase.functions.invoke('prayer-times', { body });
  if (error) throw error;
  return data;
};

const defaultReadSameDay: NonNullable<PrayerDeps['readSameDay']> = async (dateISO) => {
  const { data, error } = await supabase.from('prayer_cache').select('*').eq('date', dateISO).order('updated_at', { ascending: false }).limit(1);
  if (error) throw error;
  return data?.[0] ?? null;
};

export async function fetchAladhan(q: PrayerQuery, fetchImpl: typeof fetch = fetch): Promise<PrayerDay> {
  const url = `https://api.aladhan.com/v1/timings/${ddmmyyyy(q.dateISO)}?latitude=${q.latitude}&longitude=${q.longitude}&method=${q.method}`;
  const res = await fetchImpl(url);
  if (!res.ok) throw new Error(`aladhan ${res.status}`);
  const t = parseAladhanTimings(await res.json());
  if (!t) throw new Error('aladhan: unexpected response');
  return toRow(q, t);
}

export async function fetchPrayerDay(q: PrayerQuery, deps: PrayerDeps = {}): Promise<PrayerDay> {
  const key = prayerCacheKey(q);
  const hit = cache.get(key);
  if (hit) return hit;

  const invoke = deps.invokeEdge === undefined ? (isDemo ? null : defaultInvoke) : deps.invokeEdge;
  let row: PrayerDay | null = null;
  if (invoke) {
    try {
      const data = await invoke({ date: q.dateISO, latitude: q.latitude, longitude: q.longitude, method: q.method });
      const t = parseEdgeRow(data);
      if (t) row = toRow(q, t, typeof (data as { id?: unknown }).id === 'string' ? (data as { id: string }).id : undefined);
    } catch { /* handled below: same-day stored row or nothing */ }
  }
  if (invoke) {
    if (row) { cache.set(key, row); return row; }
    // The function failed: only the stored row of the same date may be used, and it is not memoised (the next call tries the function again).
    const read = deps.readSameDay === undefined ? defaultReadSameDay : deps.readSameDay;
    try {
      const stored = read ? await read(q.dateISO) : null;
      const t = parseEdgeRow(stored);
      if (t) return toRow(q, t, typeof (stored as { id?: unknown }).id === 'string' ? (stored as { id: string }).id : undefined);
    } catch { /* no stored row either */ }
    throw new Error('prayer-times unavailable');
  }
  row = await fetchAladhan(q, deps.fetchImpl);
  cache.set(key, row);
  return row;
}
