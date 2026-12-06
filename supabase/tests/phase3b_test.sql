-- اختبار هجرة المرحلة 3ب (0009): رحلات مرتبطة بروتين (anchor_routine_id / anchor_side).
--   القيد routines_p3b_check:
--     anchor_side ∈ {before, after} أو null؛ الحقلان معاً أو بلا شيء؛ والروتين لا يشير إلى نفسه.
--   + الافتراضيات، رابط ناعم بلا FK (العقد §3b)، تلاقي القيد مع قيود 0008، RLS، المزامنة، الهيكل.
-- التشغيل: psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase3b_test.sql   (داخل معاملة تُلغى)

begin;

create schema p3b_t;
grant usage on schema p3b_t to anon, authenticated;
create table p3b_t.results (name text, ok boolean);
grant all on p3b_t.results to anon, authenticated;

create function p3b_t.check(name text, cond boolean) returns void
language plpgsql as $$
begin
  insert into p3b_t.results values (name, coalesce(cond, false));
  if not coalesce(cond, false) then raise exception 'PHASE3B FAIL: %', name; end if;
end $$;
grant execute on function p3b_t.check(text, boolean) to anon, authenticated;

create function p3b_t.rejects(name text, stmt text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when check_violation then
    perform p3b_t.check(name, true);
    return;
  end;
  perform p3b_t.check(name || ' (قُبلت قيمة خاطئة!)', false);
end $$;

create function p3b_t.accepts(name text, stmt text) returns void language plpgsql as $$
begin
  execute stmt;
  perform p3b_t.check(name, true);
end $$;

create function p3b_t.login(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function p3b_t.login(uuid) to anon, authenticated;

-- ───────────── تجهيز: روتين رئيسي ورحلتا ذهاب وعودة لـ A ─────────────
insert into auth.users (id, email) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'a@test.local'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'b@test.local');

insert into places (id, user_id, name, kind, latitude, longitude) values
  ('a1000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'بيت', 'home', 1, 1),
  ('a2000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'جامعة', 'university', 2, 2);

insert into routines (id, user_id, title, day_of_week) values
  ('c0000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-00000000000b', 'روتين B الرئيسي', 1);   -- مرساة صفوف B (لا يشير B إلى روتين A)

insert into routines (id, user_id, title, kind, day_of_week, days_mask, day_overrides, start_mode, start_time, end_mode, end_time, place_id) values
  ('c0000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'الدوام الجامعي', 'university', 1, 65,
   '{"1":{"end_time":"14:45"}}', 'fixed', '08:35', 'fixed', '13:30', 'a2000000-0000-0000-0000-00000000000a');

insert into routines (id, user_id, title, kind, day_of_week, days_mask, start_mode, end_mode, duration_min,
                      from_place_id, to_place_id, anchor_routine_id, anchor_side) values
  ('c1000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'ذهاب إلى الجامعة', 'commute', 1, 65,
   'after_previous', 'duration', 120, 'a1000000-0000-0000-0000-00000000000a', 'a2000000-0000-0000-0000-00000000000a',
   'c0000000-0000-0000-0000-00000000000a', 'before'),
  ('c2000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'عودة من الجامعة', 'commute', 1, 65,
   'after_previous', 'duration', 120, 'a2000000-0000-0000-0000-00000000000a', 'a1000000-0000-0000-0000-00000000000a',
   'c0000000-0000-0000-0000-00000000000a', 'after');

-- ───────────── 1) الافتراضيات والرحلتان الصحيحتان ─────────────
do $$
declare r routines; n int;
begin
  -- صف/عميل قديم لا يعرف الحقلين
  insert into routines (user_id, title, day_of_week) values ('bbbbbbbb-0000-0000-0000-00000000000b', 'قديم', 2) returning * into r;
  perform p3b_t.check('الافتراضي: anchor_routine_id = null', r.anchor_routine_id is null);
  perform p3b_t.check('الافتراضي: anchor_side = null', r.anchor_side is null);

  select count(*) into n from routines
   where id in ('c1000000-0000-0000-0000-00000000000a', 'c2000000-0000-0000-0000-00000000000a')
     and anchor_routine_id = 'c0000000-0000-0000-0000-00000000000a';
  perform p3b_t.check('رحلتا الذهاب والعودة المرتبطتان بالدوام تُقبلان (قبل/بعد)', n = 2);
  select count(*) into n from routines where id = 'c1000000-0000-0000-0000-00000000000a' and anchor_side = 'before' and duration_min = 120;
  perform p3b_t.check('رحلة الذهاب: before + 120 د', n = 1);
  select count(*) into n from routines where id = 'c2000000-0000-0000-0000-00000000000a' and anchor_side = 'after' and duration_min = 120;
  perform p3b_t.check('رحلة العودة: after + 120 د', n = 1);
end $$;

-- ───────────── 2) anchor_side: before و after فقط ─────────────
do $$
declare
  B constant text := 'bbbbbbbb-0000-0000-0000-00000000000b';
  v text;
  ins constant text := $q$insert into routines (user_id,title,day_of_week,anchor_routine_id,anchor_side) values ('bbbbbbbb-0000-0000-0000-00000000000b','x',1,'c0000000-0000-0000-0000-00000000000b',%L)$q$;
begin
  foreach v in array array['before','after'] loop
    perform p3b_t.accepts('يقبل anchor_side = ' || v, format(ins, v));
  end loop;
  foreach v in array array['Before','AFTER','BEFORE','during','','left','right',' after','after ','afterwards','prev','0'] loop
    perform p3b_t.rejects('يرفض anchor_side = ''' || v || '''', format(ins, v));
  end loop;
  -- التحديث يخضع للقيد نفسه
  perform p3b_t.accepts('UPDATE: before → after مقبول',
    format('update routines set anchor_side = %L where user_id = %L and anchor_side = %L', 'after', B, 'before'));
  perform p3b_t.rejects('UPDATE: anchor_side = during مرفوض',
    format('update routines set anchor_side = %L where user_id = %L and anchor_side is not null', 'during', B));
end $$;

-- ───────────── 3) الحقلان معاً أو بلا شيء ─────────────
do $$
declare
  B constant text := 'bbbbbbbb-0000-0000-0000-00000000000b';
begin
  perform p3b_t.accepts('يقبل الاثنين null (روتين عادي)',
    format('insert into routines (user_id,title,day_of_week,anchor_routine_id,anchor_side) values (%L,''x'',1,null,null)', B));
  perform p3b_t.accepts('يقبل الاثنين معاً (id + after)',
    format('insert into routines (user_id,title,day_of_week,anchor_routine_id,anchor_side) values (%L,''x'',1,gen_random_uuid(),''after'')', B));

  perform p3b_t.rejects('يرفض anchor_routine_id بلا anchor_side',
    format('insert into routines (user_id,title,day_of_week,anchor_routine_id) values (%L,''x'',1,gen_random_uuid())', B));
  perform p3b_t.rejects('يرفض anchor_side بلا anchor_routine_id (before)',
    format('insert into routines (user_id,title,day_of_week,anchor_side) values (%L,''x'',1,''before'')', B));
  perform p3b_t.rejects('يرفض anchor_side بلا anchor_routine_id (after)',
    format('insert into routines (user_id,title,day_of_week,anchor_side) values (%L,''x'',1,''after'')', B));
  perform p3b_t.rejects('يرفض anchor_routine_id مع anchor_side = null صريحة',
    format('insert into routines (user_id,title,day_of_week,anchor_routine_id,anchor_side) values (%L,''x'',1,gen_random_uuid(),null)', B));

  -- UPDATE: تعيين أحدهما فقط مرفوض، وتفريغ الاثنين معاً مقبول
  perform p3b_t.rejects('UPDATE: تفريغ anchor_side وحده مرفوض',
    format('update routines set anchor_side = null where user_id = %L and anchor_side is not null', B));
  perform p3b_t.rejects('UPDATE: تفريغ anchor_routine_id وحده مرفوض',
    format('update routines set anchor_routine_id = null where user_id = %L and anchor_side is not null', B));
  perform p3b_t.rejects('UPDATE: تعيين anchor_side وحده على روتين عادي مرفوض',
    format('update routines set anchor_side = ''before'' where user_id = %L and anchor_routine_id is null', B));
  perform p3b_t.accepts('UPDATE: تفريغ الاثنين معاً (فكّ الارتباط) مقبول',
    format('update routines set anchor_routine_id = null, anchor_side = null where user_id = %L', B));
  perform p3b_t.accepts('UPDATE: تعيين الاثنين معاً مقبول',
    format('update routines set anchor_routine_id = %L::uuid, anchor_side = ''after'' where id = (select id from routines where user_id = %L and anchor_routine_id is null and id <> %L limit 1)',
           'c0000000-0000-0000-0000-00000000000b', B, 'c0000000-0000-0000-0000-00000000000b'));
end $$;

-- ───────────── 4) لا يشير الروتين إلى نفسه ─────────────
do $$
declare
  A constant text := 'aaaaaaaa-0000-0000-0000-00000000000a';
  self constant text := '5e1f0000-0000-0000-0000-00000000000a';
begin
  perform p3b_t.rejects('INSERT: الروتين لا يشير إلى نفسه (before)',
    format('insert into routines (id,user_id,title,day_of_week,anchor_routine_id,anchor_side) values (%L,%L,''x'',1,%L,''before'')', self, A, self));
  perform p3b_t.rejects('INSERT: الروتين لا يشير إلى نفسه (after)',
    format('insert into routines (id,user_id,title,day_of_week,anchor_routine_id,anchor_side) values (%L,%L,''x'',1,%L,''after'')', self, A, self));

  perform p3b_t.accepts('INSERT: روتين جديد عادي بمعرّف صريح مقبول',
    format('insert into routines (id,user_id,title,day_of_week) values (%L,%L,''عادي'',1)', self, A));
  perform p3b_t.rejects('UPDATE: تعيين anchor_routine_id = id نفسه مرفوض',
    format('update routines set anchor_routine_id = id, anchor_side = ''before'' where id = %L', self));
  perform p3b_t.rejects('UPDATE: تعيين anchor_routine_id = معرّفه الحرفي مرفوض',
    format('update routines set anchor_routine_id = %L::uuid, anchor_side = ''after'' where id = %L', self, self));
  perform p3b_t.accepts('UPDATE: الإشارة إلى روتين آخر مقبولة',
    format('update routines set anchor_routine_id = %L::uuid, anchor_side = ''after'' where id = %L',
           'c0000000-0000-0000-0000-00000000000a', self));
  -- حلقة من خطوتين (a→b و b→a) لا يمنعها القيد (حارسها التطبيق: مستوى واحد فقط)؛ لا نختبر منعها.
end $$;

-- ───────────── 5) رابط ناعم بلا FK (العقد §3b): الأيتام يُخفيها المحرك لا القاعدة ─────────────
do $$
declare n int; a uuid;
begin
  -- لا مفتاح أجنبي على anchor_routine_id
  select count(*) into n from pg_constraint c
    join pg_attribute at on at.attrelid = c.conrelid and at.attnum = any(c.conkey)
   where c.contype = 'f' and c.conrelid = 'public.routines'::regclass and at.attname = 'anchor_routine_id';
  perform p3b_t.check('رابط ناعم: لا FK على anchor_routine_id', n = 0);

  -- معرّف غير موجود مقبول (يتيم؛ المحرك يخفي الرحلة)
  perform p3b_t.accepts('رابط ناعم: anchor_routine_id غير موجود مقبول',
    $q$insert into routines (user_id,title,day_of_week,anchor_routine_id,anchor_side) values ('aaaaaaaa-0000-0000-0000-00000000000a','يتيمة',1,gen_random_uuid(),'before')$q$);

  -- الحذف الفعلي للروتين الرئيسي لا يحذف رحلاته ولا يفرّغ ارتباطها (تبقى يتيمة)
  delete from routines where id = 'c0000000-0000-0000-0000-00000000000a';
  select count(*) into n from routines
   where id in ('c1000000-0000-0000-0000-00000000000a', 'c2000000-0000-0000-0000-00000000000a')
     and anchor_routine_id = 'c0000000-0000-0000-0000-00000000000a';
  perform p3b_t.check('رابط ناعم: حذف الرئيسي لا يمسّ رحلتيه (تبقيان يتيمتين)', n = 2);

  -- الحذف الناعم للرئيسي (ما يفعله التطبيق) لا يغيّر الرحلتين في القاعدة
  insert into routines (id, user_id, title, kind, day_of_week, days_mask, start_mode, start_time, end_mode, end_time)
    values ('c0000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'الدوام الجامعي', 'university', 1, 65, 'fixed', '08:35', 'fixed', '13:30');
  update routines set deleted_at = now() where id = 'c0000000-0000-0000-0000-00000000000a';
  select count(*) into n from routines where id = 'c1000000-0000-0000-0000-00000000000a' and deleted_at is null;
  perform p3b_t.check('الحذف الناعم للرئيسي لا يحذف الرحلتين تلقائياً (التطبيق يحذفها معه)', n = 1);
  update routines set deleted_at = null where id = 'c0000000-0000-0000-0000-00000000000a';
end $$;

-- ───────────── 6) تلاقي القيد مع قيود 0008 (كلاهما يعمل على routines) ─────────────
do $$
declare
  A constant text := 'aaaaaaaa-0000-0000-0000-00000000000a';
  anc constant text := 'c0000000-0000-0000-0000-00000000000a';
begin
  perform p3b_t.accepts('رحلة بحدود 0008 القصوى مقبولة (days_mask=127, margin_min=60, overrides)',
    format('insert into routines (user_id,title,day_of_week,days_mask,margin_min,day_overrides,anchor_routine_id,anchor_side) values (%L,''x'',1,127,60,%L::jsonb,%L,''before'')',
           A, '{"5":{"active":false,"duration_min":150}}', anc));
  perform p3b_t.accepts('رحلة بـ days_mask = 0 و margin_min = 0 مقبولة',
    format('insert into routines (user_id,title,day_of_week,days_mask,margin_min,anchor_routine_id,anchor_side) values (%L,''x'',1,0,0,%L,''after'')', A, anc));
  perform p3b_t.rejects('رحلة صحيحة الارتباط لكن days_mask = 128 مرفوضة (قيد 0008)',
    format('insert into routines (user_id,title,day_of_week,days_mask,anchor_routine_id,anchor_side) values (%L,''x'',1,128,%L,''before'')', A, anc));
  perform p3b_t.rejects('رحلة صحيحة الارتباط لكن margin_min = 61 مرفوضة (قيد 0008)',
    format('insert into routines (user_id,title,day_of_week,margin_min,anchor_routine_id,anchor_side) values (%L,''x'',1,61,%L,''before'')', A, anc));
  perform p3b_t.rejects('رحلة صحيحة الارتباط لكن day_overrides = [] مرفوضة (قيد 0008)',
    format('insert into routines (user_id,title,day_of_week,day_overrides,anchor_routine_id,anchor_side) values (%L,''x'',1,''[]'',%L,''before'')', A, anc));
  perform p3b_t.rejects('أعمدة 0008 صحيحة لكن anchor_side خاطئ مرفوضة (قيد 0009)',
    format('insert into routines (user_id,title,day_of_week,days_mask,margin_min,anchor_routine_id,anchor_side) values (%L,''x'',1,65,10,%L,''middle'')', A, anc));
end $$;

-- ───────────── 7) RLS على الأعمدة الجديدة ─────────────
do $$
declare
  n int; ok boolean;
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
  leg constant uuid := 'c1000000-0000-0000-0000-00000000000a';
  anc constant uuid := 'c0000000-0000-0000-0000-00000000000a';
begin
  perform p3b_t.login(B);
  execute 'set local role authenticated';

  select count(*) into n from routines where id = leg;
  perform p3b_t.check('RLS: B لا يقرأ رحلة A المرتبطة', n = 0);
  select count(*) into n from routines where user_id = A and anchor_routine_id is not null;
  perform p3b_t.check('RLS: B لا يرى أي anchor_routine_id لـ A', n = 0);
  -- (صفوف B نفسه قد تشير إلى معرّف روتين A لأن الرابط ناعم؛ المهم ألا يرى صفوف غيره)
  select count(*) into n from routines where anchor_routine_id = anc and user_id <> B;
  perform p3b_t.check('RLS: B لا يعثر على رحلات روتين A بالإشارة إليه', n = 0);

  update routines set anchor_side = 'after' where id = leg;
  get diagnostics n = row_count;
  perform p3b_t.check('RLS: B لا يعدّل ارتباط رحلة A', n = 0);
  update routines set anchor_routine_id = null, anchor_side = null where id = leg;
  get diagnostics n = row_count;
  perform p3b_t.check('RLS: B لا يفكّ ارتباط رحلة A', n = 0);

  ok := false;
  begin
    insert into routines (user_id, title, day_of_week, anchor_routine_id, anchor_side) values (A, 'اختراق', 1, anc, 'before');
  exception when insufficient_privilege then ok := true; end;
  perform p3b_t.check('RLS: B لا يدرج رحلة مرتبطة باسم A', ok);

  -- ضوابط إيجابية
  insert into routines (id, user_id, title, kind, day_of_week, anchor_routine_id, anchor_side, duration_min, end_mode, start_mode)
    values ('c9000000-0000-0000-0000-00000000000b', B, 'رحلة B', 'commute', 1, 'c8000000-0000-0000-0000-00000000000b', 'before', 30, 'duration', 'after_previous');
  perform p3b_t.check('RLS: B يدرج رحلة مرتبطة لنفسه (ضابط إيجابي)', true);
  update routines set anchor_side = 'after' where id = 'c9000000-0000-0000-0000-00000000000b';
  get diagnostics n = row_count;
  perform p3b_t.check('RLS: B يعدّل ارتباط رحلته (ضابط إيجابي)', n = 1);

  execute 'reset role';
  execute 'set local role anon';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
  n := 0;
  begin select count(*) into n from routines where anchor_routine_id is not null;
  exception when insufficient_privilege then n := 0; end;
  perform p3b_t.check('RLS: anon لا يقرأ routines.anchor_routine_id', n = 0);
  execute 'reset role';

  select count(*) into n from routines where id = leg and anchor_routine_id = anc and anchor_side = 'before';
  perform p3b_t.check('RLS: رحلة A لم تتغيّر', n = 1);
end $$;

-- ───────────── 8) المزامنة: تعديل الارتباط يرفع updated_at ─────────────
do $$
declare
  old constant timestamptz := '2020-01-01 00:00:00+00';
  ts timestamptz;
begin
  alter table routines disable trigger user;
  update routines set updated_at = old where id = 'c1000000-0000-0000-0000-00000000000a';
  alter table routines enable trigger user;

  perform p3b_t.login('aaaaaaaa-0000-0000-0000-00000000000a');
  execute 'set local role authenticated';
  update routines set anchor_side = 'after' where id = 'c1000000-0000-0000-0000-00000000000a';
  select updated_at into ts from routines where id = 'c1000000-0000-0000-0000-00000000000a';
  perform p3b_t.check('المزامنة: تعديل anchor_side يرفع updated_at', ts > old and ts = now());
  execute 'reset role';
end $$;

-- ───────────── 9) الهيكل (يطابق العقد §1/§3b) ─────────────
do $$
declare n int; def text;
begin
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'routines' and column_name = 'anchor_routine_id'
     and data_type = 'uuid' and is_nullable = 'YES' and column_default is null;
  perform p3b_t.check('الهيكل: routines.anchor_routine_id (uuid, nullable, بلا افتراضي)', n = 1);
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'routines' and column_name = 'anchor_side'
     and data_type = 'text' and is_nullable = 'YES' and column_default is null;
  perform p3b_t.check('الهيكل: routines.anchor_side (text, nullable, بلا افتراضي)', n = 1);

  select pg_get_constraintdef(oid) into def from pg_constraint
   where conname = 'routines_p3b_check' and conrelid = 'public.routines'::regclass;
  perform p3b_t.check('الهيكل: القيد routines_p3b_check موجود', def is not null);
  perform p3b_t.check('الهيكل: القيد يذكر before/after والمقارنة بـ id', def like '%before%' and def like '%after%' and def like '%anchor_routine_id%');
  select count(*) into n from pg_constraint where conname = 'routines_p3_check' and conrelid = 'public.routines'::regclass;
  perform p3b_t.check('الهيكل: قيد 0008 routines_p3_check ما زال موجوداً', n = 1);
  select count(*) into n from pg_policies where schemaname = 'public' and tablename = 'routines' and roles = array['authenticated']::name[];
  perform p3b_t.check('الهيكل: routines ما زالت أربع سياسات authenticated', n = 4);
end $$;

do $$
declare total int; failed int;
begin
  select count(*), count(*) filter (where not ok) into total, failed from p3b_t.results;
  if failed > 0 then raise exception 'PHASE3B: % فحص فاشل من %', failed, total; end if;
  raise notice 'PHASE3B: نجحت كل الفحوص (%)', total;
end $$;

rollback;
