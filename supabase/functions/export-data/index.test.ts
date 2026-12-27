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

Deno.test('الجداول المصدَّرة هي الـ13 بأسمائها الحرفية', () => {
  assert.deepEqual([...EXPORT_TABLES],
    ['user_settings', 'places', 'goals', 'routines', 'events', 'trips', 'sleep_logs', 'activities', 'journal_entries', 'ideas', 'prayer_cache', 'quran_segments', 'quran_tests', 'habits', 'habit_logs', 'step_lists', 'step_logs']);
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
  assert.equal(seen.length, 17);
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

Deno.test('المرحلة 4: prayer_settings (كائن أو null) و prayer_venue تُصدَّران كما هما', async () => {
  const cfg = {
    venues: { mosque_home: { prep_min: 5, walk_min: 6, prayer_min: 12, return_min: 6 } },
    iqama_offset_min: { dhuhr: 15 },
    jumuah: { prep_min: 10, walk_min: 10, prayer_min: 45, return_min: 10, iqama_offset_min: 30 },
    enabled: { fajr: true, dhuhr: true, asr: false },
    venue_overrides: [{ days: [1, 3], prayers: ['dhuhr'], venue: 'mosque_campus' }],
  };
  const settingsOn = { id: 's1', user_id: USER, prayer_method: 3, prayer_settings: cfg };
  const places = [
    { id: 'p1', user_id: USER, name: 'مسجد الحي', kind: 'other', latitude: 1, longitude: 1, prayer_venue: 'mosque_home' },
    { id: 'p2', user_id: USER, name: 'مسجد الجامعة', kind: 'other', latitude: 2, longitude: 2, prayer_venue: 'mosque_campus' },
    { id: 'p3', user_id: USER, name: 'مسجد السفر', kind: 'other', latitude: 3, longitude: 3, prayer_venue: 'mosque_travel' },
    { id: 'p4', user_id: USER, name: 'البيت', kind: 'home', latitude: 4, longitude: 4, prayer_venue: null },
    { id: 'p5', user_id: USER, name: 'محذوف', kind: 'other', latitude: 5, longitude: 5, prayer_venue: 'mosque_home', deleted_at: '2026-12-01T00:00:00+00:00' },
  ];
  const { handler } = setup({ user_settings: [settingsOn], places });
  const j = await (await handler(get())).json();
  assert.deepEqual(j.tables.user_settings, [settingsOn]);
  assert.deepEqual(j.tables.user_settings[0].prayer_settings, cfg, 'الكائن يصل بكل مفاتيحه المتداخلة دون تعديل');
  assert.deepEqual(j.tables.places, places);
  assert.deepEqual(j.tables.places.map((p: { prayer_venue: string | null }) => p.prayer_venue),
    ['mosque_home', 'mosque_campus', 'mosque_travel', null, 'mosque_home'], 'القيم الثلاث وnull والمحذوف ناعماً كما هي');
  assert.equal(j.tables.places[3].prayer_venue, null, 'null تبقى null (لا تتحول إلى نص أو تُحذف)');
  assert.ok('prayer_venue' in j.tables.places[3], 'المفتاح موجود حتى حين قيمته null');
  assert.equal(j.version, 2, 'الإصدار لم يتغيّر: العمودان اختياريان');
});

Deno.test('المرحلة 4: prayer_settings = null (كتل الصلاة معطَّلة) تُصدَّر null لا {} ولا تُحذف', async () => {
  const off = { id: 's1', user_id: USER, prayer_method: 3, prayer_settings: null };
  const empty = { id: 's2', user_id: OTHER, prayer_settings: {} };
  const { handler } = setup({ user_settings: [off, empty] });
  const j = await (await handler(get())).json();
  assert.equal(j.tables.user_settings.length, 1, 'صف المستخدم الآخر لا يظهر');
  assert.ok('prayer_settings' in j.tables.user_settings[0]);
  assert.equal(j.tables.user_settings[0].prayer_settings, null);

  // كائن فارغ يبقى كائناً فارغاً (يختلف عن null: null = معطَّلة، {} = الافتراضيات)
  const { handler: h2 } = setup({ user_settings: [{ id: 's3', user_id: USER, prayer_settings: {} }] });
  const j2 = await (await h2(get())).json();
  assert.deepEqual(j2.tables.user_settings[0].prayer_settings, {});
  assert.notEqual(j2.tables.user_settings[0].prayer_settings, null);
});

Deno.test('المرحلة 4: لا جدول ولا حقل للقياس (prayer_observations) في الصادرات', async () => {
  assert.ok(!(EXPORT_TABLES as readonly string[]).some((t) => t.includes('observation')), 'سجل القياس محلي في الهاتف فقط');
  assert.equal(EXPORT_TABLES.length, 17, '11 جدولاً + القرآن + العادات + خطوات الروتين');
  const { handler, seen } = setup({});
  const j = await (await handler(get())).json();
  assert.ok(!('prayer_observations' in j.tables));
  assert.ok(seen.every((s) => !s.includes('observation')));
});

Deno.test('المرحلة 4 (الجولة هـ): أعمدة 0013 تُصدَّر كما هي (select *)', async () => {
  const rows = {
    user_settings: [{ id: 's1', user_id: USER, field_mode: true, field_state: { skipped: { 'r1:2026-12-20': '2026-12-20T10:00:00Z' } } }],
    goals: [{ id: 'g1', user_id: USER, unit: 'both', weekly_target_pages: 70 }],
    activities: [{ id: 'a1', user_id: USER, pages: 10 }, { id: 'a2', user_id: USER, pages: null }],
    ideas: [{ id: 'i1', user_id: USER, remind_before_min: [10, 1440], group_name: 'الامتحانات' }],
  };
  const { handler } = setup(rows);
  const j = await (await handler(get())).json();
  for (const [table, expected] of Object.entries(rows)) assert.deepEqual(j.tables[table], expected, table);
});

Deno.test('الجولة ز: المقاطع والاختبارات وإعداد القرآن تُصدَّر كما هي، دون صفوف مستخدم آخر', async () => {
  const settings = { id: 's1', user_id: USER, quran: { near_min: 20, rest_dow: [5], focus: {} } };
  const segment = { id: 'q1', user_id: USER, surah: 2, ayah_from: 1, ayah_to: 5, page: 2, halves: 2, rating10: 70, is_new: false };
  const t = { id: 't1', user_id: USER, segment_id: null, errors: 99, start: null, other: false, error_ayat: [3, 4] };
  const { handler } = setup({
    user_settings: [settings],
    quran_segments: [segment, { ...segment, id: 'q2', user_id: OTHER }],
    quran_tests: [t, { ...t, id: 't2', user_id: OTHER }],
  });
  const j = await (await handler(get())).json();
  assert.deepEqual(j.tables.user_settings, [settings]);
  assert.deepEqual(j.tables.quran_segments, [segment]);
  assert.deepEqual(j.tables.quran_tests, [t]);
});
