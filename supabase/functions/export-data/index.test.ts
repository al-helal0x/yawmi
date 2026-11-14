// اختبارات Deno: deno test supabase/functions/export-data
import assert from 'node:assert/strict';
import { createHandler, EXPORT_TABLES, type ExportStore } from './handler.ts';

const USER = 'aaaaaaaa-0000-0000-0000-00000000000a';
const OTHER = 'bbbbbbbb-0000-0000-0000-00000000000b';

function setup(rows: Record<string, Record<string, unknown>[]>, opts: { fail?: boolean; authed?: boolean } = {}) {
  const seen: string[] = [];
  const store: ExportStore = {
    fetchAll(userId, table) {
      seen.push(`${userId}:${table}`);
      if (opts.fail) return Promise.reject(new Error('db'));
      return Promise.resolve((rows[table] ?? []).filter((r) => r.user_id === userId));
    },
  };
  const handler = createHandler({
    authenticate: () => Promise.resolve(opts.authed === false ? new Response('{}', { status: 401 }) : { userId: USER, ctx: null }),
    storeFor: () => store,
    now: () => new Date('2026-11-14T10:00:00Z'),
  });
  return { handler, seen };
}
const get = () => new Request('http://x/export-data', { method: 'GET', headers: { authorization: 'Bearer t' } });

Deno.test('الجداول المصدَّرة هي الـ11 بأسمائها الحرفية', () => {
  assert.deepEqual([...EXPORT_TABLES],
    ['user_settings', 'places', 'goals', 'routines', 'events', 'trips', 'sleep_logs', 'activities', 'journal_entries', 'ideas', 'prayer_cache']);
});

Deno.test('الشكل: exported_at + tables بكل الجداول حتى الفارغة', async () => {
  const { handler } = setup({});
  const res = await handler(get());
  assert.equal(res.status, 200);
  const j = await res.json();
  assert.deepEqual(Object.keys(j), ['exported_at', 'tables']);
  assert.equal(j.exported_at, '2026-11-14T10:00:00.000Z');
  assert.deepEqual(Object.keys(j.tables), [...EXPORT_TABLES]);
  for (const t of EXPORT_TABLES) assert.deepEqual(j.tables[t], []);
  assert.match(res.headers.get('content-disposition') ?? '', /yawmi-export-2026-11-14\.json/);
});

Deno.test('يتضمن المحذوف ناعماً ولا يخلط بيانات مستخدم آخر', async () => {
  const { handler, seen } = setup({
    goals: [
      { id: 'g1', user_id: USER, title: 'نشط', deleted_at: null },
      { id: 'g2', user_id: USER, title: 'محذوف', deleted_at: '2026-11-01T00:00:00Z' },
      { id: 'g3', user_id: OTHER, title: 'لآخر', deleted_at: null },
    ],
  });
  const j = await (await handler(get())).json();
  assert.deepEqual(j.tables.goals.map((g: { id: string }) => g.id), ['g1', 'g2']);
  assert.ok(seen.every((s) => s.startsWith(USER)), 'كل القراءات باسم المستخدم الحالي');
  assert.equal(seen.length, 11);
});

Deno.test('يحذف العمود المولَّد search من ideas فقط', async () => {
  const { handler } = setup({
    ideas: [{ id: 'i1', user_id: USER, title: 'فكرة', search: "'فكرة':1", tags: ['a'] }],
    goals: [{ id: 'g1', user_id: USER, title: 'x', search: 'يبقى هنا لأنه ليس ideas' }],
  });
  const j = await (await handler(get())).json();
  assert.ok(!('search' in j.tables.ideas[0]));
  assert.deepEqual(j.tables.ideas[0].tags, ['a']);
  assert.ok('search' in j.tables.goals[0]);
});

Deno.test('401 بلا مصادقة، 405 لغير GET/POST، 500 عند فشل القاعدة، OPTIONS', async () => {
  assert.equal((await setup({}, { authed: false }).handler(get())).status, 401);
  assert.equal((await setup({}).handler(new Request('http://x/', { method: 'PUT' }))).status, 405);
  assert.equal((await setup({}, { fail: true }).handler(get())).status, 500);
  assert.equal((await setup({}).handler(new Request('http://x/', { method: 'OPTIONS' }))).status, 200);
});
