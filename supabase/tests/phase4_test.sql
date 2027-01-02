-- اختبار هجرة المرحلة 4 (0011): إعدادات الصلاة وعلامة المسجد (contracts/phase4_prayer.md §1).
--   user_settings.prayer_settings jsonb  : NULL (كتل الصلاة المولَّدة معطَّلة) أو كائن JSON فقط  [القيد user_settings_prayer_check]
--   places.prayer_venue text             : NULL أو mosque_home | mosque_campus | mosque_travel     [القيد places_prayer_venue_check]
--   لا جدول جديد ولا عمود prayer_observations: سجل القياس محلي في الهاتف فقط ولا يُزامَن ولا يُصدَّر من الخادم.
--   + الصفوف القديمة لا تنكسر، RLS، المزامنة (updated_at والسحب التزايدي)، الهيكل.
-- التشغيل: psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase4_test.sql   (داخل معاملة تُلغى)

begin;

create schema p4_t;
grant usage on schema p4_t to anon, authenticated;
create table p4_t.results (name text, ok boolean);
grant all on p4_t.results to anon, authenticated;

create function p4_t.check(name text, cond boolean) returns void
language plpgsql as $$
begin
  insert into p4_t.results values (name, coalesce(cond, false));
  if not coalesce(cond, false) then raise exception 'PHASE4 FAIL: %', name; end if;
end $$;
grant execute on function p4_t.check(text, boolean) to anon, authenticated;

-- يجب أن يرفض القيد (check_violation) وإلا فالفحص فاشل
create function p4_t.rejects(name text, stmt text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when check_violation then
    perform p4_t.check(name, true);
    return;
  end;
  perform p4_t.check(name || ' (قُبلت قيمة خاطئة!)', false);
end $$;

create function p4_t.accepts(name text, stmt text) returns void language plpgsql as $$
begin
  execute stmt;
  perform p4_t.check(name, true);
end $$;

create function p4_t.login(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function p4_t.login(uuid) to anon, authenticated;

-- يُرجع updated_at لصف إلى تاريخ قديم دون تفعيل المشغّل (كما يفعل sync_test.sql) كي نرى أثر التعديل التالي
create function p4_t.age(t text, rid uuid) returns void language plpgsql security definer as $$
begin
  execute format('alter table %I disable trigger user', t);
  execute format('update %I set updated_at = %L where id = $1', t, '2020-01-01 00:00:00+00'::timestamptz) using rid;
  execute format('alter table %I enable trigger user', t);
end $$;
grant execute on function p4_t.age(text, uuid) to authenticated;

-- كل صفوف الجدول دفعة واحدة
create function p4_t.age_all(t text) returns void language plpgsql security definer as $$
begin
  execute format('alter table %I disable trigger user', t);
  execute format('update %I set updated_at = %L', t, '2020-01-01 00:00:00+00'::timestamptz);
  execute format('alter table %I enable trigger user', t);
end $$;

-- ───────────── تجهيز: مستخدمان (المشغّل 0004 ينشئ صف user_settings لكل منهما) ومكانان لـ A ─────────────
insert into auth.users (id, email) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'a@test.local'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'b@test.local');

insert into places (id, user_id, name, kind, latitude, longitude) values
  ('a1000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'البيت', 'home', 1, 1),
  ('a2000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'مسجد الجامعة', 'other', 2, 2),
  ('b1000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-00000000000b', 'مكان B', 'other', 3, 3);

-- ───────────── 1) prayer_settings: NULL أو كائن فقط ─────────────
do $$
declare
  A constant text := 'aaaaaaaa-0000-0000-0000-00000000000a';
  v text; n int; got jsonb;
  upd constant text := 'update user_settings set prayer_settings = %L::jsonb where user_id = ' || quote_literal('aaaaaaaa-0000-0000-0000-00000000000a');
begin
  -- الافتراضي: صف user_settings المُنشأ تلقائياً يحمل NULL (= كتل الصلاة المولَّدة معطَّلة)
  select count(*) into n from user_settings where user_id = A::uuid and prayer_settings is null;
  perform p4_t.check('الافتراضي: prayer_settings = NULL للمستخدم الجديد', n = 1);

  -- قيم مقبولة: NULL ثم كائن (فارغ، واقعي، متداخل، بمفاتيح غير متوقعة)
  perform p4_t.accepts('UPDATE: NULL مقبولة', format('update user_settings set prayer_settings = null where user_id = %L', A));
  foreach v in array array[
    '{}',
    '{"enabled":{"fajr":true,"dhuhr":true,"asr":true,"maghrib":true,"isha":true}}',
    '{"venues":{"mosque_home":{"prep_min":5,"walk_min":6,"prayer_min":12,"return_min":6}},"iqama_offset_min":{"dhuhr":15},"jumuah":{"prep_min":10,"walk_min":10,"prayer_min":45,"return_min":10,"iqama_offset_min":30},"venue_overrides":[{"days":[1,3],"prayers":["dhuhr"],"venue":"mosque_campus"}]}',
    '{"مفتاح_مستقبلي":{"x":[1,2,3]}}'
  ] loop
    perform p4_t.accepts('UPDATE: كائن مقبول ' || left(v, 40), format(upd, v));
  end loop;

  -- الكائن يُحفظ كما هو (وليس NULL)، والكائن الفارغ يبقى كائناً فارغاً لا NULL
  perform p4_t.accepts('UPDATE: كائن فارغ', format(upd, '{}'));
  select prayer_settings into got from user_settings where user_id = A::uuid;
  perform p4_t.check('الكائن الفارغ {} يبقى {} ولا يتحول إلى NULL', got = '{}'::jsonb and got is not null);
  perform p4_t.accepts('UPDATE: كائن واقعي', format(upd, '{"venue_overrides":[{"days":[5],"prayers":["dhuhr"],"venue":"mosque_home"}]}'));
  select prayer_settings into got from user_settings where user_id = A::uuid;
  perform p4_t.check('الكائن يُحفظ حرفياً (مصفوفة داخل كائن مقبولة)',
    got = '{"venue_overrides":[{"days":[5],"prayers":["dhuhr"],"venue":"mosque_home"}]}'::jsonb
    and jsonb_typeof(got -> 'venue_overrides') = 'array');

  -- قيم مرفوضة: مصفوفة، نص، رقم، منطقي، و JSON null الحرفي (ليس NULL في SQL)
  foreach v in array array['[]', '[1,2]', '[{"a":1}]', '"نص"', '"{}"', '""', '0', '5', '-1.5', 'true', 'false', 'null'] loop
    perform p4_t.rejects('UPDATE: يرفض prayer_settings = ' || v, format(upd, v));
  end loop;

  -- INSERT يخضع للقيد نفسه (نحذف صف A مؤقتاً ثم نعيد إدراجه؛ كله داخل المعاملة الملغاة)
  delete from user_settings where user_id = A::uuid;
  perform p4_t.rejects('INSERT: يرفض مصفوفة', format('insert into user_settings (user_id, prayer_settings) values (%L, %L::jsonb)', A, '[]'));
  perform p4_t.rejects('INSERT: يرفض نصاً',   format('insert into user_settings (user_id, prayer_settings) values (%L, %L::jsonb)', A, '"x"'));
  perform p4_t.rejects('INSERT: يرفض رقماً',  format('insert into user_settings (user_id, prayer_settings) values (%L, %L::jsonb)', A, '7'));
  perform p4_t.accepts('INSERT: يقبل كائناً',  format('insert into user_settings (user_id, prayer_settings) values (%L, %L::jsonb)', A, '{"enabled":{"fajr":false}}'));
  delete from user_settings where user_id = A::uuid;
  perform p4_t.accepts('INSERT: يقبل NULL صريحة', format('insert into user_settings (user_id, prayer_settings) values (%L, null)', A));

  -- ما يرسله PostgREST لمفتاح null في JSON هو NULL في SQL (لا JSON null) فيُقبل
  perform p4_t.accepts('عميل يرسل {"prayer_settings": null} فيصل NULL مقبولة',
    format($q$update user_settings set prayer_settings = (jsonb_populate_record(null::user_settings, '{"prayer_settings": null}')).prayer_settings where user_id = %L$q$, A));
  select count(*) into n from user_settings where user_id = A::uuid and prayer_settings is null;
  perform p4_t.check('… وتبقى NULL في SQL (وليست JSON null)', n = 1);
end $$;

-- ───────────── 2) prayer_venue: NULL والقيم الثلاث فقط ─────────────
do $$
declare
  A constant text := 'aaaaaaaa-0000-0000-0000-00000000000a';
  v text; n int; ok boolean;
  upd constant text := $q$update places set prayer_venue = %L where id = 'a2000000-0000-0000-0000-00000000000a'$q$;
  ins constant text := $q$insert into places (user_id, name, latitude, longitude, prayer_venue) values ('aaaaaaaa-0000-0000-0000-00000000000a','x',1,1,%L)$q$;
begin
  select count(*) into n from places where id in ('a1000000-0000-0000-0000-00000000000a', 'a2000000-0000-0000-0000-00000000000a') and prayer_venue is null;
  perform p4_t.check('الافتراضي: prayer_venue = NULL لمكانين أُدرجا دون ذكرها', n = 2);

  foreach v in array array['mosque_home', 'mosque_campus', 'mosque_travel'] loop
    perform p4_t.accepts('INSERT: يقبل prayer_venue = ' || v, format(ins, v));
    perform p4_t.accepts('UPDATE: يقبل prayer_venue = ' || v, format(upd, v));
  end loop;
  perform p4_t.accepts('INSERT: يقبل NULL', 'insert into places (user_id, name, latitude, longitude, prayer_venue) values (''aaaaaaaa-0000-0000-0000-00000000000a'',''x'',1,1,null)');
  perform p4_t.accepts('UPDATE: تفريغ العلامة إلى NULL', format('update places set prayer_venue = null where id = %L', 'a2000000-0000-0000-0000-00000000000a'));

  -- مرفوضة: كل ما سوى القيم الثلاث بالضبط (بما فيها home و mosque وتباين الحالة والمسافات والفارغ)
  foreach v in array array['home', 'mosque', 'Mosque_Home', 'MOSQUE_HOME', 'mosque_Campus', ' mosque_home', 'mosque_home ',
                           'mosque-home', 'mosque_home2', 'mosque_travel_', 'mosque_work', 'campus', 'travel', 'work',
                           'university', 'other', 'masjid', '', ' ', '0', 'null', 'NULL'] loop
    perform p4_t.rejects('INSERT: يرفض prayer_venue = ''' || v || '''', format(ins, v));
    perform p4_t.rejects('UPDATE: يرفض prayer_venue = ''' || v || '''', format(upd, v));
  end loop;

  -- places.kind لم يتغيّر: «venue» مفهوم مستقل عن place_kind (لا قيمة mosque في النوع)
  ok := false;
  begin
    insert into places (user_id, name, kind, latitude, longitude) values (A::uuid, 'x', 'mosque', 1, 1);
  exception when invalid_text_representation then ok := true; end;
  perform p4_t.check('places.kind لم يتغيّر: القيمة mosque ليست من place_kind', ok);
  select count(*) into n from pg_enum e join pg_type t on t.oid = e.enumtypid where t.typname = 'place_kind';
  perform p4_t.check('place_kind ما زال 5 قيم', n = 5);

  -- العلامة مستقلة عن النوع: مكان kind=home أو university أو other يقبلها
  perform p4_t.accepts('علامة المسجد مع kind = home مقبولة',
    $q$update places set prayer_venue = 'mosque_home' where id = 'a1000000-0000-0000-0000-00000000000a'$q$);
  perform p4_t.accepts('علامة المسجد مع kind = other مقبولة',
    $q$update places set prayer_venue = 'mosque_campus' where id = 'a2000000-0000-0000-0000-00000000000a'$q$);
  update places set prayer_venue = null where id = 'a1000000-0000-0000-0000-00000000000a';   -- نعيد البيت بلا علامة
end $$;

-- ───────────── 3) الأعمدة الجديدة لا تكسر الصفوف القديمة ─────────────
do $$
declare
  C constant uuid := 'cccccccc-0000-0000-0000-00000000000c';
  s user_settings; p places; n int; pid uuid := 'c1000000-0000-0000-0000-00000000000c'; v text;
begin
  insert into auth.users (id, email) values (C, 'c@test.local');
  select * into s from user_settings where user_id = C;
  perform p4_t.check('مستخدم جديد: صف user_settings أُنشئ تلقائياً', s.id is not null);
  perform p4_t.check('مستخدم جديد: prayer_settings = NULL', s.prayer_settings is null);

  -- إدراج user_settings بقائمة أعمدة قديمة لا تذكر العمود الجديد
  delete from user_settings where user_id = C;
  insert into user_settings (user_id, display_name, locale, timezone) values (C, 'قديم', 'ar', 'Asia/Riyadh') returning * into s;
  perform p4_t.check('صف user_settings بقائمة أعمدة قديمة يُقبل ويعطي prayer_settings = NULL', s.prayer_settings is null and s.display_name = 'قديم');

  -- مكان بقائمة أعمدة قديمة
  insert into places (id, user_id, name, kind, latitude, longitude, radius_m) values (pid, C, 'قديم', 'home', 1, 1, 150) returning * into p;
  perform p4_t.check('مكان بقائمة أعمدة قديمة يُقبل ويعطي prayer_venue = NULL', p.prayer_venue is null and p.name = 'قديم');

  -- حمولة عميل قديم لا تعرف العمودين (مفاتيح JSON ناقصة)
  insert into places select * from jsonb_populate_record(null::places,
    jsonb_build_object('id', 'c2000000-0000-0000-0000-00000000000c', 'user_id', C, 'name', 'حمولة قديمة', 'latitude', 5, 'longitude', 5,
                       'kind', 'other', 'radius_m', 150, 'created_at', now(), 'updated_at', now()));
  select count(*) into n from places where id = 'c2000000-0000-0000-0000-00000000000c' and prayer_venue is null;
  perform p4_t.check('حمولة JSON بلا مفتاح prayer_venue تُقبل ويعطي NULL', n = 1);

  -- upsert من عميل قديم (ON CONFLICT يحدّث الأعمدة المرسلة فقط) لا يمسح العلامة التي وضعها عميل أحدث
  update places set prayer_venue = 'mosque_travel' where id = pid;
  insert into places (id, user_id, name, latitude, longitude) values (pid, C, 'اسم جديد من عميل قديم', 1, 1)
    on conflict (id) do update set name = excluded.name;
  select prayer_venue into v from places where id = pid;
  perform p4_t.check('upsert من عميل قديم يحدّث الاسم ولا يمسح prayer_venue', v = 'mosque_travel');

  update user_settings set prayer_settings = '{"enabled":{"fajr":true}}' where user_id = C;
  update user_settings set display_name = 'اسم جديد من عميل قديم' where user_id = C;
  select count(*) into n from user_settings where user_id = C and prayer_settings = '{"enabled":{"fajr":true}}'::jsonb;
  perform p4_t.check('تعديل عميل قديم لعمود آخر لا يمسح prayer_settings', n = 1);

  -- الصفوف القديمة كلها (من seed أو غيره) صالحة للقيدين: لا صف يخالفهما
  select count(*) into n from user_settings where not (prayer_settings is null or jsonb_typeof(prayer_settings) = 'object');
  perform p4_t.check('لا صف user_settings يخالف قيد prayer_settings', n = 0);
  select count(*) into n from places where not (prayer_venue is null or prayer_venue in ('mosque_home', 'mosque_campus', 'mosque_travel'));
  perform p4_t.check('لا صف places يخالف قيد prayer_venue', n = 0);
end $$;

-- ───────────── 4) الحذف الناعم والعلامة ─────────────
do $$
declare n int; v text;
begin
  update places set prayer_venue = 'mosque_home', deleted_at = now() where id = 'a2000000-0000-0000-0000-00000000000a';
  select prayer_venue into v from places where id = 'a2000000-0000-0000-0000-00000000000a';
  perform p4_t.check('الحذف الناعم يحتفظ بـ prayer_venue (القبر يبقى بقيمته)', v = 'mosque_home');
  update places set deleted_at = null, prayer_venue = 'mosque_campus' where id = 'a2000000-0000-0000-0000-00000000000a';
  select count(*) into n from places where id = 'a2000000-0000-0000-0000-00000000000a' and deleted_at is null and prayer_venue = 'mosque_campus';
  perform p4_t.check('الاستعادة تعيد المكان بعلامته', n = 1);
end $$;

-- ───────────── 5) RLS: B لا يرى ولا يعدّل prayer_settings / prayer_venue لـ A ─────────────
do $$
declare
  n int; ok boolean; got jsonb; v text;
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
  pa constant uuid := 'a2000000-0000-0000-0000-00000000000a';
  pb constant uuid := 'b1000000-0000-0000-0000-00000000000b';
  secret constant jsonb := '{"venue_overrides":[{"days":[1],"prayers":["asr"],"venue":"mosque_campus"}]}';
begin
  -- نهيّئ قيماً عند A (بصلاحيات الإدارة، ثم ندخل كـ B)
  update user_settings set prayer_settings = secret where user_id = A;
  update places set prayer_venue = 'mosque_campus', deleted_at = null where id = pa;
  update places set prayer_venue = 'mosque_home' where id = pb;
  update user_settings set prayer_settings = '{"enabled":{"isha":false}}' where user_id = B;

  perform p4_t.login(B);
  execute 'set local role authenticated';

  -- القراءة
  select count(*) into n from user_settings where user_id = A;
  perform p4_t.check('RLS: B لا يرى صف user_settings لـ A', n = 0);
  select count(*) into n from user_settings where prayer_settings is not null and user_id <> B;
  perform p4_t.check('RLS: B لا يرى prayer_settings لأي مستخدم آخر', n = 0);
  select count(*) into n from user_settings where prayer_settings = secret;
  perform p4_t.check('RLS: B لا يعثر على إعدادات A بقيمتها', n = 0);
  select count(*) into n from user_settings where prayer_settings ? 'venue_overrides';
  perform p4_t.check('RLS: B لا يعثر على إعدادات A بمفتاحها', n = 0);
  select count(*) into n from places where user_id = A;
  perform p4_t.check('RLS: B لا يرى أي مكان لـ A', n = 0);
  select count(*) into n from places where prayer_venue = 'mosque_campus';
  perform p4_t.check('RLS: B لا يعثر على علامة A (mosque_campus)', n = 0);
  select count(*) into n from places where id = pa;
  perform p4_t.check('RLS: B لا يقرأ مكان A بمعرّفه', n = 0);

  -- التعديل
  update user_settings set prayer_settings = null where user_id = A;
  get diagnostics n = row_count;
  perform p4_t.check('RLS: B لا يفرّغ prayer_settings لـ A (تعطيل كتل الصلاة عنه)', n = 0);
  update user_settings set prayer_settings = '{"enabled":{"fajr":false}}' where user_id = A;
  get diagnostics n = row_count;
  perform p4_t.check('RLS: B لا يعدّل prayer_settings لـ A', n = 0);
  update places set prayer_venue = 'mosque_travel' where id = pa;
  get diagnostics n = row_count;
  perform p4_t.check('RLS: B لا يعدّل prayer_venue لمكان A', n = 0);
  update places set prayer_venue = null where user_id = A;
  get diagnostics n = row_count;
  perform p4_t.check('RLS: B لا يمسح علامة مكان A', n = 0);
  delete from places where id = pa;
  get diagnostics n = row_count;
  perform p4_t.check('RLS: B لا يحذف مكان A', n = 0);

  -- نقل صف B إلى A عبر user_id مرفوض (WITH CHECK)
  ok := false;
  begin
    update places set user_id = A where id = pb;
  exception when insufficient_privilege then ok := true; end;
  perform p4_t.check('RLS: B لا ينقل مكانه بعلامته إلى A', ok);

  -- الإدراج باسم A
  ok := false;
  begin
    insert into places (user_id, name, latitude, longitude, prayer_venue) values (A, 'اختراق', 1, 1, 'mosque_home');
  exception when insufficient_privilege then ok := true; end;
  perform p4_t.check('RLS: B لا يدرج مكاناً بعلامة باسم A', ok);

  -- ضوابط إيجابية: B يرى ويعدّل صفوفه
  select prayer_settings into got from user_settings where user_id = B;
  perform p4_t.check('RLS: B يقرأ prayer_settings الخاصة به (ضابط إيجابي)', got = '{"enabled":{"isha":false}}'::jsonb);
  update user_settings set prayer_settings = '{"enabled":{"isha":true}}' where user_id = B;
  get diagnostics n = row_count;
  perform p4_t.check('RLS: B يعدّل prayer_settings الخاصة به (ضابط إيجابي)', n = 1);
  update places set prayer_venue = 'mosque_travel' where id = pb;
  get diagnostics n = row_count;
  perform p4_t.check('RLS: B يعدّل prayer_venue لمكانه (ضابط إيجابي)', n = 1);
  insert into places (user_id, name, latitude, longitude, prayer_venue) values (B, 'مسجد B', 1, 1, 'mosque_home');
  perform p4_t.check('RLS: B يدرج مكاناً بعلامة لنفسه (ضابط إيجابي)', true);

  -- anon لا يقرأ شيئاً
  execute 'reset role';
  execute 'set local role anon';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
  n := 0;
  begin select count(*) into n from user_settings where prayer_settings is not null;
  exception when insufficient_privilege then n := 0; end;
  perform p4_t.check('RLS: anon لا يقرأ user_settings.prayer_settings', n = 0);
  n := 0;
  begin select count(*) into n from places where prayer_venue is not null;
  exception when insufficient_privilege then n := 0; end;
  perform p4_t.check('RLS: anon لا يقرأ places.prayer_venue', n = 0);
  execute 'reset role';

  -- قيم A لم تتغيّر
  select prayer_settings into got from user_settings where user_id = A;
  perform p4_t.check('RLS: prayer_settings لـ A لم تتغيّر', got = secret);
  select prayer_venue into v from places where id = pa;
  perform p4_t.check('RLS: prayer_venue لمكان A لم تتغيّر', v = 'mosque_campus');
  select count(*) into n from places where user_id = A and name = 'اختراق';
  perform p4_t.check('RLS: لا مكان مخترَق أُدرج لـ A', n = 0);

  -- A نفسه يرى ويعدّل (ضابط إيجابي)
  perform p4_t.login(A);
  execute 'set local role authenticated';
  select prayer_settings into got from user_settings where user_id = A;
  perform p4_t.check('RLS: A يقرأ prayer_settings الخاصة به (ضابط إيجابي)', got = secret);
  select prayer_venue into v from places where id = pa;
  perform p4_t.check('RLS: A يقرأ prayer_venue لمكانه (ضابط إيجابي)', v = 'mosque_campus');
  select count(*) into n from places where prayer_venue is not null and user_id <> A;
  perform p4_t.check('RLS: A لا يرى علامات B', n = 0);
  execute 'reset role';
end $$;

-- ───────────── 6) المزامنة: تعديل العمودين يرفع updated_at ويظهر في السحب التزايدي ─────────────
do $$
declare
  old constant timestamptz := '2020-01-01 00:00:00+00';
  cur constant timestamptz := '2020-06-01 00:00:00+00';      -- مؤشر آخر سحب (lastPulledAt)
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
  pa constant uuid := 'a2000000-0000-0000-0000-00000000000a';
  pb constant uuid := 'b1000000-0000-0000-0000-00000000000b';
  sid uuid; sidb uuid;
  ts timestamptz; n int; got jsonb; v text; pulled uuid[];
begin
  select id into sid from user_settings where user_id = A;
  select id into sidb from user_settings where user_id = B;
  -- مشغّل updated_at مفعَّل على الجدولين (قبل أي مساعد قد يعيد تفعيله)
  select count(*) into n from pg_trigger
   where tgname in ('user_settings_set_updated', 'places_set_updated') and not tgisinternal and tgenabled = 'O'
     and tgtype & 2 = 2 and tgtype & 16 = 16;   -- BEFORE + UPDATE
  perform p4_t.check('المزامنة: مشغّل updated_at (BEFORE UPDATE) مفعَّل على user_settings و places', n = 2);

  -- نُقدِّم كل الصفوف إلى تاريخ قديم (الأقسام السابقة أدرجت وعدّلت صفوفاً) كي يكون السحب التزايدي دقيقاً
  perform p4_t.age_all('user_settings');
  perform p4_t.age_all('places');

  perform p4_t.login(A);
  execute 'set local role authenticated';

  -- قبل أي تعديل: الصفوف خارج السحب التزايدي
  select count(*) into n from user_settings where updated_at > cur;
  perform p4_t.check('المزامنة: user_settings القديم خارج السحب قبل التعديل', n = 0);
  select count(*) into n from places where updated_at > cur;
  perform p4_t.check('المزامنة: places القديم خارج السحب قبل التعديل', n = 0);

  -- prayer_settings: تعديل هذا العمود وحده يرفع updated_at ويدخل السحب بقيمته الجديدة
  update user_settings set prayer_settings = '{"enabled":{"dhuhr":false}}' where id = sid;
  select updated_at into ts from user_settings where id = sid;
  perform p4_t.check('المزامنة: تعديل prayer_settings وحده يرفع updated_at', ts > old and ts = now());
  select array_agg(id order by updated_at, id) into pulled from user_settings where updated_at > cur;
  perform p4_t.check('المزامنة: السحب التزايدي يعيد user_settings المعدَّل وحده', pulled = array[sid]);
  select prayer_settings into got from user_settings where updated_at > cur and id = sid;
  perform p4_t.check('المزامنة: الصف المسحوب يحمل prayer_settings الجديدة', got = '{"enabled":{"dhuhr":false}}'::jsonb);

  -- العميل لا يفرض updated_at قديماً
  perform p4_t.age('user_settings', sid);
  update user_settings set prayer_settings = '{"enabled":{"asr":false}}', updated_at = old where id = sid;
  select updated_at into ts from user_settings where id = sid;
  perform p4_t.check('المزامنة: الخادم يتجاهل updated_at المرسل مع prayer_settings', ts = now());

  -- التعطيل (NULL) تغيير يُزامَن أيضاً: يجب أن تصل NULL إلى الأجهزة الأخرى
  perform p4_t.age('user_settings', sid);
  select count(*) into n from user_settings where updated_at > cur and id = sid;
  perform p4_t.check('المزامنة: (تحقق) الصف عاد إلى خارج السحب', n = 0);
  update user_settings set prayer_settings = null where id = sid;
  select updated_at into ts from user_settings where id = sid;
  perform p4_t.check('المزامنة: تفريغ prayer_settings إلى NULL يرفع updated_at', ts = now());
  select count(*) into n from user_settings where updated_at > cur and id = sid and prayer_settings is null;
  perform p4_t.check('المزامنة: السحب يعيد الصف بـ NULL (الجهاز الآخر يعطّل الكتل)', n = 1);

  -- prayer_venue: تعديل هذا العمود وحده يرفع updated_at ويدخل السحب
  update places set prayer_venue = 'mosque_travel' where id = pa;
  select updated_at into ts from places where id = pa;
  perform p4_t.check('المزامنة: تعديل prayer_venue وحده يرفع updated_at', ts > old and ts = now());
  select array_agg(id order by updated_at, id) into pulled from places where updated_at > cur;
  perform p4_t.check('المزامنة: السحب التزايدي يعيد المكان المعدَّل وحده', pulled = array[pa]);
  select prayer_venue into v from places where updated_at > cur and id = pa;
  perform p4_t.check('المزامنة: المكان المسحوب يحمل prayer_venue الجديدة', v = 'mosque_travel');

  update places set prayer_venue = 'mosque_home', updated_at = old where id = pa;
  select updated_at into ts from places where id = pa;
  perform p4_t.check('المزامنة: الخادم يتجاهل updated_at المرسل مع prayer_venue', ts = now());

  -- مسح العلامة (NULL) يُزامَن
  perform p4_t.age('places', pa);
  update places set prayer_venue = null where id = pa;
  select count(*) into n from places where updated_at > cur and id = pa and prayer_venue is null;
  perform p4_t.check('المزامنة: مسح العلامة إلى NULL يظهر في السحب', n = 1);

  -- الحذف الناعم لمكان بعلامة: القبر يظهر في السحب وبعلامته
  perform p4_t.age('places', pa);
  update places set prayer_venue = 'mosque_campus' where id = pa;
  perform p4_t.age('places', pa);
  update places set deleted_at = now() where id = pa;
  select count(*) into n from places where updated_at > cur and id = pa and deleted_at is not null and prayer_venue = 'mosque_campus';
  perform p4_t.check('المزامنة: القبر (حذف ناعم) يظهر في السحب مع علامته', n = 1);
  update places set deleted_at = null where id = pa;

  -- لا تسريب: سحب A لا يحوي أي صف لـ B رغم أنه رُفع في نفس الدورة
  execute 'reset role';
  perform p4_t.login(B);
  execute 'set local role authenticated';
  update user_settings set prayer_settings = '{"enabled":{"maghrib":false}}' where id = sidb;
  update places set prayer_venue = 'mosque_campus' where id = pb;
  execute 'reset role';

  perform p4_t.login(A);
  execute 'set local role authenticated';
  select count(*) into n from user_settings where updated_at > cur and user_id <> A;
  perform p4_t.check('المزامنة: سحب A لا يحوي user_settings لـ B', n = 0);
  select count(*) into n from places where updated_at > cur and user_id <> A;
  perform p4_t.check('المزامنة: سحب A لا يحوي places لـ B', n = 0);
  execute 'reset role';

  -- Realtime والفهرس: الجدولان ما زالا في المنشور وبفهرس (user_id, updated_at) (لم تغيّره 0011)
  select count(*) into n from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename in ('user_settings', 'places');
  perform p4_t.check('المزامنة: user_settings و places ضمن supabase_realtime', n = 2);
  select count(*) into n from pg_indexes where schemaname = 'public' and tablename in ('user_settings', 'places') and indexdef like '%(user_id, updated_at)%';
  perform p4_t.check('المزامنة: فهرس (user_id, updated_at) باقٍ للجدولين', n = 2);
end $$;

-- ───────────── 7) الهيكل (يطابق العقد §1) ─────────────
do $$
declare n int; def text;
begin
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'user_settings' and column_name = 'prayer_settings'
     and data_type = 'jsonb' and is_nullable = 'YES' and column_default is null;
  perform p4_t.check('الهيكل: user_settings.prayer_settings (jsonb, nullable, بلا افتراضي)', n = 1);
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'places' and column_name = 'prayer_venue'
     and data_type = 'text' and is_nullable = 'YES' and column_default is null;
  perform p4_t.check('الهيكل: places.prayer_venue (text, nullable, بلا افتراضي)', n = 1);

  select pg_get_constraintdef(oid) into def from pg_constraint
   where conname = 'user_settings_prayer_check' and conrelid = 'public.user_settings'::regclass and contype = 'c';
  perform p4_t.check('الهيكل: القيد user_settings_prayer_check موجود ويذكر jsonb_typeof و object',
    def is not null and def like '%jsonb_typeof%' and def like '%object%');
  select pg_get_constraintdef(oid) into def from pg_constraint
   where conname = 'places_prayer_venue_check' and conrelid = 'public.places'::regclass and contype = 'c';
  perform p4_t.check('الهيكل: القيد places_prayer_venue_check موجود ويذكر القيم الثلاث',
    def is not null and def like '%mosque_home%' and def like '%mosque_campus%' and def like '%mosque_travel%');

  -- القيود السابقة لم تتأثر
  select count(*) into n from pg_constraint where contype = 'c' and conname in (
    'user_settings_p2_check', 'events_anchor_check', 'ideas_remind_check', 'user_settings_p3_check', 'routines_p3_check', 'routines_p3b_check');
  perform p4_t.check('الهيكل: قيود المراحل 2–3 الستة ما زالت موجودة', n = 6);

  -- سياسات RLS لم تتغيّر (أربع لكل جدول، للمستخدم المسجَّل فقط)
  select count(*) into n from pg_policies where schemaname = 'public' and tablename = 'user_settings' and roles = array['authenticated']::name[];
  perform p4_t.check('الهيكل: user_settings ما زالت أربع سياسات authenticated', n = 4);
  select count(*) into n from pg_policies where schemaname = 'public' and tablename = 'places' and roles = array['authenticated']::name[];
  perform p4_t.check('الهيكل: places ما زالت أربع سياسات authenticated', n = 4);
  select count(*) into n from pg_class where relname in ('user_settings', 'places') and relnamespace = 'public'::regnamespace and relrowsecurity;
  perform p4_t.check('الهيكل: RLS مفعّلة على الجدولين', n = 2);

  -- لا سجل قياس على الخادم: لا جدول ولا عمود prayer_observations (يبقى محلياً في الهاتف)
  select count(*) into n from information_schema.tables where table_schema = 'public' and table_name like '%observation%';
  perform p4_t.check('النطاق: لا جدول observations على الخادم', n = 0);
  select count(*) into n from information_schema.columns where table_schema = 'public' and column_name like '%observation%';
  perform p4_t.check('النطاق: لا عمود observations على الخادم', n = 0);
  select count(*) into n from pg_tables where schemaname = 'public' and tablename not like 'quran\_%' and tablename not like 'habit%' and tablename not like 'step\_%' and tablename <> 'day_changes';
  perform p4_t.check('النطاق: لا جدول جديد (ما زالت 11 جدولاً)', n = 11);
  -- أعمدة الصلاة الجديدة هي هذان فقط: لا عمود مجاور (مثل prayer_obs) على الجدولين
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'places' and column_name like '%prayer%' and column_name <> 'prayer_venue';
  perform p4_t.check('النطاق: places لا يحوي عمود صلاة غير prayer_venue', n = 0);
  select count(*) into n from information_schema.columns
   where table_schema = 'public' and table_name = 'user_settings' and column_name like '%prayer%'
     and column_name not in ('prayer_method', 'prayer_settings', 'bedtime_prayer', 'wake_prayer');
  perform p4_t.check('النطاق: user_settings لا يحوي عمود صلاة جديداً غير prayer_settings', n = 0);
end $$;

-- ───────────── 8) بيانات التجربة (seed.sql): تُفحص فقط إن كان المستخدم التجريبي موجوداً (لا seed على الإنتاج) ─────────────
do $$
declare
  D constant uuid := 'd0000000-0000-4000-8000-000000000001';
  n int; ps jsonb;
begin
  if not exists (select 1 from auth.users where id = D) then
    raise notice 'PHASE4: لا مستخدم تجريبي (بلا seed) — تُتخطّى فحوص البيانات التجريبية';
    return;
  end if;
  select prayer_settings into ps from user_settings where user_id = D;
  perform p4_t.check('seed: prayer_settings للمستخدم التجريبي NULL (كتل الصلاة المولَّدة معطَّلة)', ps is null);
  select count(*) into n from places where user_id = D and prayer_venue is not null;
  perform p4_t.check('seed: مكانان فقط بعلامة مسجد', n = 2);
  select count(*) into n from places where user_id = D and prayer_venue = 'mosque_home' and kind = 'other' and deleted_at is null;
  perform p4_t.check('seed: مكان واحد بعلامة mosque_home (kind = other)', n = 1);
  select count(*) into n from places where user_id = D and prayer_venue = 'mosque_campus' and kind = 'other' and deleted_at is null;
  perform p4_t.check('seed: مكان واحد بعلامة mosque_campus (kind = other)', n = 1);
  select count(*) into n from places where user_id = D and kind in ('home', 'university', 'institute') and prayer_venue is not null;
  perform p4_t.check('seed: أماكن البيت والجامعة والمعهد بلا علامة', n = 0);
  -- لا روتين ولا حدث ولا رحلة يشير إلى المسجدين (لا أثر على المتجهات والعروض القديمة)
  select count(*) into n from places p where p.user_id = D and p.prayer_venue is not null and (
       exists (select 1 from routines r where p.id in (r.place_id, r.from_place_id, r.to_place_id))
    or exists (select 1 from events e where p.id in (e.place_id, e.from_place_id, e.to_place_id))
    or exists (select 1 from trips t where p.id in (t.from_place_id, t.to_place_id)));
  perform p4_t.check('seed: لا مرجع إلى المسجدين من روتين أو حدث أو رحلة', n = 0);
end $$;

do $$
declare total int; failed int;
begin
  select count(*), count(*) filter (where not ok) into total, failed from p4_t.results;
  if failed > 0 then raise exception 'PHASE4: % فحص فاشل من %', failed, total; end if;
  raise notice 'PHASE4: نجحت كل الفحوص (%)', total;
end $$;

rollback;
