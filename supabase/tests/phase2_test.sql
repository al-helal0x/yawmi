-- اختبارات المرحلة 2 (migration 0007): أعمدة النوم المستهدف، ربط الأحداث بالصلاة، تذكير الأفكار بالصلاة.
--   1) القيم الافتراضية  2) رفض القيم الخاطئة وقبول الصحيحة  3) RLS على الأعمدة الجديدة  4) المزامنة  5) هيكل القيود
-- التشغيل: psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase2_test.sql   (داخل معاملة تُلغى)

begin;

create schema p2_t;
grant usage on schema p2_t to anon, authenticated;
create table p2_t.results (name text, ok boolean);
grant all on p2_t.results to anon, authenticated;

create function p2_t.check(name text, cond boolean) returns void
language plpgsql as $$
begin
  insert into p2_t.results values (name, coalesce(cond, false));
  if not coalesce(cond, false) then raise exception 'PHASE2 FAIL: %', name; end if;
end $$;
grant execute on function p2_t.check(text, boolean) to anon, authenticated;

-- يجب أن يرفع العبارة check_violation (قيمة خاطئة)
create function p2_t.rejects(name text, stmt text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when check_violation then
    perform p2_t.check(name, true);
    return;
  end;
  perform p2_t.check(name || ' (قُبلت قيمة خاطئة!)', false);
end $$;

-- يجب أن تنجح العبارة
create function p2_t.accepts(name text, stmt text) returns void language plpgsql as $$
begin
  execute stmt;
  perform p2_t.check(name, true);
end $$;

create function p2_t.login(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function p2_t.login(uuid) to anon, authenticated;

-- ───────────── تجهيز: مستخدمان، وصفوف A تحمل الحقول الجديدة ─────────────
insert into auth.users (id, email) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'a@test.local'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'b@test.local');

update user_settings set target_bedtime = '23:00', target_wake_time = '05:30'
 where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';

insert into events (id, user_id, title, kind, starts_at, ends_at, anchor_prayer, anchor_offset_min) values
  ('e0000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'درس بعد الفجر', 'other',
   '2026-11-15 02:25+00', '2026-11-15 03:25+00', 'fajr', 15),
  ('e0000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-00000000000b', 'حدث B', 'other',
   '2026-11-15 12:00+00', '2026-11-15 13:00+00', 'maghrib', -30);

insert into ideas (id, user_id, title, kind, remind_prayer, remind_offset_min, remind_date) values
  ('10000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'مهمة A', 'task', 'fajr', 0, '2026-11-16'),
  ('10000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-00000000000b', 'مهمة B', 'task', 'isha', 10, '2026-11-16');

-- ───────────── 1) القيم الافتراضية ─────────────
do $$
declare s user_settings; e events; i ideas;
begin
  select * into s from user_settings where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b';
  perform p2_t.check('الافتراضي: bedtime_tolerance_min = 30', s.bedtime_tolerance_min = 30);
  perform p2_t.check('الافتراضي: wake_tolerance_min = 30', s.wake_tolerance_min = 30);
  perform p2_t.check('الافتراضي: target_bedtime = null', s.target_bedtime is null);
  perform p2_t.check('الافتراضي: target_wake_time = null', s.target_wake_time is null);

  -- حدث وفكرة بلا الحقول الجديدة (كما يرسلها عميل قديم/ملف v1)
  insert into events (user_id, title, starts_at, ends_at)
    values ('bbbbbbbb-0000-0000-0000-00000000000b', 'قديم', '2026-11-20 08:00+00', '2026-11-20 09:00+00') returning * into e;
  perform p2_t.check('الافتراضي: events.anchor_prayer = null', e.anchor_prayer is null);
  perform p2_t.check('الافتراضي: events.anchor_offset_min = 0', e.anchor_offset_min = 0);

  insert into ideas (user_id, title) values ('bbbbbbbb-0000-0000-0000-00000000000b', 'قديمة') returning * into i;
  perform p2_t.check('الافتراضي: ideas.remind_prayer = null', i.remind_prayer is null);
  perform p2_t.check('الافتراضي: ideas.remind_offset_min = 0', i.remind_offset_min = 0);
  perform p2_t.check('الافتراضي: ideas.remind_date = null', i.remind_date is null);
end $$;

-- ───────────── 2) رفض الخاطئ وقبول الصحيح ─────────────
do $$
declare
  B constant text := 'bbbbbbbb-0000-0000-0000-00000000000b';
  v text;
  ev constant text := $q$insert into events (user_id,title,starts_at,ends_at,anchor_prayer,anchor_offset_min) values ('bbbbbbbb-0000-0000-0000-00000000000b','x','2026-11-21 08:00+00','2026-11-21 09:00+00','dhuhr',%s)$q$;
  idea constant text := $q$insert into ideas (user_id,title,remind_prayer,remind_offset_min) values ('bbbbbbbb-0000-0000-0000-00000000000b','x','asr',%s)$q$;
begin
  -- target_bedtime / target_wake_time: HH:MM فقط
  foreach v in array array['25:99','24:00','23:60','7:30','0730','23:00:00','abc',''] loop
    perform p2_t.rejects('يرفض target_bedtime = ''' || v || '''',
      format('update user_settings set target_bedtime = %L where user_id = %L', v, B));
    perform p2_t.rejects('يرفض target_wake_time = ''' || v || '''',
      format('update user_settings set target_wake_time = %L where user_id = %L', v, B));
  end loop;
  foreach v in array array['00:00','05:30','23:00','23:59'] loop
    perform p2_t.accepts('يقبل target_bedtime = ' || v,
      format('update user_settings set target_bedtime = %L where user_id = %L', v, B));
    perform p2_t.accepts('يقبل target_wake_time = ' || v,
      format('update user_settings set target_wake_time = %L where user_id = %L', v, B));
  end loop;
  perform p2_t.accepts('يقبل target_bedtime = null',
    format('update user_settings set target_bedtime = null, target_wake_time = null where user_id = %L', B));

  -- السماحية 5..180
  foreach v in array array['2','4','181','0','-10','1000'] loop
    perform p2_t.rejects('يرفض bedtime_tolerance_min = ' || v,
      format('update user_settings set bedtime_tolerance_min = %s where user_id = %L', v, B));
    perform p2_t.rejects('يرفض wake_tolerance_min = ' || v,
      format('update user_settings set wake_tolerance_min = %s where user_id = %L', v, B));
  end loop;
  foreach v in array array['5','30','180'] loop
    perform p2_t.accepts('يقبل bedtime_tolerance_min = ' || v,
      format('update user_settings set bedtime_tolerance_min = %s where user_id = %L', v, B));
    perform p2_t.accepts('يقبل wake_tolerance_min = ' || v,
      format('update user_settings set wake_tolerance_min = %s where user_id = %L', v, B));
  end loop;

  -- إزاحة الصلاة -720..720 (events و ideas)
  foreach v in array array['5000','721','-721','-5000'] loop
    perform p2_t.rejects('يرفض events.anchor_offset_min = ' || v, format(ev, v));
    perform p2_t.rejects('يرفض ideas.remind_offset_min = ' || v, format(idea, v));
  end loop;
  foreach v in array array['0','-30','15','720','-720'] loop
    perform p2_t.accepts('يقبل events.anchor_offset_min = ' || v, format(ev, v));
    perform p2_t.accepts('يقبل ideas.remind_offset_min = ' || v, format(idea, v));
  end loop;

  -- التحديث يخضع للقيود نفسها
  perform p2_t.rejects('UPDATE: anchor_offset_min = 5000 مرفوض',
    format('update events set anchor_offset_min = 5000 where user_id = %L', B));
  perform p2_t.rejects('UPDATE: remind_offset_min = -5000 مرفوض',
    format('update ideas set remind_offset_min = -5000 where user_id = %L', B));

  -- أسماء الصلوات: الستة تُقبل وغيرها يُرفض كقيمة enum
  foreach v in array array['fajr','sunrise','dhuhr','asr','maghrib','isha'] loop
    perform p2_t.accepts('يقبل anchor_prayer = ' || v,
      format('update events set anchor_prayer = %L where user_id = %L', v, B));
    perform p2_t.accepts('يقبل remind_prayer = ' || v,
      format('update ideas set remind_prayer = %L where user_id = %L', v, B));
  end loop;
  begin
    execute format('update events set anchor_prayer = %L where user_id = %L', 'noon', B);
    perform p2_t.check('يرفض anchor_prayer = noon', false);
  exception when invalid_text_representation then
    perform p2_t.check('يرفض anchor_prayer = noon (enum)', true);
  end;
  begin
    execute format('update ideas set remind_prayer = %L where user_id = %L', 'zuhr', B);
    perform p2_t.check('يرفض remind_prayer = zuhr', false);
  exception when invalid_text_representation then
    perform p2_t.check('يرفض remind_prayer = zuhr (enum)', true);
  end;

  -- remind_date تاريخ صالح فقط
  begin
    execute format('update ideas set remind_date = %L where user_id = %L', '2026-02-30', B);
    perform p2_t.check('يرفض remind_date = 2026-02-30', false);
  exception when datetime_field_overflow or invalid_datetime_format then
    perform p2_t.check('يرفض remind_date = 2026-02-30', true);
  end;
end $$;

-- ───────────── 3) RLS على الأعمدة الجديدة ─────────────
do $$
declare
  n int; ok boolean; v text;
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
  ea constant uuid := 'e0000000-0000-0000-0000-00000000000a';
  eb constant uuid := 'e0000000-0000-0000-0000-00000000000b';
  ia constant uuid := '10000000-0000-0000-0000-00000000000a';
  ib constant uuid := '10000000-0000-0000-0000-00000000000b';
begin
  perform p2_t.login(B);
  execute 'set local role authenticated';

  -- قراءة: B لا يرى حقول A الجديدة
  select count(*) into n from user_settings where user_id = A and target_bedtime is not null;
  perform p2_t.check('RLS: B لا يقرأ target_bedtime لدى A', n = 0);
  select count(*) into n from events where id = ea;
  perform p2_t.check('RLS: B لا يقرأ حدث A المرتبط بالصلاة', n = 0);
  select count(*) into n from events where anchor_prayer is not null and user_id = A;
  perform p2_t.check('RLS: B لا يرى أي anchor_prayer لـ A', n = 0);
  select count(*) into n from ideas where id = ia;
  perform p2_t.check('RLS: B لا يقرأ تذكير فكرة A', n = 0);
  select count(*) into n from ideas where remind_prayer is not null and user_id = A;
  perform p2_t.check('RLS: B لا يرى أي remind_prayer لـ A', n = 0);

  -- تعديل: لا يؤثر على صفوف A
  update user_settings set target_bedtime = '01:00', bedtime_tolerance_min = 99 where user_id = A;
  get diagnostics n = row_count;
  perform p2_t.check('RLS: B لا يعدّل إعدادات نوم A', n = 0);
  update events set anchor_prayer = 'isha', anchor_offset_min = 100 where id = ea;
  get diagnostics n = row_count;
  perform p2_t.check('RLS: B لا يعدّل ربط صلاة حدث A', n = 0);
  update ideas set remind_prayer = 'isha', remind_offset_min = 100, remind_date = '2030-01-01' where id = ia;
  get diagnostics n = row_count;
  perform p2_t.check('RLS: B لا يعدّل تذكير فكرة A', n = 0);

  -- إدراج باسم A مرفوض
  ok := false;
  begin
    insert into events (user_id, title, starts_at, ends_at, anchor_prayer, anchor_offset_min)
      values (A, 'اختراق', '2026-11-22 08:00+00', '2026-11-22 09:00+00', 'fajr', 5);
  exception when insufficient_privilege then ok := true; end;
  perform p2_t.check('RLS: B لا يدرج حدثاً مرتبطاً بالصلاة باسم A', ok);
  ok := false;
  begin
    insert into ideas (user_id, title, remind_prayer) values (A, 'اختراق', 'fajr');
  exception when insufficient_privilege then ok := true; end;
  perform p2_t.check('RLS: B لا يدرج فكرة بتذكير باسم A', ok);

  -- ضوابط إيجابية: B يعدّل حقوله الجديدة
  update user_settings set target_bedtime = '22:30', target_wake_time = '04:45' where user_id = B;
  get diagnostics n = row_count;
  perform p2_t.check('RLS: B يعدّل إعدادات نومه (ضابط إيجابي)', n = 1);
  update events set anchor_prayer = 'asr', anchor_offset_min = -10 where id = eb;
  get diagnostics n = row_count;
  perform p2_t.check('RLS: B يعدّل ربط صلاة حدثه (ضابط إيجابي)', n = 1);
  update ideas set remind_prayer = 'fajr', remind_offset_min = 5 where id = ib;
  get diagnostics n = row_count;
  perform p2_t.check('RLS: B يعدّل تذكير فكرته (ضابط إيجابي)', n = 1);

  -- anon لا يصل لشيء
  execute 'reset role';
  execute 'set local role anon';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
  n := 0;
  begin
    select count(*) into n from events where anchor_prayer is not null;
  exception when insufficient_privilege then n := 0; end;
  perform p2_t.check('RLS: anon لا يقرأ events.anchor_prayer', n = 0);
  n := 0;
  begin
    select count(*) into n from user_settings where target_bedtime is not null;
  exception when insufficient_privilege then n := 0; end;
  perform p2_t.check('RLS: anon لا يقرأ target_bedtime', n = 0);
  execute 'reset role';

  -- صفوف A سليمة بعد كل المحاولات
  select count(*) into n from user_settings
   where user_id = A and target_bedtime = '23:00' and target_wake_time = '05:30' and bedtime_tolerance_min = 30;
  perform p2_t.check('RLS: إعدادات نوم A لم تتغيّر', n = 1);
  select count(*) into n from events
   where id = ea and anchor_prayer = 'fajr' and anchor_offset_min = 15;
  perform p2_t.check('RLS: حدث A لم يتغيّر', n = 1);
  select count(*) into n from ideas
   where id = ia and remind_prayer = 'fajr' and remind_offset_min = 0 and remind_date = '2026-11-16';
  perform p2_t.check('RLS: فكرة A لم تتغيّر', n = 1);
end $$;

-- ───────────── 4) المزامنة: تغيّر الأعمدة الجديدة يرفع updated_at ─────────────
do $$
declare
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  old constant timestamptz := '2020-01-01 00:00:00+00';
  ts timestamptz;
begin
  alter table events disable trigger user; alter table ideas disable trigger user; alter table user_settings disable trigger user;
  update events set updated_at = old where user_id = A;
  update ideas set updated_at = old where user_id = A;
  update user_settings set updated_at = old where user_id = A;
  alter table events enable trigger user; alter table ideas enable trigger user; alter table user_settings enable trigger user;

  perform p2_t.login(A);
  execute 'set local role authenticated';
  update events set anchor_offset_min = 20 where anchor_prayer = 'fajr';
  update ideas set remind_offset_min = 7 where remind_prayer = 'fajr';
  update user_settings set target_bedtime = '23:15' where user_id = A;

  select updated_at into ts from events where anchor_prayer = 'fajr';
  perform p2_t.check('المزامنة: تعديل anchor_offset_min يرفع updated_at', ts > old and ts = now());
  select updated_at into ts from ideas where remind_prayer = 'fajr';
  perform p2_t.check('المزامنة: تعديل remind_offset_min يرفع updated_at', ts > old and ts = now());
  select updated_at into ts from user_settings where user_id = A;
  perform p2_t.check('المزامنة: تعديل target_bedtime يرفع updated_at', ts > old and ts = now());
  execute 'reset role';
end $$;

-- ───────────── 5) هيكل الأعمدة والقيود (يطابق العقد) ─────────────
do $$
declare r record; n int;
begin
  for r in
    select * from (values
      ('user_settings','target_bedtime','text','YES',null),
      ('user_settings','bedtime_tolerance_min','integer','NO','30'),
      ('user_settings','target_wake_time','text','YES',null),
      ('user_settings','wake_tolerance_min','integer','NO','30'),
      ('events','anchor_prayer','USER-DEFINED','YES',null),
      ('events','anchor_offset_min','integer','NO','0'),
      ('ideas','remind_prayer','USER-DEFINED','YES',null),
      ('ideas','remind_offset_min','integer','NO','0'),
      ('ideas','remind_date','date','YES',null)
    ) as t(tbl, col, typ, nullable, def)
  loop
    select count(*) into n from information_schema.columns
     where table_schema = 'public' and table_name = r.tbl and column_name = r.col
       and data_type = r.typ and is_nullable = r.nullable
       and column_default is not distinct from r.def;
    perform p2_t.check('الهيكل: ' || r.tbl || '.' || r.col || ' (' || r.typ || ', nullable=' || r.nullable || ')', n = 1);
  end loop;

  for r in select * from (values
      ('user_settings','user_settings_p2_check'), ('events','events_anchor_check'), ('ideas','ideas_remind_check')) as t(tbl, c)
  loop
    select count(*) into n from pg_constraint where conname = r.c and conrelid = ('public.' || r.tbl)::regclass;
    perform p2_t.check('الهيكل: القيد ' || r.c || ' موجود', n = 1);
  end loop;

  -- لم تُضف سياسات جديدة تفتح الوصول: ما زالت أربع سياسات authenticated لكل جدول
  for r in select unnest(array['user_settings','events','ideas']) as t loop
    select count(*) into n from pg_policies
     where schemaname = 'public' and tablename = r.t and roles = array['authenticated']::name[];
    perform p2_t.check('الهيكل: ' || r.t || ' ما زالت أربع سياسات authenticated', n = 4);
  end loop;
end $$;

do $$
declare total int; failed int;
begin
  select count(*), count(*) filter (where not ok) into total, failed from p2_t.results;
  if failed > 0 then raise exception 'PHASE2: % فحص فاشل من %', failed, total; end if;
  raise notice 'PHASE2: نجحت كل الفحوص (%)', total;
end $$;

rollback;
