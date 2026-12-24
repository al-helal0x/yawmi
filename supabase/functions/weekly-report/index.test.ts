// اختبارات Deno: deno test supabase/functions/weekly-report
import assert from 'node:assert/strict';
import { createHandler, type ReportStore } from './handler.ts';
import { addDays, buildReport, fetchWindow, localDate, type ReportData } from './report.ts';

const USER = 'aaaaaaaa-0000-0000-0000-00000000000a';
const WEEK = '2026-11-14'; // سبت → جمعة (2026-11-20)
const G1 = '11111111-1111-1111-1111-111111111111';
const G2 = '22222222-2222-2222-2222-222222222222';

const empty = (tz = 'UTC'): ReportData => ({
  timezone: tz, trips: [], events: [], activities: [], sleep_logs: [], journal: [], ideas: [], goals: [],
});

const TOP_KEYS = ['week_start', 'week_end', 'commute_min', 'free_min', 'invested_min', 'activities_count',
  'ideas_captured', 'avg_sleep_min', 'goals', 'by_domain', 'daily'];
const DOMAIN_KEYS = ['reading', 'skill', 'quran', 'study', 'course', 'other'];

Deno.test('الأسبوع الفارغ: الشكل مطابق للعقد وبأصفار لا null', () => {
  const r = buildReport(WEEK, empty());
  assert.deepEqual(Object.keys(r), TOP_KEYS);
  assert.equal(r.week_start, '2026-11-14');
  assert.equal(r.week_end, '2026-11-20');
  for (const k of ['commute_min', 'invested_min', 'activities_count', 'ideas_captured', 'avg_sleep_min']) {
    assert.equal((r as unknown as Record<string, number>)[k], 0, k);
  }
  assert.deepEqual(r.goals, []);
  assert.deepEqual(Object.keys(r.by_domain), DOMAIN_KEYS);
  assert.ok(Object.values(r.by_domain).every((v) => v === 0));
  assert.equal(r.daily.length, 7);
  assert.deepEqual(r.daily.map((d) => d.date),
    ['2026-11-14', '2026-11-15', '2026-11-16', '2026-11-17', '2026-11-18', '2026-11-19', '2026-11-20']);
  for (const d of r.daily) {
    assert.deepEqual(Object.keys(d), ['date', 'invested_min', 'sleep_min', 'mood', 'energy']);
    assert.equal(d.invested_min, 0);
    assert.equal(d.sleep_min, 0);
    assert.equal(d.mood, null);
    assert.equal(d.energy, null);
  }
  // free_min تقريبي: 7 أيام × (1440 − 480 افتراضياً) عند غياب الأحداث والنوم
  assert.equal(r.free_min, 7 * 960);
  // لا قيم null أو NaN في الحقول الرقمية
  assert.ok(!JSON.stringify(r).includes('NaN'));
});

Deno.test('تجميع الأنشطة المنجزة: invested و by_domain و goals و daily', () => {
  const data: ReportData = {
    ...empty(),
    goals: [
      { id: G1, title: 'قراءة', domain: 'reading', weekly_target_min: 300, active: true },
      { id: G2, title: 'قرآن', domain: 'quran', weekly_target_min: 120, active: true },
    ],
    activities: [
      { goal_id: G1, domain: 'reading', started_at: '2026-11-15T13:00:00Z', duration_min: 45, status: 'done' },
      { goal_id: G1, domain: 'reading', started_at: '2026-11-15T19:00:00Z', duration_min: 30, status: 'done' },
      { goal_id: G2, domain: 'quran', started_at: '2026-11-17T04:00:00Z', duration_min: 20, status: 'done' },
      { goal_id: null, domain: 'study', started_at: '2026-11-18T10:00:00Z', duration_min: 60, status: 'done' },
      { goal_id: G1, domain: 'reading', started_at: '2026-11-16T10:00:00Z', duration_min: 99, status: 'planned' },   // غير منجز
      { goal_id: G1, domain: 'reading', started_at: '2026-11-17T10:00:00Z', duration_min: 99, status: 'postponed' }, // غير منجز
      { goal_id: G1, domain: 'reading', started_at: '2026-11-21T10:00:00Z', duration_min: 99, status: 'done' },      // خارج الأسبوع
      { goal_id: G1, domain: 'reading', started_at: '2026-11-13T10:00:00Z', duration_min: 99, status: 'done' },      // خارج الأسبوع
    ],
  };
  const r = buildReport(WEEK, data);
  assert.equal(r.invested_min, 155);
  assert.equal(r.activities_count, 4);
  assert.deepEqual(r.by_domain, { reading: 75, skill: 0, quran: 20, study: 60, course: 0, other: 0 });
  assert.deepEqual(r.goals, [
    { goal_id: G1, title: 'قراءة', domain: 'reading', target_min: 300, done_min: 75 },
    { goal_id: G2, title: 'قرآن', domain: 'quran', target_min: 120, done_min: 20 },
  ]);
  assert.equal(r.daily[1].invested_min, 75);  // 11-15
  assert.equal(r.daily[3].invested_min, 20);  // 11-17
  assert.equal(r.daily[4].invested_min, 60);  // 11-18
  assert.equal(r.daily.reduce((s, d) => s + d.invested_min, 0), r.invested_min);
});

Deno.test('هدف نشط بلا إنجاز يظهر بصفر، وهدف غير نشط يظهر فقط إن أُنجز فيه شيء', () => {
  const data: ReportData = {
    ...empty(),
    goals: [
      { id: G1, title: 'نشط', domain: 'skill', weekly_target_min: 60, active: true },
      { id: G2, title: 'متوقف', domain: 'other', weekly_target_min: 0, active: false },
    ],
  };
  assert.deepEqual(buildReport(WEEK, data).goals.map((g) => [g.title, g.done_min]), [['نشط', 0]]);
  data.activities = [{ goal_id: G2, domain: 'other', started_at: '2026-11-15T10:00:00Z', duration_min: 10, status: 'done' }];
  assert.deepEqual(buildReport(WEEK, data).goals.map((g) => [g.title, g.done_min]), [['نشط', 0], ['متوقف', 10]]);
});

Deno.test('المواصلات: من الرحلات، وإن لم توجد فمن أحداث commute', () => {
  const trips = [
    { started_at: '2026-11-15T07:00:00Z', ended_at: '2026-11-15T07:30:00Z', duration_min: 30 },
    { started_at: '2026-11-16T07:00:00Z', ended_at: '2026-11-16T07:20:00Z', duration_min: null },   // يُحسب من الفرق
    { started_at: '2026-11-17T07:00:00Z', ended_at: null, duration_min: null },                    // مفتوحة: 0
    { started_at: '2026-11-25T07:00:00Z', ended_at: null, duration_min: 500 },                     // خارج الأسبوع
  ];
  const events = [
    { kind: 'commute', status: 'planned', starts_at: '2026-11-15T07:00:00Z', ends_at: '2026-11-15T08:00:00Z' },
  ];
  assert.equal(buildReport(WEEK, { ...empty(), trips, events }).commute_min, 50, 'الرحلات لها الأولوية');
  assert.equal(buildReport(WEEK, { ...empty(), events }).commute_min, 60, 'بلا رحلات: أحداث commute');
  const skipped = [{ ...events[0], status: 'skipped' }];
  assert.equal(buildReport(WEEK, { ...empty(), events: skipped }).commute_min, 0, 'المتخطّاة لا تُحسب');
});

Deno.test('النوم: الليلة تُنسب ليوم الاستيقاظ، ومتوسط الليالي المسجّلة فقط', () => {
  const data: ReportData = {
    ...empty(),
    sleep_logs: [
      { sleep_start: '2026-11-14T22:00:00Z', sleep_end: '2026-11-15T05:00:00Z' },  // 420 → 11-15
      { sleep_start: '2026-11-15T22:00:00Z', sleep_end: '2026-11-16T04:00:00Z' },  // 360 → 11-16
      { sleep_start: '2026-11-06T22:00:00Z', sleep_end: '2026-11-07T05:00:00Z' },  // خارج
    ],
  };
  const r = buildReport(WEEK, data);
  assert.equal(r.avg_sleep_min, 390);
  assert.equal(r.daily[1].sleep_min, 420);
  assert.equal(r.daily[2].sleep_min, 360);
  assert.equal(r.daily[0].sleep_min, 0);
});

Deno.test('المزاج والطاقة: متوسط مدوَّر لإدخالات اليوم، و null عند الغياب', () => {
  const data: ReportData = {
    ...empty(),
    journal: [
      { entry_date: '2026-11-15', mood: 4, energy: 3 },
      { entry_date: '2026-11-15', mood: 5, energy: null },
      { entry_date: '2026-11-16', mood: null, energy: null },
      { entry_date: '2026-11-30', mood: 1, energy: 1 },   // خارج الأسبوع
    ],
  };
  const r = buildReport(WEEK, data);
  assert.equal(r.daily[1].mood, 5);      // (4+5)/2 = 4.5 → 5
  assert.equal(r.daily[1].energy, 3);
  assert.equal(r.daily[2].mood, null);
  assert.equal(r.daily[3].mood, null);
});

Deno.test('الأفكار الملتقطة: تُحصى بحسب تاريخ الإنشاء ضمن الأسبوع', () => {
  const data: ReportData = {
    ...empty(),
    ideas: [{ created_at: '2026-11-14T00:30:00Z' }, { created_at: '2026-11-20T23:00:00Z' }, { created_at: '2026-11-21T00:30:00Z' }, { created_at: '2026-11-13T23:59:00Z' }],
  };
  assert.equal(buildReport(WEEK, data).ideas_captured, 2);
});

Deno.test('free_min: ساعات اليقظة ناقص اتحاد الأحداث المشغولة (التداخل لا يُحسب مرتين)', () => {
  const ev = (kind: string, s: string, e: string, status = 'planned') => ({ kind, status, starts_at: s, ends_at: e });
  const data: ReportData = {
    ...empty(),
    events: [
      ev('university', '2026-11-15T08:00:00Z', '2026-11-15T12:00:00Z'),   // 240
      ev('course', '2026-11-15T11:00:00Z', '2026-11-15T13:00:00Z'),       // يتداخل: الاتحاد 08:00→13:00 = 300
      ev('university', '2026-11-16T08:00:00Z', '2026-11-16T10:00:00Z'),   // 120
      ev('sleep', '2026-11-16T22:00:00Z', '2026-11-17T05:00:00Z'),        // لا يُحسب مشغولاً
      ev('free', '2026-11-17T08:00:00Z', '2026-11-17T10:00:00Z'),         // لا يُحسب
      ev('work', '2026-11-18T08:00:00Z', '2026-11-18T18:00:00Z', 'skipped'), // متخطّى
    ],
  };
  assert.equal(buildReport(WEEK, data).free_min, 7 * 960 - 420);
});

Deno.test('المنطقة الزمنية: نشاط بعد منتصف الليل محلياً ينتمي لليوم التالي', () => {
  const act = { goal_id: null, domain: 'study', started_at: '2026-11-20T22:00:00Z', duration_min: 40, status: 'done' };
  // UTC: 20-11 22:00 داخل الأسبوع؛ الرياض (+3): 21-11 01:00 خارجه
  assert.equal(buildReport(WEEK, { ...empty('UTC'), activities: [act] }).invested_min, 40);
  assert.equal(buildReport(WEEK, { ...empty('Asia/Riyadh'), activities: [act] }).invested_min, 0);
  assert.equal(localDate('2026-11-20T22:00:00Z', 'Asia/Riyadh'), '2026-11-21');
  // وعكسه: بعد منتصف الليل في بداية الأسبوع
  const early = { ...act, started_at: '2026-11-13T22:00:00Z' };   // الرياض: 14-11 01:00 داخل الأسبوع
  assert.equal(buildReport(WEEK, { ...empty('Asia/Riyadh'), activities: [early] }).invested_min, 40);
  assert.equal(buildReport(WEEK, { ...empty('UTC'), activities: [early] }).invested_min, 0);
});

Deno.test('منطقة زمنية غير صالحة تعود إلى UTC بدل الانهيار', () => {
  const act = { goal_id: null, domain: 'study', started_at: '2026-11-15T10:00:00Z', duration_min: 10, status: 'done' };
  assert.equal(buildReport(WEEK, { ...empty('Not/AZone'), activities: [act] }).invested_min, 10);
});

Deno.test('نطاق نطاق الجلب يغطي أي منطقة زمنية', () => {
  const w = fetchWindow(WEEK);
  assert.equal(w.fromIso, '2026-11-13T00:00:00Z');
  assert.equal(w.toIso, '2026-11-22T00:00:00Z');
  assert.equal(addDays('2026-12-30', 3), '2027-01-02');
});

// ── المعالج ──
function handlerWith(data: ReportData | Error, authed = true) {
  const store: ReportStore = { load: () => (data instanceof Error ? Promise.reject(data) : Promise.resolve(data)) };
  return createHandler({
    authenticate: () => Promise.resolve(authed ? { userId: USER, ctx: null } : new Response('{}', { status: 401 })),
    storeFor: () => store,
  });
}
const post = (body: unknown) =>
  new Request('http://x/weekly-report', { method: 'POST', headers: { 'content-type': 'application/json' }, body: typeof body === 'string' ? body : JSON.stringify(body) });

Deno.test('المعالج: 200 بشكل العقد حتى لأسبوع فارغ', async () => {
  const res = await handlerWith(empty())(post({ week_start: WEEK }));
  assert.equal(res.status, 200);
  const j = await res.json();
  assert.deepEqual(Object.keys(j), TOP_KEYS);
  assert.equal(j.daily.length, 7);
});

Deno.test('المعالج: 400 عند week_start ناقص أو خاطئ', async () => {
  const h = handlerWith(empty());
  for (const body of [{}, { week_start: '14-11-2026' }, { week_start: '2026-13-01' }, { week_start: 5 }, 'nope {']) {
    const res = await h(post(body));
    assert.equal(res.status, 400, JSON.stringify(body));
    assert.equal((await res.json()).error, 'bad_request');
  }
});

Deno.test('المعالج: 401 و 405 و 500 و OPTIONS و GET', async () => {
  assert.equal((await handlerWith(empty(), false)(post({ week_start: WEEK }))).status, 401);
  assert.equal((await handlerWith(empty())(new Request('http://x/', { method: 'DELETE' }))).status, 405);
  assert.equal((await handlerWith(new Error('db'))(post({ week_start: WEEK }))).status, 500);
  assert.equal((await handlerWith(empty())(new Request('http://x/', { method: 'OPTIONS' }))).status, 200);
  const get = await handlerWith(empty())(new Request(`http://x/?week_start=${WEEK}`, { method: 'GET' }));
  assert.equal(get.status, 200);
});

Deno.test('الجولة هـ: صفحات الأسبوع لأهداف pages و both فقط، وأهداف الدقائق كما هي', () => {
  const act = (goal_id: string, pages: number | null, started_at = '2026-11-15T10:00:00Z', status = 'done') =>
    ({ goal_id, domain: 'reading', started_at, duration_min: 25, status, pages });
  const goal = (id: string, unit: string, weekly_target_pages: number, active = true) =>
    ({ id, title: id, domain: 'reading', weekly_target_min: 100, active, unit, weekly_target_pages });
  const r = buildReport(WEEK, {
    ...empty(),
    goals: [goal('m', 'minutes', 0), goal('p', 'pages', 70), goal('b', 'both', 30), goal('off', 'pages', 5, false)],
    activities: [
      act('m', 9), act('p', 10), act('p', 4), act('p', null), act('b', 3),
      act('p', 50, '2026-11-21T10:00:00Z'), act('p', 50, '2026-11-15T10:00:00Z', 'planned'),
    ],
  });
  assert.deepEqual(r.goals.map((g) => [g.goal_id, g.pages]), [
    ['m', undefined], ['p', { target: 70, done: 14 }], ['b', { target: 30, done: 3 }],
  ]);
  assert.ok(!('pages' in r.goals[0]));
});

Deno.test('الجولة هـ: المخزن يطلب أعمدة الصفحات بأسمائها', async () => {
  const { supabaseReportStore } = await import('./store.ts');
  const selected: Record<string, string> = {};
  const query = (table: string) => {
    const q: Record<string, unknown> = {
      select: (columns: string) => { selected[table] = columns; return q; },
      maybeSingle: () => Promise.resolve({ data: null, error: null }),
      then: (resolve: (v: unknown) => void) => resolve({ data: [], error: null }),
    };
    for (const m of ['eq', 'is', 'gte', 'lt', 'lte', 'order']) q[m] = () => q;
    return q;
  };
  const client = { from: query } as unknown as Parameters<typeof supabaseReportStore>[0];
  await supabaseReportStore(client).load(USER, fetchWindow(WEEK), WEEK);
  assert.match(selected.activities, /\bpages\b/);
  assert.match(selected.goals, /\bunit\b/);
  assert.match(selected.goals, /\bweekly_target_pages\b/);
});
