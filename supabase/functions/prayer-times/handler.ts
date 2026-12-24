// prayer-times: منطق الدالة (نقي، بلا Supabase) كي يُختبر بمحاكاة Aladhan والمخزن.
// العقد: contracts/edge_functions.md
import { errorResponse, json, preflight, type Authenticator } from '../_shared/http.ts';
import { logFailure } from '../_shared/log.ts';

export const PRAYER_KEYS = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'] as const;
export type PrayerKey = (typeof PRAYER_KEYS)[number];

export interface PrayerTimes extends Record<PrayerKey, string> {}

/** صف prayer_cache كما يُعاد للعميل (PrayerDay). */
export interface PrayerRow extends PrayerTimes {
  id: string;
  user_id: string;
  date: string;
  latitude: number;
  longitude: number;
  method: number;
  created_at: string;
  updated_at: string;
  deleted_at: string | null;
}

export interface PrayerInput extends PrayerTimes {
  date: string;
  latitude: number;
  longitude: number;
  method: number;
}

export interface PrayerStore {
  /** الصف المخزَّن للمستخدم لنفس (التاريخ، الطريقة) وغير المحذوف، أو null. */
  findCached(userId: string, date: string, method: number): Promise<PrayerRow | null>;
  /** upsert على (user_id, date, method) ويعيد الصف كاملاً. */
  save(userId: string, input: PrayerInput): Promise<PrayerRow>;
}

export interface PrayerDeps<C> {
  authenticate: Authenticator<C>;
  storeFor: (ctx: C) => PrayerStore;
  fetchFn?: typeof fetch;
  /** مهلة الاتصال بـ Aladhan (الافتراضي 8000 مللي ثانية). */
  timeoutMs?: number;
}

export const CACHE_RADIUS_DEG = 0.05;
export const UPSTREAM_TIMEOUT_MS = 8000;

function isRealDate(s: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  const d = new Date(`${s}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === s;
}

export interface ParsedBody {
  date: string;
  latitude: number;
  longitude: number;
  method: number;
}

/** يتحقق من الجسم؛ يعيد الجسم أو رسالة خطأ بالعربية. */
export function parseBody(raw: unknown): ParsedBody | string {
  if (typeof raw !== 'object' || raw === null || Array.isArray(raw)) {
    return 'الجسم يجب أن يكون كائن JSON';
  }
  const b = raw as Record<string, unknown>;
  const missing = ['date', 'latitude', 'longitude', 'method'].filter((k) => b[k] === undefined || b[k] === null);
  if (missing.length) return `معاملات ناقصة: ${missing.join(', ')}`;

  if (typeof b.date !== 'string' || !isRealDate(b.date)) return 'date يجب أن يكون بصيغة YYYY-MM-DD وتاريخاً صحيحاً';
  const { latitude, longitude, method } = b;
  if (typeof latitude !== 'number' || !Number.isFinite(latitude) || latitude < -90 || latitude > 90) {
    return 'latitude يجب أن يكون رقماً بين -90 و 90';
  }
  if (typeof longitude !== 'number' || !Number.isFinite(longitude) || longitude < -180 || longitude > 180) {
    return 'longitude يجب أن يكون رقماً بين -180 و 180';
  }
  if (typeof method !== 'number' || !Number.isInteger(method) || method < 0 || method > 99) {
    return 'method يجب أن يكون عدداً صحيحاً بين 0 و 99';
  }
  return { date: b.date, latitude, longitude, method };
}

/** "05:10 (EET)" → "05:10". يعيد null إن لم يوجد وقت صالح. */
export function normalizeTime(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const m = value.match(/(\d{1,2}):(\d{2})/);
  if (!m) return null;
  const hour = Number(m[1]);
  const minute = Number(m[2]);
  if (hour > 24 || minute > 59 || (hour === 24 && minute !== 0)) return null;
  return `${String(hour % 24).padStart(2, '0')}:${m[2]}`;
}

/** يحوّل استجابة Aladhan إلى الأوقات الستة، أو null إن كان الشكل غير متوقع. */
export function parseAladhan(payload: unknown): PrayerTimes | null {
  const timings = (payload as { data?: { timings?: Record<string, unknown> } } | null)?.data?.timings;
  if (!timings || typeof timings !== 'object') return null;
  const out: Partial<PrayerTimes> = {};
  for (const key of PRAYER_KEYS) {
    const capitalized = key.charAt(0).toUpperCase() + key.slice(1);
    const t = normalizeTime(timings[capitalized]);
    if (!t) return null;
    out[key] = t;
  }
  return out as PrayerTimes;
}

export function aladhanUrl(date: string, latitude: number, longitude: number, method: number): string {
  const [y, m, d] = date.split('-');
  return `https://api.aladhan.com/v1/timings/${d}-${m}-${y}?latitude=${latitude}&longitude=${longitude}&method=${method}`;
}

export function isNear(a: PrayerRow, latitude: number, longitude: number): boolean {
  return Math.abs(a.latitude - latitude) < CACHE_RADIUS_DEG && Math.abs(a.longitude - longitude) < CACHE_RADIUS_DEG;
}

export function createHandler<C>(deps: PrayerDeps<C>): (req: Request) => Promise<Response> {
  const fetchFn = deps.fetchFn ?? fetch;
  const timeoutMs = deps.timeoutMs ?? UPSTREAM_TIMEOUT_MS;

  const handle = async (req: Request): Promise<Response> => {
    const pre = preflight(req);
    if (pre) return pre;
    if (req.method !== 'POST') return errorResponse(405, 'method_not_allowed', 'استخدم POST');

    const auth = await deps.authenticate(req);
    if (auth instanceof Response) return auth;

    let raw: unknown;
    try {
      raw = await req.json();
    } catch {
      return errorResponse(400, 'bad_request', 'الجسم ليس JSON صالحاً');
    }
    const parsed = parseBody(raw);
    if (typeof parsed === 'string') return errorResponse(400, 'bad_request', parsed);
    const { date, latitude, longitude, method } = parsed;

    const store = deps.storeFor(auth.ctx);

    // 1) الكاش: نفس (المستخدم، التاريخ، الطريقة) بإحداثيات قريبة (< 0.05°)
    try {
      const cached = await store.findCached(auth.userId, date, method);
      if (cached && isNear(cached, latitude, longitude)) {
        return json(cached, 200, { 'x-cache': 'hit' });
      }
    } catch (e) {
      logFailure('prayer-times', 'cache_lookup_failed', null, e);
      // فشل الكاش لا يمنع الجلب من المصدر
    }

    // 2) المصدر: Aladhan بمهلة 8 ثوانٍ
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    let times: PrayerTimes | null;
    try {
      const res = await fetchFn(aladhanUrl(date, latitude, longitude, method), { signal: controller.signal });
      if (!res.ok) {
        logFailure('prayer-times', `upstream_error upstream_status=${res.status}`, 502);
        return errorResponse(502, 'upstream_error', `تعذّر جلب المواقيت من المصدر (HTTP ${res.status})`);
      }
      times = parseAladhan(await res.json());
    } catch (e) {
      const timedOut = controller.signal.aborted;
      logFailure('prayer-times', timedOut ? 'upstream_timeout' : 'upstream_error', 502);
      return errorResponse(502, timedOut ? 'upstream_timeout' : 'upstream_error',
        timedOut ? 'انتهت مهلة مصدر المواقيت' : 'تعذّر الاتصال بمصدر المواقيت');
    } finally {
      clearTimeout(timer);
    }
    if (!times) {
      logFailure('prayer-times', 'upstream_invalid', 502);
      return errorResponse(502, 'upstream_invalid', 'استجابة غير متوقعة من مصدر المواقيت');
    }

    // 3) الحفظ ثم الإعادة
    try {
      const row = await store.save(auth.userId, { date, latitude, longitude, method, ...times });
      return json(row, 200, { 'x-cache': 'miss' });
    } catch (e) {
      logFailure('prayer-times', 'save_failed', 500, e);
      return errorResponse(500, 'internal', 'تعذّر حفظ المواقيت');
    }
  };

  // أي خطأ غير متوقع (مثلاً أثناء التحقق من الدخول) يبقى رداً بصيغة JSON، لا صفحة نصية من المنصة.
  return async (req: Request): Promise<Response> => {
    try {
      return await handle(req);
    } catch (e) {
      logFailure('prayer-times', 'unexpected', 500, e);
      return errorResponse(500, 'internal', 'تعذّر إكمال الطلب');
    }
  };
}
