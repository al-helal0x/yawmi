-- اختبارات RLS (الأهم في المشروع): مستخدمان A و B، ولا وصول لبيانات الآخر في أي جدول من الـ11.
-- التشغيل (بعد supabase db reset):
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_test.sql
-- كل شيء داخل معاملة تُلغى في النهاية (rollback) فلا تبقى بيانات. أي فشل => خطأ وخروج بكود غير صفري.

begin;

-- ───────────── أدوات الاختبار (تختفي مع rollback) ─────────────
create schema rls_t;
grant usage on schema rls_t to anon, authenticated;

create table rls_t.results (name text, ok boolean);
grant all on rls_t.results to anon, authenticated;

create table rls_t.fx (tbl text, uid uuid, id uuid);           -- معرّفات صفوف الاختبار
grant select on rls_t.fx to anon, authenticated;

create table rls_t.staged (tbl text primary key, doc jsonb, cols text);  -- صف نموذجي لكل جدول
grant select on rls_t.staged to anon, authenticated;

create function rls_t.check(name text, cond boolean) returns void
language plpgsql as $$
begin
  insert into rls_t.results values (name, coalesce(cond, false));
  if not coalesce(cond, false) then
    raise exception 'RLS FAIL: %', name;
  end if;
end $$;
grant execute on function rls_t.check(text, boolean) to anon, authenticated;

-- يحاكي JWT المستخدم كما تفعله PostgREST
create function rls_t.login(uid uuid) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
end $$;
grant execute on function rls_t.login(uuid) to anon, authenticated;

create function rls_t.seed_user(uid uuid, tag text) returns void
language plpgsql as $$
declare p uuid; g uuid; r uuid; e uuid;
begin
  insert into places (user_id, name, kind, latitude, longitude)
    values (uid, 'المنزل', 'home', 31.95, 35.93) returning id into p;
  insert into goals (user_id, title, domain, weekly_target_min)
    values (uid, 'قراءة', 'reading', 300) returning id into g;
  insert into routines (user_id, title, kind, day_of_week, start_time, end_time, place_id, companion_goal_id)
    values (uid, 'جامعة', 'university', 7, '08:00', '12:00', p, g) returning id into r;
  insert into events (user_id, title, kind, starts_at, ends_at, place_id, routine_id)
    values (uid, 'محاضرة', 'university', '2026-11-15 08:00+00', '2026-11-15 12:00+00', p, r) returning id into e;
  insert into trips (user_id, from_place_id, to_place_id, started_at, ended_at, duration_min)
    values (uid, p, p, '2026-11-15 07:00+00', '2026-11-15 07:30+00', 30);
  insert into sleep_logs (user_id, sleep_start, sleep_end, quality)
    values (uid, '2026-11-14 22:00+00', '2026-11-15 05:00+00', 4);
  insert into activities (user_id, goal_id, title, domain, started_at, duration_min, status, event_id)
    values (uid, g, 'قراءة كتاب', 'reading', '2026-11-15 13:00+00', 45, 'done', e);
  insert into journal_entries (user_id, entry_date, body, mood, energy)
    values (uid, '2026-11-15', 'يوم جيد', 4, 3);
  insert into ideas (user_id, title, body)
    values (uid, 'كتاب ' || tag, 'فكرة للقراءة');
  insert into prayer_cache (user_id, date, latitude, longitude, method, fajr, sunrise, dhuhr, asr, maghrib, isha)
    values (uid, '2026-11-15', 31.95, 35.93, 3, '05:10', '06:30', '11:40', '14:30', '16:55', '18:20');
end $$;

-- ───────────── التجهيز (بصلاحيات المالك) ─────────────
-- إنشاء المستخدمين يُطلق مشغّل 0004 فيُنشئ user_settings لكل منهما (يُتحقق منه أدناه).
insert into auth.users (id, email) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'a@test.local'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'b@test.local');

select rls_t.seed_user('aaaaaaaa-0000-0000-0000-00000000000a', 'الأسد');
select rls_t.seed_user('bbbbbbbb-0000-0000-0000-00000000000b', 'الفهد');

insert into storage.objects (bucket_id, name) values
  ('journal-audio', 'aaaaaaaa-0000-0000-0000-00000000000a/entry1.m4a'),
  ('journal-audio', 'bbbbbbbb-0000-0000-0000-00000000000b/entry1.m4a');

do $$
declare
  t text;
  tables text[] := array['user_settings','places','goals','routines','events','trips',
                         'sleep_logs','activities','journal_entries','ideas','prayer_cache'];
  uid uuid;
begin
  foreach t in array tables loop
    foreach uid in array array['aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'bbbbbbbb-0000-0000-0000-00000000000b'::uuid] loop
      execute format('insert into rls_t.fx select %L, %L::uuid, id from %I where user_id = %L::uuid order by created_at limit 1',
                     t, uid, t, uid);
    end loop;
    -- صف نموذجي (بدون العمود المولَّد search) + قائمة الأعمدة القابلة للإدراج
    execute format($f$
      insert into rls_t.staged
      select %L,
             (select to_jsonb(x) - 'search' from %I x where x.user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' limit 1),
             (select string_agg(quote_ident(column_name), ',' order by ordinal_position)
                from information_schema.columns
               where table_schema = 'public' and table_name = %L and is_generated = 'NEVER')
    $f$, t, t, t);
  end loop;
end $$;

-- ───────────── 0) فحوص هيكلية: RLS مفعّلة وسياسات سليمة ─────────────
do $$
declare
  t text; n int;
  tables text[] := array['user_settings','places','goals','routines','events','trips',
                         'sleep_logs','activities','journal_entries','ideas','prayer_cache'];
begin
  foreach t in array tables loop
    perform rls_t.check(t || ': RLS مفعّلة',
      (select relrowsecurity from pg_class where oid = ('public.' || t)::regclass));

    select count(*) into n from pg_policies where schemaname = 'public' and tablename = t;
    perform rls_t.check(t || ': أربع سياسات بالضبط', n = 4);

    perform rls_t.check(t || ': كل السياسات للدور authenticated فقط (لا anon ولا public)',
      not exists (select 1 from pg_policies
                  where schemaname = 'public' and tablename = t and roles <> array['authenticated']::name[]));

    perform rls_t.check(t || ': شروط select/update/delete تربط user_id بـ auth.uid()',
      not exists (select 1 from pg_policies
                  where schemaname = 'public' and tablename = t and cmd in ('SELECT','UPDATE','DELETE')
                    and (qual is null or qual not like '%user_id%' or qual not like '%auth.uid()%')));

    perform rls_t.check(t || ': شرط insert يربط user_id بـ auth.uid()',
      not exists (select 1 from pg_policies
                  where schemaname = 'public' and tablename = t and cmd = 'INSERT'
                    and (with_check is null or with_check not like '%user_id%' or with_check not like '%auth.uid()%')));
  end loop;

  perform rls_t.check('المشغّل 0004 أنشأ user_settings للمستخدم A',
    exists (select 1 from user_settings where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'));
  perform rls_t.check('المشغّل 0004 أنشأ user_settings للمستخدم B',
    exists (select 1 from user_settings where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b'));
  perform rls_t.check('handle_new_user غير قابلة للاستدعاء من authenticated',
    not has_function_privilege('authenticated', 'public.handle_new_user()', 'execute'));
  perform rls_t.check('handle_new_user غير قابلة للاستدعاء من anon',
    not has_function_privilege('anon', 'public.handle_new_user()', 'execute'));
  perform rls_t.check('search_ideas غير قابلة للاستدعاء من anon',
    not has_function_privilege('anon', 'public.search_ideas(text)', 'execute'));
end $$;

-- ───────────── 1) المستخدم B لا يصل إلى صفوف A في أي جدول ─────────────
do $$
declare
  t text; n int; a_id uuid; b_id uuid; doc jsonb; cols text; ok boolean;
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
  tables text[] := array['user_settings','places','goals','routines','events','trips',
                         'sleep_logs','activities','journal_entries','ideas','prayer_cache'];
begin
  foreach t in array tables loop
    select id into a_id from rls_t.fx where tbl = t and uid = A;
    select id into b_id from rls_t.fx where tbl = t and uid = B;
    select s.doc, s.cols into doc, cols from rls_t.staged s where s.tbl = t;

    execute 'reset role';
    perform rls_t.login(B);
    execute 'set local role authenticated';

    -- قراءة
    execute format('select count(*) from %I where id = $1', t) into n using a_id;
    perform rls_t.check(t || ': B لا يقرأ صف A بالمعرّف', n = 0);
    execute format('select count(*) from %I where user_id = $1', t) into n using A;
    perform rls_t.check(t || ': B لا يقرأ أي صف يملكه A', n = 0);
    execute format('select count(*) from %I where user_id <> $1', t) into n using B;
    perform rls_t.check(t || ': B لا يرى إلا صفوفه', n = 0);
    execute format('select count(*) from %I where id = $1', t) into n using b_id;
    perform rls_t.check(t || ': B يقرأ صفه (ضابط إيجابي)', n = 1);

    -- تعديل صف A
    execute format('update %I set deleted_at = now() where id = $1', t) using a_id;
    get diagnostics n = row_count;
    perform rls_t.check(t || ': B لا يعدّل صف A', n = 0);

    -- حذف صف A
    execute format('delete from %I where id = $1', t) using a_id;
    get diagnostics n = row_count;
    perform rls_t.check(t || ': B لا يحذف صف A', n = 0);

    -- إدراج صف باسم A
    ok := false;
    begin
      execute format('insert into %I (%s) select %s from jsonb_populate_record(null::%I, $1)', t, cols, cols, t)
        using doc || jsonb_build_object('id', gen_random_uuid(), 'user_id', A);
    exception when insufficient_privilege then ok := true;   -- 42501 من RLS فقط: مراجع الصف تخص A نفسه فيمرّ مشغّل 0010 ويرفضه RLS
    end;
    perform rls_t.check(t || ': B لا يدرج صفاً بـ user_id = A (42501)', ok);

    -- نقل ملكية صفه إلى A
    ok := false;
    begin
      execute format('update %I set user_id = $1 where id = $2', t) using A, b_id;
    -- الجداول الأربعة ذات المراجع (صف B يشير إلى صفوف B) يرفضها مشغّل 0010 بـ 23503 قبل RLS؛ والباقي يرفضها RLS بـ 42501.
    exception when foreign_key_violation then
      ok := t in ('routines', 'events', 'trips', 'activities');
    when insufficient_privilege then
      ok := t not in ('routines', 'events', 'trips', 'activities');
    end;
    perform rls_t.check(t || ': B لا ينقل ملكية صفه إلى A (' ||
      case when t in ('routines', 'events', 'trips', 'activities') then '23503' else '42501' end || ' بالضبط)', ok);

    -- ضوابط إيجابية: B يعدّل صفه ويدرج صفاً جديداً لنفسه
    execute format('update %I set deleted_at = null where id = $1', t) using b_id;
    get diagnostics n = row_count;
    perform rls_t.check(t || ': B يعدّل صفه (ضابط إيجابي)', n = 1);

    if t <> 'user_settings' then   -- user_settings فريد لكل مستخدم
      execute format('insert into %I (%s) select %s from jsonb_populate_record(null::%I, $1)', t, cols, cols, t)
        using case when t = 'prayer_cache'
                   then doc || jsonb_build_object('id', gen_random_uuid(), 'user_id', B, 'method', 99)
                   when t = 'ideas'   -- عنوان محايد كي لا تتأثر فحوص البحث لاحقاً
                   then doc || jsonb_build_object('id', gen_random_uuid(), 'user_id', B, 'title', 'عنوان محايد', 'body', 'نص محايد')
                   -- الضابط الإيجابي يختبر ملكية الصف لا المراجع: تُفرَّغ أعمدة FK كي لا يشير صف B إلى صفوف A
                   -- (أعمدة غير موجودة في الجدول يتجاهلها jsonb_populate_record)
                   else doc || jsonb_build_object('id', gen_random_uuid(), 'user_id', B,
                          'place_id', null, 'from_place_id', null, 'to_place_id', null, 'companion_goal_id', null,
                          'goal_id', null, 'event_id', null, 'routine_id', null, 'anchor_routine_id', null) end;
      perform rls_t.check(t || ': B يدرج صفاً لنفسه (ضابط إيجابي)', true);
    end if;

    execute 'reset role';

    -- صف A سليم بعد كل المحاولات
    execute format('select count(*) from %I where id = $1 and user_id = $2 and deleted_at is null', t)
      into n using a_id, A;
    perform rls_t.check(t || ': صف A لم يتغيّر', n = 1);
  end loop;
end $$;

-- ───────────── 2) الدور anon (غير مسجّل) لا يصل إلى شيء ─────────────
do $$
declare
  t text; n int; ok boolean; doc jsonb; cols text;
  tables text[] := array['user_settings','places','goals','routines','events','trips',
                         'sleep_logs','activities','journal_entries','ideas','prayer_cache'];
begin
  foreach t in array tables loop
    select s.doc, s.cols into doc, cols from rls_t.staged s where s.tbl = t;
    execute 'reset role';
    execute 'set local role anon';
    perform set_config('request.jwt.claim.sub', '', true);
    perform set_config('request.jwt.claims', '', true);

    n := 0;
    begin
      execute format('select count(*) from %I', t) into n;
    exception when insufficient_privilege then n := 0;   -- رفض الصلاحية مقبول أيضاً
    end;
    perform rls_t.check(t || ': anon لا يقرأ أي صف', n = 0);

    ok := false;
    begin
      execute format('insert into %I (%s) select %s from jsonb_populate_record(null::%I, $1)', t, cols, cols, t)
        using doc || jsonb_build_object('id', gen_random_uuid());
    exception when insufficient_privilege or not_null_violation then ok := true;
    end;
    perform rls_t.check(t || ': anon لا يدرج', ok);
    execute 'reset role';
  end loop;
end $$;

-- ───────────── 3) العرض v_week_activity_totals و RPC search_ideas ─────────────
do $$
declare
  n int;
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
begin
  perform rls_t.login(B);
  execute 'set local role authenticated';

  select count(*) into n from v_week_activity_totals where user_id = A;
  perform rls_t.check('العرض: B لا يرى مجاميع A', n = 0);
  select count(*) into n from v_week_activity_totals where user_id = B;
  perform rls_t.check('العرض: B يرى مجاميعه', n >= 1);

  select count(*) into n from search_ideas('كتاب');
  perform rls_t.check('search_ideas: B يجد فكرته بكلمة العنوان', n = 1);
  select count(*) into n from search_ideas('كتاب') where user_id = A;
  perform rls_t.check('search_ideas: لا تُعيد أفكار A', n = 0);
  select count(*) into n from search_ideas('الأسد');
  perform rls_t.check('search_ideas: B لا يصل لفكرة A حتى بكلمتها الفريدة', n = 0);
  select count(*) into n from search_ideas('الفهد');
  perform rls_t.check('search_ideas: يجد كلمة فريدة في عنوان فكرته', n = 1);
  select count(*) into n from search_ideas('للقراءة');
  perform rls_t.check('search_ideas: يبحث في النص أيضاً', n = 1);
  select count(*) into n from search_ideas('');
  perform rls_t.check('search_ideas: نص فارغ لا يُعيد شيئاً', n = 0);

  -- الأفكار المحذوفة ناعماً لا تظهر
  update ideas set deleted_at = now() where user_id = B;
  select count(*) into n from search_ideas('كتاب');
  perform rls_t.check('search_ideas: تتجاهل المحذوف ناعماً', n = 0);
  execute 'reset role';
end $$;

-- ───────────── 4) Storage: bucket journal-audio للمالك فقط ─────────────
do $$
declare
  n int; ok boolean;
  A constant text := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant text := 'bbbbbbbb-0000-0000-0000-00000000000b';
begin
  perform rls_t.check('journal-audio: الحاوية خاصة',
    (select public = false from storage.buckets where id = 'journal-audio'));

  perform rls_t.login(B::uuid);
  execute 'set local role authenticated';

  select count(*) into n from storage.objects where bucket_id = 'journal-audio' and name like A || '/%';
  perform rls_t.check('storage: B لا يقرأ ملفات A', n = 0);
  select count(*) into n from storage.objects where bucket_id = 'journal-audio' and name like B || '/%';
  perform rls_t.check('storage: B يقرأ ملفاته', n = 1);

  update storage.objects set name = name where bucket_id = 'journal-audio' and name like A || '/%';
  get diagnostics n = row_count;
  perform rls_t.check('storage: B لا يعدّل ملفات A', n = 0);

  -- Supabase Storage (stack 3.x) blocks any direct DELETE on storage.objects with a trigger that runs BEFORE the RLS policies.
  -- Allow it for this transaction only (the test ends with rollback): the check below is that RLS still deletes 0 rows.
  perform set_config('storage.allow_delete_query', 'true', true);
  delete from storage.objects where bucket_id = 'journal-audio' and name like A || '/%';
  get diagnostics n = row_count;
  perform rls_t.check('storage: B لا يحذف ملفات A', n = 0);

  ok := false;
  begin
    insert into storage.objects (bucket_id, name) values ('journal-audio', A || '/hack.m4a');
  exception when insufficient_privilege then ok := true;
  end;
  perform rls_t.check('storage: B لا يرفع داخل مجلد A', ok);

  ok := false;
  begin
    insert into storage.objects (bucket_id, name) values ('journal-audio', 'loose-file.m4a');
  exception when insufficient_privilege then ok := true;
  end;
  perform rls_t.check('storage: لا رفع خارج مجلد المستخدم', ok);

  insert into storage.objects (bucket_id, name) values ('journal-audio', B || '/entry2.m4a');
  perform rls_t.check('storage: B يرفع داخل مجلده (ضابط إيجابي)', true);

  execute 'reset role';
  execute 'set local role anon';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
  n := 0;
  begin
    select count(*) into n from storage.objects where bucket_id = 'journal-audio';
  exception when insufficient_privilege then n := 0;
  end;
  perform rls_t.check('storage: anon لا يقرأ journal-audio', n = 0);
  execute 'reset role';
end $$;

-- ───────────── الملخّص ─────────────
do $$
declare total int; failed int;
begin
  select count(*), count(*) filter (where not ok) into total, failed from rls_t.results;
  if failed > 0 then raise exception 'RLS: % فحص فاشل من %', failed, total; end if;
  raise notice 'RLS: نجحت كل الفحوص (%)', total;
end $$;

rollback;
