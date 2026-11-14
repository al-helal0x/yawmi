// اختبارات Deno: deno test supabase/functions/prayer-times
import assert from 'node:assert/strict';
import {
  aladhanUrl, createHandler, normalizeTime, parseAladhan,
  type PrayerInput, type PrayerRow, type PrayerStore,
} from './handler.ts';

const USER = 'aaaaaaaa-0000-0000-0000-00000000000a';

const ALADHAN_OK = {
  code: 200,
  status: 'OK',
  data: {
    timings: {
      Fajr: '05:10 (EET)', Sunrise: '06:30 (EET)', Dhuhr: '11:40 (EET)',
      Asr: '14:30 (EET)', Sunset: '16:55 (EET)', Maghrib: '16:55 (EET)', Isha: '18:20 (EET)',
    },
  },
};

/** مخزن بالذاكرة يحاكي فريد (user_id, date, method). */
function memoryStore(): PrayerStore & { rows: PrayerRow[]; saves: number } {
  const rows: PrayerRow[] = [];
  const store = {
    rows,
    saves: 0,
    findCached(userId: string, date: string, method: number): Promise<PrayerRow | null> {
      return Promise.resolve(rows.find((r) => r.user_id === userId && r.date === date && r.method === method && !r.deleted_at) ?? null);
    },
    save(userId: string, input: PrayerInput): Promise<PrayerRow> {
      store.saves++;
      const now = new Date().toISOString();
      const i = rows.findIndex((r) => r.user_id === userId && r.date === input.date && r.method === input.method);
      const row: PrayerRow = {
        id: i >= 0 ? rows[i].id : crypto.randomUUID(),
        user_id: userId, created_at: i >= 0 ? rows[i].created_at : now, updated_at: now, deleted_at: null,
        ...input,
      };
      if (i >= 0) rows[i] = row; else rows.push(row);
      return Promise.resolve(row);
    },
  };
  return store;
}

function setup(opts: { fetchFn?: typeof fetch; timeoutMs?: number; authed?: boolean } = {}) {
  const store = memoryStore();
  const calls: string[] = [];
  const fetchFn: typeof fetch = opts.fetchFn ?? ((input: string | URL | Request) => {
    calls.push(String(input));
    return Promise.resolve(new Response(JSON.stringify(ALADHAN_OK), { status: 200 }));
  });
  const wrapped: typeof fetch = (input, init) => { if (opts.fetchFn) calls.push(String(input)); return fetchFn(input, init); };
  const handler = createHandler({
    authenticate: (req) => Promise.resolve(
      opts.authed === false || !req.headers.get('authorization')
        ? new Response(JSON.stringify({ error: 'unauthorized' }), { status: 401 })
        : { userId: USER, ctx: null }),
    storeFor: () => store,
    fetchFn: wrapped,
    timeoutMs: opts.timeoutMs,
  });
  return { handler, store, calls };
}

function post(body: unknown, headers: Record<string, string> = { authorization: 'Bearer t' }): Request {
  return new Request('http://localhost/prayer-times', {
    method: 'POST', headers: { 'content-type': 'application/json', ...headers },
    body: typeof body === 'string' ? body : JSON.stringify(body),
  });
}

const AMMAN = { date: '2026-11-15', latitude: 31.95, longitude: 35.93, method: 3 };

Deno.test('normalizeTime ينزع اللاحقة ويضبط الصيغة', () => {
  assert.equal(normalizeTime('05:10 (EET)'), '05:10');
  assert.equal(normalizeTime('5:07'), '05:07');
  assert.equal(normalizeTime('24:00'), '00:00');
  assert.equal(normalizeTime('25:00'), null);
  assert.equal(normalizeTime('abc'), null);
  assert.equal(normalizeTime(undefined), null);
});

Deno.test('parseAladhan يستخرج الأوقات الستة (ويتجاهل Sunset)', () => {
  assert.deepEqual(parseAladhan(ALADHAN_OK), {
    fajr: '05:10', sunrise: '06:30', dhuhr: '11:40', asr: '14:30', maghrib: '16:55', isha: '18:20',
  });
  assert.equal(parseAladhan({ data: { timings: { Fajr: '05:10' } } }), null);
  assert.equal(parseAladhan(null), null);
});

Deno.test('aladhanUrl بصيغة DD-MM-YYYY والمعاملات الصحيحة', () => {
  assert.equal(aladhanUrl('2026-11-15', 31.95, 35.93, 3),
    'https://api.aladhan.com/v1/timings/15-11-2026?latitude=31.95&longitude=35.93&method=3');
});

Deno.test('الطلب الأول يجلب من Aladhan ويحفظ ويعيد الصف كاملاً', async () => {
  const { handler, store, calls } = setup();
  const res = await handler(post(AMMAN));
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('x-cache'), 'miss');
  const row = await res.json();
  assert.equal(calls.length, 1);
  assert.equal(row.date, '2026-11-15');
  assert.equal(row.method, 3);
  assert.equal(row.user_id, USER);
  assert.deepEqual([row.fajr, row.sunrise, row.dhuhr, row.asr, row.maghrib, row.isha],
    ['05:10', '06:30', '11:40', '14:30', '16:55', '18:20']);
  for (const k of ['id', 'latitude', 'longitude', 'created_at', 'updated_at']) assert.ok(k in row, `الحقل ${k} غائب`);
  assert.equal(store.rows.length, 1);
});

Deno.test('الطلب الثاني لنفس (التاريخ، الطريقة) من الكاش دون استدعاء خارجي', async () => {
  const { handler, calls, store } = setup();
  await handler(post(AMMAN));
  const second = await handler(post(AMMAN));
  assert.equal(second.status, 200);
  assert.equal(second.headers.get('x-cache'), 'hit');
  assert.equal(calls.length, 1, 'يجب ألا يُستدعى Aladhan ثانية');
  assert.equal(store.saves, 1);
});

Deno.test('إحداثيات قريبة (< 0.05°) تُخدم من الكاش', async () => {
  const { handler, calls } = setup();
  await handler(post(AMMAN));
  const res = await handler(post({ ...AMMAN, latitude: 31.99, longitude: 35.90 }));
  assert.equal(res.headers.get('x-cache'), 'hit');
  assert.equal(calls.length, 1);
});

Deno.test('إحداثيات بعيدة (>= 0.05°) تجلب من جديد وتحدّث نفس الصف', async () => {
  const { handler, calls, store } = setup();
  await handler(post(AMMAN));
  const res = await handler(post({ ...AMMAN, latitude: 32.10 }));
  assert.equal(res.headers.get('x-cache'), 'miss');
  assert.equal(calls.length, 2);
  assert.equal(store.rows.length, 1, 'فريد على (user_id,date,method)');
  assert.equal(store.rows[0].latitude, 32.10);
});

Deno.test('طريقة أو تاريخ مختلف => جلب جديد', async () => {
  const { handler, calls } = setup();
  await handler(post(AMMAN));
  await handler(post({ ...AMMAN, method: 4 }));
  await handler(post({ ...AMMAN, date: '2026-11-16' }));
  assert.equal(calls.length, 3);
});

Deno.test('400 عند معاملات ناقصة أو غير صالحة', async () => {
  const { handler, calls } = setup();
  const bad: unknown[] = [
    {},
    { date: '2026-11-15', latitude: 1, longitude: 1 },                     // method ناقصة
    { ...AMMAN, date: '15-11-2026' },                                        // صيغة تاريخ خاطئة
    { ...AMMAN, date: '2026-02-30' },                                        // تاريخ غير موجود
    { ...AMMAN, latitude: 91 },
    { ...AMMAN, longitude: -181 },
    { ...AMMAN, latitude: '31.95' },                                         // نص بدل رقم
    { ...AMMAN, method: 3.5 },
    { ...AMMAN, method: -1 },
    [1, 2, 3],
    'not json {',
  ];
  for (const body of bad) {
    const res = await handler(post(body));
    assert.equal(res.status, 400, `كان متوقعاً 400 للجسم ${JSON.stringify(body)}`);
    const j = await res.json();
    assert.equal(j.error, 'bad_request');
    assert.ok(typeof j.message === 'string' && j.message.length > 0);
  }
  assert.equal(calls.length, 0, 'لا استدعاء خارجي عند الخطأ');
});

Deno.test('401 بدون JWT و 405 لغير POST و OPTIONS يعمل', async () => {
  const { handler } = setup();
  assert.equal((await handler(post(AMMAN, {}))).status, 401);
  assert.equal((await handler(new Request('http://x/', { method: 'GET', headers: { authorization: 'Bearer t' } }))).status, 405);
  const opt = await handler(new Request('http://x/', { method: 'OPTIONS' }));
  assert.equal(opt.status, 200);
  assert.ok(opt.headers.get('access-control-allow-origin'));
});

Deno.test('502 عند فشل المصدر (HTTP خطأ)', async () => {
  const { handler, store } = setup({ fetchFn: () => Promise.resolve(new Response('boom', { status: 500 })) });
  const res = await handler(post(AMMAN));
  assert.equal(res.status, 502);
  assert.equal((await res.json()).error, 'upstream_error');
  assert.equal(store.rows.length, 0, 'لا يُحفظ شيء عند الفشل');
});

Deno.test('502 عند انقطاع الاتصال', async () => {
  const { handler } = setup({ fetchFn: () => Promise.reject(new TypeError('network down')) });
  const res = await handler(post(AMMAN));
  assert.equal(res.status, 502);
  assert.equal((await res.json()).error, 'upstream_error');
});

Deno.test('502 عند استجابة غير متوقعة من المصدر', async () => {
  const { handler } = setup({ fetchFn: () => Promise.resolve(new Response(JSON.stringify({ code: 200, data: {} }), { status: 200 })) });
  const res = await handler(post(AMMAN));
  assert.equal(res.status, 502);
  assert.equal((await res.json()).error, 'upstream_invalid');
});

Deno.test('502 عند انتهاء المهلة (يُلغى الطلب عبر AbortSignal)', async () => {
  let aborted = false;
  const hanging: typeof fetch = (_input, init) => new Promise((_resolve, reject) => {
    init?.signal?.addEventListener('abort', () => { aborted = true; reject(new DOMException('aborted', 'AbortError')); });
  });
  const { handler } = setup({ fetchFn: hanging, timeoutMs: 30 });
  const res = await handler(post(AMMAN));
  assert.equal(res.status, 502);
  assert.equal((await res.json()).error, 'upstream_timeout');
  assert.ok(aborted);
});

Deno.test('المهلة الافتراضية 8 ثوانٍ', async () => {
  const { UPSTREAM_TIMEOUT_MS } = await import('./handler.ts');
  assert.equal(UPSTREAM_TIMEOUT_MS, 8000);
});

Deno.test('فشل قراءة الكاش لا يمنع الجلب من المصدر', async () => {
  const store = memoryStore();
  store.findCached = () => Promise.reject(new Error('db down'));
  const handler = createHandler({
    authenticate: () => Promise.resolve({ userId: USER, ctx: null }),
    storeFor: () => store,
    fetchFn: () => Promise.resolve(new Response(JSON.stringify(ALADHAN_OK), { status: 200 })),
  });
  assert.equal((await handler(post(AMMAN))).status, 200);
});

Deno.test('فشل الحفظ => 500', async () => {
  const store = memoryStore();
  store.save = () => Promise.reject(new Error('rls'));
  const handler = createHandler({
    authenticate: () => Promise.resolve({ userId: USER, ctx: null }),
    storeFor: () => store,
    fetchFn: () => Promise.resolve(new Response(JSON.stringify(ALADHAN_OK), { status: 200 })),
  });
  assert.equal((await handler(post(AMMAN))).status, 500);
});
