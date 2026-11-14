-- اختبارات سلوك المزامنة على الخادم (انظر contracts/sync_protocol.md):
--   1) trigger يضبط updated_at عند التحديث (ويتجاهل قيمة العميل)  2) الحذف الناعم يبقى صفاً قابلاً للسحب
--   3) upsert بنفس id يحدّث ولا يكرّر  4) لا اختطاف صف مستخدم آخر عبر upsert  5) Realtime والفهارس.
-- التشغيل: psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/sync_test.sql   (داخل معاملة تُلغى)

begin;

create schema sync_t;
grant usage on schema sync_t to authenticated;
create table sync_t.results (name text, ok boolean);
grant all on sync_t.results to authenticated;

create function sync_t.check(name text, cond boolean) returns void
language plpgsql as $$
begin
  insert into sync_t.results values (name, coalesce(cond, false));
  if not coalesce(cond, false) then raise exception 'SYNC FAIL: %', name; end if;
end $$;
grant execute on function sync_t.check(text, boolean) to authenticated;

create function sync_t.login(uid uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function sync_t.login(uuid) to authenticated;

insert into auth.users (id, email) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'a@test.local'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'b@test.local');

-- صف قديم لكل جدول (updated_at = 2020-01-01) للمستخدم A، بالترتيب الذي يحترم المفاتيح الأجنبية.
-- الإدراج لا يمسّ updated_at (المشغّل على UPDATE فقط) فيبقى ما أرسله العميل.
create table sync_t.rows (tbl text primary key, id uuid);
grant select on sync_t.rows to authenticated;
do $$
declare
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  old constant timestamptz := '2020-01-01 00:00:00+00';
  p uuid := gen_random_uuid(); g uuid := gen_random_uuid(); r uuid := gen_random_uuid();
  e uuid := gen_random_uuid(); i uuid;
begin
  insert into places (id, user_id, name, latitude, longitude, updated_at) values (p, A, 'مكان', 1, 1, old);
  insert into goals (id, user_id, title, updated_at) values (g, A, 'هدف', old);
  insert into routines (id, user_id, title, day_of_week, place_id, companion_goal_id, updated_at) values (r, A, 'روتين', 1, p, g, old);
  insert into events (id, user_id, title, starts_at, ends_at, place_id, routine_id, updated_at)
    values (e, A, 'حدث', '2026-11-15 08:00+00', '2026-11-15 09:00+00', p, r, old);
  insert into trips (id, user_id, from_place_id, to_place_id, started_at, updated_at)
    values (gen_random_uuid(), A, p, p, '2026-11-15 07:00+00', old) returning id into i; insert into sync_t.rows values ('trips', i);
  insert into sleep_logs (id, user_id, sleep_start, sleep_end, updated_at)
    values (gen_random_uuid(), A, '2026-11-14 22:00+00', '2026-11-15 05:00+00', old) returning id into i; insert into sync_t.rows values ('sleep_logs', i);
  insert into activities (id, user_id, goal_id, title, started_at, event_id, updated_at)
    values (gen_random_uuid(), A, g, 'نشاط', '2026-11-15 13:00+00', e, old) returning id into i; insert into sync_t.rows values ('activities', i);
  insert into journal_entries (id, user_id, entry_date, updated_at)
    values (gen_random_uuid(), A, '2026-11-15', old) returning id into i; insert into sync_t.rows values ('journal_entries', i);
  insert into ideas (id, user_id, title, updated_at)
    values (gen_random_uuid(), A, 'فكرة', old) returning id into i; insert into sync_t.rows values ('ideas', i);
  insert into prayer_cache (id, user_id, date, latitude, longitude, method, fajr, sunrise, dhuhr, asr, maghrib, isha, updated_at)
    values (gen_random_uuid(), A, '2026-11-15', 1, 1, 3, '05:10', '06:30', '11:40', '14:30', '16:55', '18:20', old) returning id into i; insert into sync_t.rows values ('prayer_cache', i);
  insert into sync_t.rows values ('places', p), ('goals', g), ('routines', r), ('events', e);
  -- user_settings: أنشأه المشغّل 0004 عند إنشاء المستخدم؛ نعيده إلى تاريخ قديم دون تفعيل المشغّل
  alter table user_settings disable trigger user;
  update user_settings set updated_at = old where user_id = A;
  alter table user_settings enable trigger user;
  insert into sync_t.rows select 'user_settings', id from user_settings where user_id = A;
end $$;

-- ───────────── 1) trigger يضبط updated_at (الخادم هو المرجع) ─────────────
do $$
declare
  t text; n int; ts timestamptz; old constant timestamptz := '2020-01-01 00:00:00+00'; rid uuid;
  tables text[] := array['user_settings','places','goals','routines','events','trips',
                         'sleep_logs','activities','journal_entries','ideas','prayer_cache'];
begin
  perform sync_t.login('aaaaaaaa-0000-0000-0000-00000000000a');
  execute 'set local role authenticated';
  foreach t in array tables loop
    select id into rid from sync_t.rows where tbl = t;
    execute format('select updated_at from %I where id = $1', t) into ts using rid;
    perform sync_t.check(t || ': الإدراج يحفظ updated_at المرسل من العميل', ts = old);

    -- تحديث عادي: يصبح updated_at = الآن
    execute format('update %I set deleted_at = null where id = $1', t) using rid;
    execute format('select updated_at from %I where id = $1', t) into ts using rid;
    perform sync_t.check(t || ': التحديث يرفع updated_at', ts > old and ts = now());

    -- العميل يحاول فرض updated_at قديم: يتجاهله الخادم
    execute format('update %I set updated_at = $2 where id = $1', t) using rid, old;
    execute format('select updated_at from %I where id = $1', t) into ts using rid;
    perform sync_t.check(t || ': الخادم يتجاهل updated_at المرسل في التحديث', ts = now());
  end loop;
  execute 'reset role';
end $$;

-- ───────────── 2) الحذف الناعم: الصف يبقى (قبر) ويظهر في السحب ─────────────
do $$
declare
  t text; n int; ts timestamptz; d timestamptz; rid uuid;
  cursor_ts constant timestamptz := '2020-06-01 00:00:00+00';
  tables text[] := array['user_settings','places','goals','routines','events','trips',
                         'sleep_logs','activities','journal_entries','ideas','prayer_cache'];
begin
  perform sync_t.login('aaaaaaaa-0000-0000-0000-00000000000a');
  execute 'set local role authenticated';
  foreach t in array tables loop
    select id into rid from sync_t.rows where tbl = t;
    execute format('update %I set deleted_at = now() where id = $1', t) using rid;
    execute format('select deleted_at, updated_at from %I where id = $1', t) into d, ts using rid;
    perform sync_t.check(t || ': الحذف الناعم يبقي الصف ويضع deleted_at', d is not null);
    perform sync_t.check(t || ': الحذف الناعم يرفع updated_at (ليصل للأجهزة الأخرى)', ts = now());

    -- استعلام السحب في البروتوكول: updated_at > lastPulledAt order by updated_at
    execute format('select count(*) from %I where updated_at > $1 and id = $2', t) into n using cursor_ts, rid;
    perform sync_t.check(t || ': القبر يظهر في سحب المزامنة', n = 1);

    -- استعادة (إلغاء الحذف) تعمل أيضاً
    execute format('update %I set deleted_at = null where id = $1', t) using rid;
    execute format('select deleted_at from %I where id = $1', t) into d using rid;
    perform sync_t.check(t || ': إلغاء الحذف الناعم', d is null);
  end loop;
  execute 'reset role';
end $$;

-- ───────────── 3) upsert بنفس id ─────────────
do $$
declare
  n int; ts timestamptz; ttl text; uid uuid; s_id uuid;
  gid constant uuid := '11111111-1111-1111-1111-111111111111';
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  old constant timestamptz := '2020-01-01 00:00:00+00';
begin
  perform sync_t.login(A);
  execute 'set local role authenticated';

  -- user_id يُملأ من الخادم عند الغياب (default auth.uid())
  insert into goals (id, title, updated_at) values (gid, 'نسخة 1', old)
    on conflict (id) do update set title = excluded.title, updated_at = excluded.updated_at;
  select user_id into uid from goals where id = gid;
  perform sync_t.check('upsert: user_id الافتراضي = auth.uid()', uid = A);

  -- المرة الثانية بنفس id: تحديث لا تكرار، والمشغّل يضبط updated_at
  insert into goals (id, title, updated_at) values (gid, 'نسخة 2', old)
    on conflict (id) do update set title = excluded.title, updated_at = excluded.updated_at;
  select count(*), max(title), max(updated_at) into n, ttl, ts from goals where id = gid;
  perform sync_t.check('upsert: صف واحد بعد upsert مكرر', n = 1);
  perform sync_t.check('upsert: آخر كتابة تفوز', ttl = 'نسخة 2');
  perform sync_t.check('upsert: المشغّل يضبط updated_at عند التحديث', ts = now());

  -- إعادة دفع صف محذوف ناعماً بنفس id (عميل قديم) تعمل دون تكرار
  update goals set deleted_at = now() where id = gid;
  insert into goals (id, title, deleted_at) values (gid, 'نسخة 3', null)
    on conflict (id) do update set title = excluded.title, deleted_at = excluded.deleted_at;
  select count(*), max(title) into n, ttl from goals where id = gid and deleted_at is null;
  perform sync_t.check('upsert: إحياء صف محذوف ناعماً بنفس id', n = 1 and ttl = 'نسخة 3');

  -- prayer_cache: upsert على المفتاح الفريد (user_id, date, method) كما تفعل دالة prayer-times
  insert into prayer_cache (user_id, date, latitude, longitude, method, fajr, sunrise, dhuhr, asr, maghrib, isha)
    values (A, '2026-11-15', 1, 1, 3, '05:11', '06:31', '11:41', '14:31', '16:56', '18:21')
    on conflict (user_id, date, method) do update set fajr = excluded.fajr;
  select count(*), max(fajr) into n, ttl from prayer_cache where date = '2026-11-15' and method = 3;
  perform sync_t.check('prayer_cache: upsert على (user_id,date,method) لا يكرّر', n = 1 and ttl = '05:11');

  -- user_settings فريد لكل مستخدم: upsert بـ id جديد وuser_id نفسه يُرفض (نتجنبه في العملاء: يستخدمون id الموجود)
  begin
    insert into user_settings (id, user_id) values (gen_random_uuid(), A);
    perform sync_t.check('user_settings: unique(user_id)', false);
  exception when unique_violation then
    perform sync_t.check('user_settings: unique(user_id) يمنع صفاً ثانياً', true);
  end;

  execute 'reset role';
end $$;

-- ───────────── 4) لا اختطاف صف مستخدم آخر عبر upsert ─────────────
do $$
declare
  ok boolean; ttl text; owner uuid;
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
  gid constant uuid := '11111111-1111-1111-1111-111111111111';   -- ملك A
begin
  perform sync_t.login(B);
  execute 'set local role authenticated';

  ok := false;
  begin   -- B يرسل id يخص A مع user_id الخاص به
    insert into goals (id, user_id, title) values (gid, B, 'اختطاف')
      on conflict (id) do update set title = excluded.title, user_id = excluded.user_id;
  exception when insufficient_privilege then ok := true;
  end;
  perform sync_t.check('upsert: B لا يختطف صف A (user_id = B)', ok);

  ok := false;
  begin   -- B يرسل id يخص A مع user_id = A
    insert into goals (id, user_id, title) values (gid, A, 'اختطاف 2')
      on conflict (id) do update set title = excluded.title;
  exception when insufficient_privilege then ok := true;
  end;
  perform sync_t.check('upsert: B لا يعدّل صف A (user_id = A)', ok);

  execute 'reset role';
  select title, user_id into ttl, owner from goals where id = gid;
  perform sync_t.check('upsert: صف A سليم بعد المحاولتين', ttl = 'نسخة 3' and owner = A);
end $$;

-- ───────────── 5) Realtime والفهارس المطلوبة للسحب ─────────────
do $$
declare
  t text; n int;
  tables text[] := array['user_settings','places','goals','routines','events','trips',
                         'sleep_logs','activities','journal_entries','ideas','prayer_cache'];
begin
  foreach t in array tables loop
    select count(*) into n from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t;
    perform sync_t.check(t || ': ضمن منشور supabase_realtime', n = 1);

    select count(*) into n from pg_indexes
     where schemaname = 'public' and tablename = t and indexdef like '%(user_id, updated_at)%';
    perform sync_t.check(t || ': فهرس (user_id, updated_at) لاستعلام السحب', n = 1);
  end loop;
end $$;

do $$
declare total int; failed int;
begin
  select count(*), count(*) filter (where not ok) into total, failed from sync_t.results;
  if failed > 0 then raise exception 'SYNC: % فحص فاشل من %', failed, total; end if;
  raise notice 'SYNC: نجحت كل الفحوص (%)', total;
end $$;

rollback;
