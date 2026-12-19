// اختبارات Deno: deno test supabase/functions/_shared
// تغطي قراءة مفتاح API: المفتاح القديم SUPABASE_ANON_KEY (الحالة الحالية) والقاموس الجديد SUPABASE_PUBLISHABLE_KEYS.
import assert from 'node:assert/strict';
import { authenticate } from './auth.ts';
import { resolveApiKey } from './keys.ts';

const env = (vars: Record<string, string | undefined>) => (name: string) => vars[name];
const PUB = 'sb_publishable_AAAA';
const LEGACY = 'eyJlZ2FjeQ.legacy.jwt';
const URL_ = 'https://abc.supabase.co';

// ───────────── resolveApiKey ─────────────
Deno.test('المفتاح القديم وحده: يُستعمل كما هو (الحالة الحالية)', () => {
  assert.equal(resolveApiKey(env({ SUPABASE_ANON_KEY: LEGACY })), LEGACY);
});

Deno.test('المفتاح الجديد وحده: يُقرأ "default" من القاموس', () => {
  assert.equal(resolveApiKey(env({ SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: PUB }) })), PUB);
});

Deno.test('الاثنان معاً: المفتاح القديم يغلب (لا تغيير في السلوك الحالي)', () => {
  assert.equal(
    resolveApiKey(env({ SUPABASE_ANON_KEY: LEGACY, SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: PUB }) })),
    LEGACY,
  );
});

Deno.test('القديم فارغ "" والجديد موجود: يُستعمل الجديد', () => {
  assert.equal(resolveApiKey(env({ SUPABASE_ANON_KEY: '', SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: PUB }) })), PUB);
});

Deno.test('قاموس بلا "default": أول قيمة نصية غير فارغة', () => {
  assert.equal(resolveApiKey(env({ SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ web: '', mobile: 'sb_publishable_M', other: 'sb_publishable_O' }) })), 'sb_publishable_M');
});

Deno.test('"default" يُفضَّل على غيره', () => {
  assert.equal(resolveApiKey(env({ SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ web: 'sb_publishable_W', default: PUB }) })), PUB);
});

Deno.test('مفتاح مفرد غير مغلَّف بـ JSON (احتياط): يُقبل إن بدأ بـ sb_publishable_', () => {
  assert.equal(resolveApiKey(env({ SUPABASE_PUBLISHABLE_KEYS: PUB })), PUB);
  assert.equal(resolveApiKey(env({ SUPABASE_PUBLISHABLE_KEYS: JSON.stringify(PUB) })), PUB);
  assert.equal(resolveApiKey(env({ SUPABASE_PUBLISHABLE_KEYS: 'something-else' })), undefined);
});

Deno.test('غياب المفتاحين أو أشكال غير صالحة = غياب المفتاح (بلا استثناء)', () => {
  assert.equal(resolveApiKey(env({})), undefined);
  for (const raw of ['', '{', 'null', '[]', '["sb_publishable_X"]', '{}', '{"default":""}', '{"default":5}', '{"a":null,"b":false}', '42']) {
    assert.equal(resolveApiKey(env({ SUPABASE_PUBLISHABLE_KEYS: raw })), undefined, `raw=${raw}`);
  }
});

// ───────────── authenticate ─────────────
function fakeClient(userId: string | null) {
  const calls: { url: string; key: string; token?: string }[] = [];
  const makeClient = ((url: string, key: string) => {
    const call: { url: string; key: string; token?: string } = { url, key };
    calls.push(call);
    return {
      auth: {
        getUser: (token: string) => {
          call.token = token;
          return Promise.resolve(userId ? { data: { user: { id: userId } }, error: null } : { data: { user: null }, error: { message: 'bad' } });
        },
      },
    };
  }) as unknown as NonNullable<Parameters<typeof authenticate>[1]>['makeClient'];
  return { makeClient, calls };
}
const req = (auth?: string) => new Request('http://x/fn', { headers: auth ? { Authorization: auth } : {} });
async function body(r: Response) { return await r.json() as { error: string }; }

Deno.test('authenticate: بلا أي مفتاح → 500 server_misconfigured (كما كان)', async () => {
  const r = await authenticate(req('Bearer t'), { getEnv: env({ SUPABASE_URL: URL_ }) });
  assert.ok(r instanceof Response);
  assert.equal(r.status, 500);
  assert.equal((await body(r)).error, 'server_misconfigured');
});

Deno.test('authenticate: بلا SUPABASE_URL → 500 حتى مع وجود المفتاح', async () => {
  const r = await authenticate(req('Bearer t'), { getEnv: env({ SUPABASE_ANON_KEY: LEGACY }) });
  assert.ok(r instanceof Response);
  assert.equal(r.status, 500);
});

Deno.test('authenticate: المفتاح القديم وحده يعمل ويُنشأ العميل به', async () => {
  const { makeClient, calls } = fakeClient('user-1');
  const r = await authenticate(req('Bearer tok'), { getEnv: env({ SUPABASE_URL: URL_, SUPABASE_ANON_KEY: LEGACY }), makeClient });
  assert.ok(!(r instanceof Response));
  assert.equal(r.userId, 'user-1');
  assert.deepEqual(calls.map((c) => [c.url, c.key, c.token]), [[URL_, LEGACY, 'tok']]);
});

Deno.test('authenticate: المفتاح الجديد وحده يعمل (المشاريع الجديدة)', async () => {
  const { makeClient, calls } = fakeClient('user-2');
  const r = await authenticate(req('Bearer tok'), {
    getEnv: env({ SUPABASE_URL: URL_, SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: PUB }) }),
    makeClient,
  });
  assert.ok(!(r instanceof Response));
  assert.equal(r.userId, 'user-2');
  assert.deepEqual(calls.map((c) => [c.url, c.key]), [[URL_, PUB]]);
});

Deno.test('authenticate: الاثنان معاً → يُستعمل القديم', async () => {
  const { makeClient, calls } = fakeClient('user-3');
  await authenticate(req('Bearer tok'), {
    getEnv: env({ SUPABASE_URL: URL_, SUPABASE_ANON_KEY: LEGACY, SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: PUB }) }),
    makeClient,
  });
  assert.equal(calls[0].key, LEGACY);
});

Deno.test('authenticate: بلا ترويسة Authorization → 401 (بعد اجتياز فحص الضبط بالمفتاح الجديد)', async () => {
  const { makeClient, calls } = fakeClient('u');
  const r = await authenticate(req(), { getEnv: env({ SUPABASE_URL: URL_, SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: PUB }) }), makeClient });
  assert.ok(r instanceof Response);
  assert.equal(r.status, 401);
  assert.equal(calls.length, 0, 'لا يُنشأ عميل قبل وجود الرمز');
});

Deno.test('authenticate: ترويسة غير Bearer → 401', async () => {
  const r = await authenticate(req('Basic abc'), { getEnv: env({ SUPABASE_URL: URL_, SUPABASE_ANON_KEY: LEGACY }) });
  assert.ok(r instanceof Response);
  assert.equal(r.status, 401);
});

Deno.test('authenticate: رمز غير صالح → 401 بالمفتاحين', async () => {
  const variants: Record<string, string>[] = [{ SUPABASE_ANON_KEY: LEGACY }, { SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: PUB }) }];
  for (const vars of variants) {
    const { makeClient } = fakeClient(null);
    const r = await authenticate(req('Bearer bad'), { getEnv: env({ SUPABASE_URL: URL_, ...vars }), makeClient });
    assert.ok(r instanceof Response);
    assert.equal(r.status, 401);
    assert.equal((await body(r)).error, 'unauthorized');
  }
});

Deno.test('authenticate: بلا حقن (الاستدعاء الإنتاجي authenticate(req)) لا يتغير شكل التوقيع', () => {
  // index.ts يمرّر authenticate إلى createHandler كـ Authenticator ذي معامل واحد؛ المعامل الثاني اختياري.
  const asAuthenticator: (r: Request) => Promise<unknown> = authenticate;
  assert.equal(typeof asAuthenticator, 'function');
});
