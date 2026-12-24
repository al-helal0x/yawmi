-- اختبار هجرة المرحلة 4 / الجولة هـ (0013): الوضع الميداني، الأهداف بالصفحات، تذكير المهام ومجموعتها.
--   الافتراضات، القيود، RLS، المزامنة (updated_at والسحب التزايدي). لا جدول جديد.
-- التشغيل: psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase4e_test.sql   (داخل معاملة تُلغى)

begin;

create schema p4e_t;
grant usage on schema p4e_t to authenticated;
create table p4e_t.results (name text, ok boolean);
grant all on p4e_t.results to authenticated;

create function p4e_t.check(name text, cond boolean) returns void
language plpgsql as $$
begin
  insert into p4e_t.results values (name, coalesce(cond, false));
  if not coalesce(cond, false) then raise exception 'PHASE4E FAIL: %', name; end if;
end $$;
grant execute on function p4e_t.check(text, boolean) to authenticated;

-- يجب أن يرفض القيد (check_violation) وإلا فالفحص فاشل
create function p4e_t.rejects(name text, stmt text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when check_violation then
    perform p4e_t.check(name, true);
    return;
  end;
  perform p4e_t.check(name || ' (قُبلت قيمة خاطئة!)', false);
end $$;

-- يجب أن يُقبل الأمر وأن يمسّ صفاً واحداً بالضبط
create function p4e_t.accepts(name text, stmt text) returns void language plpgsql as $$
declare n int;
begin
  execute stmt;
  get diagnostics n = row_count;
  perform p4e_t.check(name, n = 1);
end $$;

create function p4e_t.login(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function p4e_t.login(uuid) to authenticated;

-- يُرجع updated_at لصف إلى تاريخ قديم دون تفعيل المشغّل (كما يفعل sync_test.sql)
create function p4e_t.age(t text, rid uuid) returns void language plpgsql security definer as $$
begin
  execute format('alter table public.%I disable trigger user', t);
  execute format('update public.%I set updated_at = %L where id = $1', t, '2020-01-01 00:00:00+00') using rid;
  execute format('alter table public.%I enable trigger user', t);
end $$;
grant execute on function p4e_t.age(text, uuid) to authenticated;

-- ───────────── تجهيز: مستخدمان (المشغّل 0004 ينشئ صف user_settings لكل منهما) ─────────────
-- الصفوف تُدرَج بقائمة أعمدة ما قبل 0013 (كما يفعل عميل قديم)
insert into auth.users (id, email) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'a@test.local'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'b@test.local');

insert into goals (id, user_id, title) values
  ('a1000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'هدف A'),
  ('b1000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-00000000000b', 'هدف B');
insert into activities (id, user_id, title, started_at) values
  ('a2000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'نشاط A', '2026-12-21 10:00+00'),
  ('b2000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-00000000000b', 'نشاط B', '2026-12-21 10:00+00');
insert into ideas (id, user_id, title) values
  ('a3000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'مهمة A'),
  ('b3000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-00000000000b', 'مهمة B');

-- ───────────── 1) الافتراضات على صف جديد (وصف عميل قديم) ─────────────
do $$
declare
  ua constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  s user_settings; g goals; act activities; i ideas;
begin
  select * into s from user_settings where user_id = ua;
  select * into g from goals where id = 'a1000000-0000-0000-0000-00000000000a';
  select * into act from activities where id = 'a2000000-0000-0000-0000-00000000000a';
  select * into i from ideas where id = 'a3000000-0000-0000-0000-00000000000a';
  perform p4e_t.check('الافتراضي: user_settings.field_mode = false', s.field_mode = false);
  perform p4e_t.check('الافتراضي: user_settings.field_state = كائن فارغ', s.field_state = '{}'::jsonb);
  perform p4e_t.check('الافتراضي: goals.unit = minutes', g.unit = 'minutes');
  perform p4e_t.check('الافتراضي: goals.weekly_target_pages = 0', g.weekly_target_pages = 0);
  perform p4e_t.check('الافتراضي: activities.pages فارغ', act.id is not null and act.pages is null);
  perform p4e_t.check('الافتراضي: ideas.remind_before_min = مصفوفة فارغة', i.remind_before_min = '{}'::integer[]);
  perform p4e_t.check('الافتراضي: ideas.group_name فارغ', i.id is not null and i.group_name is null);

  -- إدراج user_settings بقائمة أعمدة قديمة
  delete from user_settings where user_id = ua;
  insert into user_settings (user_id, display_name) values (ua, 'قديم') returning * into s;
  perform p4e_t.check('صف user_settings بأعمدة قديمة يأخذ افتراضات 0013',
    s.field_mode = false and s.field_state = '{}'::jsonb);
end $$;

-- ───────────── 2) القيود (UPDATE ثم INSERT) ─────────────
do $$
declare
  ua constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  v text;
  us constant text := $q$update user_settings set field_state = %L::jsonb where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a'$q$;
  gu constant text := $q$update goals set unit = %L where id = 'a1000000-0000-0000-0000-00000000000a'$q$;
  gp constant text := $q$update goals set weekly_target_pages = %L::integer where id = 'a1000000-0000-0000-0000-00000000000a'$q$;
  ap constant text := $q$update activities set pages = %L::integer where id = 'a2000000-0000-0000-0000-00000000000a'$q$;
  ir constant text := $q$update ideas set remind_before_min = %L::integer[] where id = 'a3000000-0000-0000-0000-00000000000a'$q$;
  ig constant text := $q$update ideas set group_name = %L where id = 'a3000000-0000-0000-0000-00000000000a'$q$;
  gins constant text := $q$insert into goals (user_id, title, %I) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'x', %L)$q$;
  ains constant text := $q$insert into activities (user_id, title, started_at, pages) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'x', now(), %L::integer)$q$;
  iins constant text := $q$insert into ideas (user_id, title, %I) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'x', %L)$q$;
begin
  -- field_state: كائن فقط
  foreach v in array array['{}', '{"skipped":{"a":"2026-12-21T10:00:00Z"}}'] loop
    perform p4e_t.accepts('field_state يقبل الكائن ' || v, format(us, v));
  end loop;
  foreach v in array array['[]', '[1]', '"نص"', '""', '0', '5', 'true', 'null'] loop
    perform p4e_t.rejects('field_state يرفض ' || v, format(us, v));
  end loop;

  -- goals.unit
  foreach v in array array['minutes', 'pages', 'both'] loop
    perform p4e_t.accepts('goals.unit يقبل ' || v, format(gu, v));
    perform p4e_t.accepts('INSERT: goals.unit يقبل ' || v, format(gins, 'unit', v));
  end loop;
  foreach v in array array['', 'page', 'minute', 'hours', 'Pages', 'BOTH', ' pages'] loop
    perform p4e_t.rejects('goals.unit يرفض ''' || v || '''', format(gu, v));
    perform p4e_t.rejects('INSERT: goals.unit يرفض ''' || v || '''', format(gins, 'unit', v));
  end loop;

  -- goals.weekly_target_pages
  foreach v in array array['0', '1', '300'] loop
    perform p4e_t.accepts('weekly_target_pages يقبل ' || v, format(gp, v));
  end loop;
  perform p4e_t.rejects('weekly_target_pages يرفض -1', format(gp, '-1'));
  perform p4e_t.rejects('INSERT: weekly_target_pages يرفض -1', format(gins, 'weekly_target_pages', '-1'));

  -- activities.pages
  foreach v in array array['0', '25'] loop
    perform p4e_t.accepts('activities.pages يقبل ' || v, format(ap, v));
  end loop;
  perform p4e_t.accepts('activities.pages يقبل NULL', format(ap, null));
  perform p4e_t.accepts('INSERT: activities.pages يقبل NULL', format(ains, null));
  perform p4e_t.rejects('activities.pages يرفض -1', format(ap, '-1'));
  perform p4e_t.rejects('INSERT: activities.pages يرفض -1', format(ains, '-1'));

  -- ideas.remind_before_min: حتى 5 عناصر، كل عنصر 1..43200
  foreach v in array array['{}', '{1}', '{43200}', '{1,10,60,1440,43200}'] loop
    perform p4e_t.accepts('remind_before_min يقبل ' || v, format(ir, v));
    perform p4e_t.accepts('INSERT: remind_before_min يقبل ' || v, format(iins, 'remind_before_min', v));
  end loop;
  foreach v in array array['{1,2,3,4,5,6}', '{0}', '{43201}', '{-5}', '{10,0}', '{10,43201}', '{NULL}', '{10,NULL}'] loop
    perform p4e_t.rejects('remind_before_min يرفض ' || v, format(ir, v));
    perform p4e_t.rejects('INSERT: remind_before_min يرفض ' || v, format(iins, 'remind_before_min', v));
  end loop;

  -- ideas.group_name: NULL أو 1..60 حرفاً (أحرف لا بايتات)
  perform p4e_t.accepts('group_name يقبل NULL', format(ig, null));
  foreach v in array array['م', repeat('م', 60)] loop
    perform p4e_t.accepts('group_name يقبل نصاً طوله ' || char_length(v), format(ig, v));
    perform p4e_t.accepts('INSERT: group_name يقبل نصاً طوله ' || char_length(v), format(iins, 'group_name', v));
  end loop;
  foreach v in array array['', repeat('م', 61)] loop
    perform p4e_t.rejects('group_name يرفض نصاً طوله ' || char_length(v), format(ig, v));
    perform p4e_t.rejects('INSERT: group_name يرفض نصاً طوله ' || char_length(v), format(iins, 'group_name', v));
  end loop;
end $$;

-- ───────────── 3) RLS: B لا يرى ولا يعدّل قيم A الجديدة، والمالك يعدّلها ─────────────
do $$
declare
  ua constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  ub constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
  r record; n int;
begin
  -- قيم مميِّزة عند A (بصلاحيات الإدارة)
  update user_settings set field_mode = true, field_state = '{"skipped":{"a":"2026-12-21T10:00:00Z"}}' where user_id = ua;
  update goals set unit = 'both', weekly_target_pages = 40 where id = 'a1000000-0000-0000-0000-00000000000a';
  update activities set pages = 12 where id = 'a2000000-0000-0000-0000-00000000000a';
  update ideas set remind_before_min = '{10,60}', group_name = 'مجموعة A' where id = 'a3000000-0000-0000-0000-00000000000a';

  perform p4e_t.login(ub);
  execute 'set local role authenticated';

  select count(*) into n from user_settings where user_id <> ub and (field_mode or field_state <> '{}'::jsonb);
  perform p4e_t.check('RLS: B لا يرى field_mode/field_state لـ A', n = 0);
  select count(*) into n from goals where user_id = ua or weekly_target_pages = 40;
  perform p4e_t.check('RLS: B لا يرى unit/weekly_target_pages لـ A', n = 0);
  select count(*) into n from activities where user_id = ua or pages = 12;
  perform p4e_t.check('RLS: B لا يرى pages لـ A', n = 0);
  select count(*) into n from ideas where user_id = ua or group_name = 'مجموعة A' or remind_before_min = '{10,60}';
  perform p4e_t.check('RLS: B لا يرى remind_before_min/group_name لـ A', n = 0);

  for r in select * from (values
      ('user_settings', 'field_mode = false'), ('user_settings', $v$field_state = '{}'$v$),
      ('goals', $v$unit = 'pages'$v$), ('goals', 'weekly_target_pages = 1'),
      ('activities', 'pages = 1'),
      ('ideas', $v$remind_before_min = '{1}'$v$), ('ideas', $v$group_name = 'اختراق'$v$)
    ) as x(tbl, assign) loop
    execute format('update %I set %s where user_id = %L', r.tbl, r.assign, ua);
    get diagnostics n = row_count;
    perform p4e_t.check('RLS: B لا يعدّل ' || r.tbl || ' (' || r.assign || ') لـ A', n = 0);
    -- ضابط إيجابي: B يعدّل صفه هو
    execute format('update %I set %s where user_id = %L', r.tbl, r.assign, ub);
    get diagnostics n = row_count;
    perform p4e_t.check('RLS: B يعدّل ' || r.tbl || ' (' || r.assign || ') لنفسه', n = 1);
  end loop;
  execute 'reset role';

  select count(*) into n from user_settings where user_id = ua and field_mode
    and field_state = '{"skipped":{"a":"2026-12-21T10:00:00Z"}}'::jsonb;
  perform p4e_t.check('RLS: قيم user_settings لـ A لم تتغيّر', n = 1);
  select count(*) into n from goals where id = 'a1000000-0000-0000-0000-00000000000a' and unit = 'both' and weekly_target_pages = 40;
  perform p4e_t.check('RLS: قيم هدف A لم تتغيّر', n = 1);
  select count(*) into n from activities where id = 'a2000000-0000-0000-0000-00000000000a' and pages = 12;
  perform p4e_t.check('RLS: pages لنشاط A لم تتغيّر', n = 1);
  select count(*) into n from ideas where id = 'a3000000-0000-0000-0000-00000000000a'
    and remind_before_min = '{10,60}' and group_name = 'مجموعة A';
  perform p4e_t.check('RLS: قيم مهمة A لم تتغيّر', n = 1);

  -- المالك يعدّل
  perform p4e_t.login(ua);
  execute 'set local role authenticated';
  perform p4e_t.accepts('المالك يعدّل field_mode/field_state',
    format($q$update user_settings set field_mode = false, field_state = '{}' where user_id = %L$q$, ua));
  perform p4e_t.accepts('المالك يعدّل unit/weekly_target_pages',
    $q$update goals set unit = 'pages', weekly_target_pages = 50 where id = 'a1000000-0000-0000-0000-00000000000a'$q$);
  perform p4e_t.accepts('المالك يعدّل pages',
    $q$update activities set pages = 13 where id = 'a2000000-0000-0000-0000-00000000000a'$q$);
  perform p4e_t.accepts('المالك يعدّل remind_before_min/group_name',
    $q$update ideas set remind_before_min = '{5}', group_name = 'جديدة' where id = 'a3000000-0000-0000-0000-00000000000a'$q$);
  execute 'reset role';
end $$;

-- ───────────── 4) المزامنة: تعديل عمود جديد وحده يرفع updated_at ─────────────
do $$
declare
  ua constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  old constant timestamptz := '2020-01-01 00:00:00+00';
  cur constant timestamptz := '2020-06-01 00:00:00+00';   -- مؤشر آخر سحب
  sid uuid; rid uuid; ts timestamptz; n int; r record;
begin
  select id into sid from user_settings where user_id = ua;
  perform p4e_t.login(ua);
  execute 'set local role authenticated';

  for r in select * from (values
      ('user_settings', $v$field_state = '{"skipped":{"b":"2026-12-22T10:00:00Z"}}'$v$),
      ('user_settings', 'field_mode = true'),
      ('goals', $v$unit = 'both'$v$), ('goals', 'weekly_target_pages = 7'),
      ('activities', 'pages = 3'),
      ('ideas', $v$remind_before_min = '{15}'$v$), ('ideas', $v$group_name = 'مزامنة'$v$)
    ) as x(tbl, assign) loop
    rid := case r.tbl
      when 'user_settings' then sid
      when 'goals' then 'a1000000-0000-0000-0000-00000000000a'::uuid
      when 'activities' then 'a2000000-0000-0000-0000-00000000000a'::uuid
      else 'a3000000-0000-0000-0000-00000000000a'::uuid end;

    perform p4e_t.age(r.tbl, rid);
    execute format('select count(*) from %I where id = $1 and updated_at > $2', r.tbl) into n using rid, cur;
    perform p4e_t.check('المزامنة: ' || r.tbl || ' خارج السحب قبل التعديل (' || r.assign || ')', n = 0);

    execute format('update %I set %s where id = $1', r.tbl, r.assign) using rid;
    execute format('select updated_at from %I where id = $1', r.tbl) into ts using rid;
    perform p4e_t.check('المزامنة: ' || r.tbl || ' تعديل (' || r.assign || ') يرفع updated_at', ts = now());

    execute format('update %I set %s, updated_at = $2 where id = $1', r.tbl, r.assign) using rid, old;
    execute format('select updated_at from %I where id = $1', r.tbl) into ts using rid;
    perform p4e_t.check('المزامنة: ' || r.tbl || ' الخادم يتجاهل updated_at المرسل (' || r.assign || ')', ts = now());
  end loop;
  execute 'reset role';
end $$;

do $$
declare total int; failed int;
begin
  select count(*), count(*) filter (where not ok) into total, failed from p4e_t.results;
  if failed > 0 then raise exception 'PHASE4E: % فحص فاشل من %', failed, total; end if;
  raise notice 'PHASE4E: نجحت كل الفحوص (%)', total;
end $$;

rollback;
