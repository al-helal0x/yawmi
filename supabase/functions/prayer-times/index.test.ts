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

// ── الجولة هـ: كل خطأ JSON واضح، والسجلات بلا إحداثيات ولا بريد ولا رموز ──

/** يلتقط كل ما يُكتب في console أثناء التنفيذ. */
async function captureLogs(run: () => Promise<void>): Promise<string> {
  const lines: string[] = [];
  const original = { log: console.log, info: console.info, warn: console.warn, error: console.error };
  const push = (...args: unknown[]) => { lines.push(Deno.inspect(args)); };
  console.log = console.info = console.warn = console.error = push;
  try {
    await run();
  } finally {
    Object.assign(console, original);
  }
  return lines.join('\n');
}

async function assertJsonError(res: Response, status: number, code: string) {
  assert.equal(res.status, status);
  assert.match(res.headers.get('content-type') ?? '', /^application\/json/);
  assert.ok(res.headers.get('access-control-allow-origin'));
  const body = await res.json();
  assert.deepEqual(Object.keys(body), ['error', 'message']);
  assert.equal(body.error, code);
  assert.ok(body.message.length > 0 && body.message.length < 120);
  assert.doesNotMatch(body.message, /فشل|تأخر|ضاع/);
}

const SECRET_EMAIL = 'owner@example.com';
const SECRET_JWT = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ4In0.c2lnbmF0dXJl';
const LEAKY = `31.95 35.93 ${SECRET_EMAIL} ${SECRET_JWT}`;

function assertClean(logs: string) {
  for (const secret of ['31.95', '35.93', SECRET_EMAIL, 'eyJ', USER, 'latitude']) {
    assert.ok(!logs.includes(secret), `السجل يحوي: ${secret}`);
  }
}

Deno.test('401 من المصادقة الحقيقية: JSON بلا ترويسة وبرمز غير صالح', async () => {
  const { authenticate } = await import('../_shared/auth.ts');
  const makeClient = (() => ({
    auth: { getUser: () => Promise.resolve({ data: { user: null }, error: new Error('bad jwt') }) },
  })) as unknown as NonNullable<Parameters<typeof authenticate>[1]>['makeClient'];
  const handler = createHandler({
    authenticate: (req) => authenticate(req, { getEnv: () => 'x', makeClient }),
    storeFor: () => memoryStore(),
  });
  await assertJsonError(await handler(post(AMMAN, {})), 401, 'unauthorized');
  await assertJsonError(await handler(post(AMMAN, { authorization: `Bearer ${SECRET_JWT}` })), 401, 'unauthorized');
});

Deno.test('خطأ غير متوقع في المصادقة يبقى JSON (500) وسجله بلا تفاصيل', async () => {
  const handler = createHandler({
    authenticate: () => Promise.reject(new Error(LEAKY)),
    storeFor: () => memoryStore(),
  });
  const logs = await captureLogs(async () => {
    await assertJsonError(await handler(post(AMMAN)), 500, 'internal');
  });
  assert.match(logs, /prayer-times: unexpected status=500/);
  assertClean(logs);
});

Deno.test('502 بأنواعه: JSON، والسجل يذكر النتيجة والرمز دون رابط المصدر', async () => {
  const cases: [string, typeof fetch][] = [
    ['upstream_error', (input) => Promise.reject(new TypeError(`error sending request for url (${String(input)}) ${LEAKY}`))],
    ['upstream_error', () => Promise.resolve(new Response(LEAKY, { status: 429 }))],
    ['upstream_invalid', () => Promise.resolve(new Response(JSON.stringify({ data: {} }), { status: 200 }))],
    ['upstream_error', () => Promise.resolve(new Response(LEAKY, { status: 200 }))],
  ];
  for (const [code, fetchFn] of cases) {
    const { handler } = setup({ fetchFn });
    const logs = await captureLogs(async () => {
      await assertJsonError(await handler(post(AMMAN)), 502, code);
    });
    assert.match(logs, new RegExp(`prayer-times: ${code}.*status=502`));
    assertClean(logs);
  }
});

Deno.test('أخطاء القاعدة: السجل يحمل رمز الخطأ فقط (مثل 42501)', async () => {
  const dbError = { code: '42501', message: LEAKY, details: `Failing row contains (${LEAKY})` };
  const store = memoryStore();
  store.findCached = () => Promise.reject(dbError);
  store.save = () => Promise.reject(dbError);
  const handler = createHandler({
    authenticate: () => Promise.resolve({ userId: USER, ctx: null }),
    storeFor: () => store,
    fetchFn: () => Promise.resolve(new Response(JSON.stringify(ALADHAN_OK), { status: 200 })),
  });
  const logs = await captureLogs(async () => {
    await assertJsonError(await handler(post(AMMAN)), 500, 'internal');
  });
  assert.match(logs, /cache_lookup_failed code=42501/);
  assert.match(logs, /save_failed status=500 code=42501/);
  assertClean(logs);
});

Deno.test('رمز خطأ لا يشبه SQLSTATE ولا PGRST لا يُسجَّل', async () => {
  const { errorCode } = await import('../_shared/log.ts');
  assert.equal(errorCode({ code: '42703' }), '42703');
  assert.equal(errorCode({ code: 'PGRST204' }), 'PGRST204');
  assert.equal(errorCode({ code: SECRET_EMAIL }), null);
  assert.equal(errorCode({ code: '31.95' }), null);
  assert.equal(errorCode(new Error(LEAKY)), null);
  assert.equal(errorCode(null), null);
});
