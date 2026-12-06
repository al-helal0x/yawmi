// اختبارات Deno: deno test supabase/functions/export-data
import assert from 'node:assert/strict';
import { BACKUP_FORMAT, BACKUP_VERSION, createHandler, EXPORT_TABLES, type ExportStore } from './handler.ts';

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

Deno.test('الشكل: format + version + exported_at + tables بكل الجداول حتى الفارغة', async () => {
  const { handler } = setup({});
  const res = await handler(get());
  assert.equal(res.status, 200);
  const j = await res.json();
  assert.deepEqual(Object.keys(j), ['format', 'version', 'exported_at', 'tables']);
  assert.equal(j.format, 'yawmi-backup');
  assert.equal(j.version, 2);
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

Deno.test('ثوابت النسخ الاحتياطي مطابقة للعقد (format=yawmi-backup, version=2)', () => {
  assert.equal(BACKUP_FORMAT, 'yawmi-backup');
  assert.equal(BACKUP_VERSION, 2);
});

Deno.test('الرد قابل للاستيراد: يمرّ على قواعد التحقق (format/version/tables المعروفة)', async () => {
  const { handler } = setup({ ideas: [{ id: 'i1', user_id: USER, title: 'x', remind_prayer: 'fajr', remind_offset_min: 0, remind_date: '2026-11-16' }] });
  const j = await (await handler(get())).json();
  assert.equal(j.format, 'yawmi-backup');
  assert.ok([1, 2].includes(j.version));
  assert.ok(Object.keys(j.tables).every((t) => (EXPORT_TABLES as readonly string[]).includes(t)));
  assert.equal(j.tables.ideas[0].remind_prayer, 'fajr', 'الحقول الجديدة تُصدَّر كما هي');
  assert.ok(Date.parse(j.exported_at) > 0);
});

Deno.test('المرحلة 3: الأعمدة الجديدة تُصدَّر كما هي في routines و events و user_settings', async () => {
  const routine = {
    id: 'r1', user_id: USER, title: 'الدوام الجامعي', day_of_week: 1,
    days_mask: 65, day_overrides: { '1': { end_time: '14:45' }, '5': { active: false } },
    from_place_id: 'p-home', to_place_id: 'p-uni', margin_min: 10, learn: false,
  };
  const legacy = { id: 'r2', user_id: USER, title: 'قديم', day_of_week: 6, days_mask: null, day_overrides: {},
    from_place_id: null, to_place_id: null, margin_min: null, learn: true };
  const event = {
    id: 'e1', user_id: USER, title: 'معهد', routine_id: 'r1', is_exception: true, status: 'done',
    actual_start_at: '2026-11-16T14:00:00+00:00', actual_end_at: '2026-11-16T15:50:00+00:00',
    from_place_id: 'p-uni', to_place_id: 'p-inst',
  };
  const settings = {
    id: 's1', user_id: USER, bedtime_prayer: 'isha', bedtime_offset_min: 90,
    wake_prayer: 'fajr', wake_offset_min: -10, trip_margin_min: 20,
  };
  const { handler } = setup({ routines: [routine, legacy], events: [event], user_settings: [settings] });
  const j = await (await handler(get())).json();
  // القيم تصل حرفياً (بما فيها كائن day_overrides والقيم null للصفوف القديمة)
  assert.deepEqual(j.tables.routines, [routine, legacy]);
  assert.deepEqual(j.tables.events, [event]);
  assert.deepEqual(j.tables.user_settings, [settings]);
  assert.deepEqual(j.tables.routines[0].day_overrides, { '1': { end_time: '14:45' }, '5': { active: false } });
  assert.equal(j.tables.routines[1].days_mask, null);
  assert.equal(j.format, 'yawmi-backup');
  assert.equal(j.version, 2, 'الإصدار لم يتغيّر: الأعمدة الجديدة اختيارية بافتراضياتها');
});

Deno.test('المرحلة 3ب: anchor_routine_id و anchor_side تُصدَّران كما هما (رحلتا الدوام)', async () => {
  const main = { id: 'r-uni', user_id: USER, title: 'الدوام الجامعي', kind: 'university', day_of_week: 1, days_mask: 65,
    day_overrides: { '1': { end_time: '14:45' } }, anchor_routine_id: null, anchor_side: null };
  const to = { id: 't-to', user_id: USER, title: 'رحلة: البيت ← الجامعة', kind: 'commute', day_of_week: 1, days_mask: 65,
    day_overrides: {}, duration_min: 120, from_place_id: 'p-home', to_place_id: 'p-uni',
    anchor_routine_id: 'r-uni', anchor_side: 'before' };
  const back = { id: 't-back', user_id: USER, title: 'رحلة: الجامعة ← البيت', kind: 'commute', day_of_week: 1, days_mask: 65,
    day_overrides: { '1': { active: false } }, duration_min: 120, from_place_id: 'p-uni', to_place_id: 'p-home',
    anchor_routine_id: 'r-uni', anchor_side: 'after' };
  const orphan = { id: 't-orphan', user_id: USER, title: 'يتيمة', day_of_week: 1, days_mask: null, day_overrides: {},
    anchor_routine_id: 'gone', anchor_side: 'before', deleted_at: '2026-11-20T10:00:00+00:00' };
  const { handler } = setup({ routines: [main, to, back, orphan] });
  const j = await (await handler(get())).json();
  assert.deepEqual(j.tables.routines, [main, to, back, orphan]);
  const [m, t, b, o] = j.tables.routines;
  assert.equal(m.anchor_routine_id, null, 'الروتين الرئيسي بلا ارتباط');
  assert.equal(m.anchor_side, null);
  assert.equal(t.anchor_routine_id, 'r-uni');
  assert.equal(t.anchor_side, 'before');
  assert.equal(b.anchor_routine_id, 'r-uni');
  assert.equal(b.anchor_side, 'after');
  assert.equal(o.anchor_routine_id, 'gone', 'الرحلة اليتيمة المحذوفة ناعماً تُصدَّر بارتباطها كما هو');
  // كل رحلة مرتبطة فيها الحقلان معاً (قيد 0009)، وغير المرتبطة بلا شيء
  for (const r of j.tables.routines as { anchor_routine_id: string | null; anchor_side: string | null }[]) {
    assert.equal(r.anchor_routine_id === null, r.anchor_side === null);
    assert.ok(r.anchor_side === null || ['before', 'after'].includes(r.anchor_side));
  }
  assert.equal(j.version, 2, 'الإصدار لم يتغيّر: الحقلان اختياريان');
});
