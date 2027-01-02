-- اختبار الهجرة 0010 (enforce_same_owner): لا يشير صف مستخدم إلى صف يملكه مستخدم آخر.
--   1) رفض كل مرجع غريب بالخطأ 23503 ورسالة المشغّل (لا رسالة FK ولا RLS) في INSERT وUPDATE على الأعمدة الاثني عشر (A→B وB→A)
--   2) قبول المراجع الذاتية  3) صف غير موجود: FK يرفضه (12 عموداً) والرابط الناعم anchor_routine_id يقبله
--   4) on delete set null يعمل دون اعتراض المشغّل  5) انتقال الملكية ومشغّل يسري خارج RLS  6) الهيكل والصلاحيات
-- التشغيل: psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/same_owner_test.sql   (داخل معاملة تُلغى)

begin;

create schema same_t;
grant usage on schema same_t to anon, authenticated;
create table same_t.results (name text, ok boolean);
grant all on same_t.results to anon, authenticated;
create table same_t.ids (uid uuid, tbl text, id uuid);   -- صفوف الاختبار لكل مستخدم
grant select on same_t.ids to authenticated;

create function same_t.check(name text, cond boolean) returns void
language plpgsql as $$
begin
  insert into same_t.results values (name, coalesce(cond, false));
  if not coalesce(cond, false) then raise exception 'SAME_OWNER FAIL: %', name; end if;
end $$;
grant execute on function same_t.check(text, boolean) to authenticated;

create function same_t.login(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function same_t.login(uuid) to authenticated;

-- يجب أن ترفع العبارة 23503 برسالة المشغّل (المرجع % يخص مستخدماً آخر) ولا تكشف معرّف الصف
create function same_t.foreign_ref_rejected(name text, stmt text, leaked_id uuid) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when foreign_key_violation then
    perform same_t.check(name || ' [23503، رسالة المشغّل]', sqlerrm like '%يخص مستخدماً آخر%');
    perform same_t.check(name || ' [لا تسرّب معرّف الصف]', sqlerrm not like '%' || leaked_id::text || '%');
    return;
  end;
  perform same_t.check(name || ' (قُبل مرجع غريب!)', false);
end $$;
grant execute on function same_t.foreign_ref_rejected(text, text, uuid) to authenticated;

-- يجب أن يرفعها FK نفسه (صف غير موجود) لا مشغّلنا
create function same_t.missing_ref_rejected_by_fk(name text, stmt text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when foreign_key_violation then
    perform same_t.check(name || ' [23503 من FK]', sqlerrm like '%foreign key constraint%');
    return;
  end;
  perform same_t.check(name || ' (قُبل مرجع غير موجود!)', false);
end $$;
grant execute on function same_t.missing_ref_rejected_by_fk(text, text) to authenticated;

create function same_t.ins_sql(tbl text, uid uuid, col text, ref uuid) returns text language plpgsql as $$
begin
  return case tbl
    when 'routines'   then format('insert into routines (user_id,title,day_of_week,%I) values (%L,''t'',1,%L)', col, uid, ref)
    when 'events'     then format('insert into events (user_id,title,starts_at,ends_at,%I) values (%L,''t'',''2026-11-20 08:00+00'',''2026-11-20 09:00+00'',%L)', col, uid, ref)
    when 'trips'      then format('insert into trips (user_id,started_at,%I) values (%L,''2026-11-20 08:00+00'',%L)', col, uid, ref)
    when 'activities' then format('insert into activities (user_id,title,started_at,%I) values (%L,''t'',''2026-11-20 08:00+00'',%L)', col, uid, ref)
  end;
end $$;
grant execute on function same_t.ins_sql(text, uuid, text, uuid) to authenticated;

-- ───────────── تجهيز: صفوف كل مستخدم (بصلاحيات المالك) ─────────────
insert into auth.users (id, email) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'a@test.local'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'b@test.local');

do $$
declare
  u uuid; pl uuid; g uuid; r uuid; e uuid; x uuid;
begin
  foreach u in array array['aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'bbbbbbbb-0000-0000-0000-00000000000b'::uuid] loop
    insert into places (user_id, name, latitude, longitude) values (u, 'مكان', 1, 1) returning id into pl;
    insert into goals (user_id, title) values (u, 'هدف') returning id into g;
    insert into routines (user_id, title, day_of_week) values (u, 'روتين', 1) returning id into r;
    insert into events (user_id, title, starts_at, ends_at) values (u, 'حدث', '2026-11-19 08:00+00', '2026-11-19 09:00+00') returning id into e;
    insert into same_t.ids values (u, 'places', pl), (u, 'goals', g), (u, 'routines', r), (u, 'events', e);
    -- صف «ملك المستخدم» في كل جدول ذي مراجع، بلا مراجع، لاختبارات UPDATE
    insert into routines (user_id, title, day_of_week) values (u, 'ملكي', 1) returning id into x;
    insert into same_t.ids values (u, 'own_routines', x);
    insert into events (user_id, title, starts_at, ends_at) values (u, 'ملكي', '2026-11-19 10:00+00', '2026-11-19 11:00+00') returning id into x;
    insert into same_t.ids values (u, 'own_events', x);
    insert into trips (user_id, started_at) values (u, '2026-11-19 07:00+00') returning id into x;
    insert into same_t.ids values (u, 'own_trips', x);
    insert into activities (user_id, title, started_at) values (u, 'ملكي', '2026-11-19 12:00+00') returning id into x;
    insert into same_t.ids values (u, 'own_activities', x);
  end loop;
end $$;

-- ───────────── 1+2) الأعمدة الاثنا عشر: A→B وB→A، INSERT وUPDATE، رفض الغريب وقبول الذاتي ─────────────
do $$
declare
  c record; actor uuid; other uuid; foreign_ref uuid; own_ref uuid; own_row uuid; n int;
  users uuid[] := array['aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'bbbbbbbb-0000-0000-0000-00000000000b'::uuid];
begin
  for c in
    select * from (values
      ('routines','place_id','places'), ('routines','from_place_id','places'), ('routines','to_place_id','places'),
      ('routines','companion_goal_id','goals'),
      ('events','place_id','places'), ('events','from_place_id','places'), ('events','to_place_id','places'),
      ('events','routine_id','routines'),
      ('trips','from_place_id','places'), ('trips','to_place_id','places'),
      ('activities','goal_id','goals'), ('activities','event_id','events')
    ) as t(tbl, col, parent)
  loop
    foreach actor in array users loop
      other := case when actor = users[1] then users[2] else users[1] end;
      select id into foreign_ref from same_t.ids where uid = other and tbl = c.parent;
      select id into own_ref     from same_t.ids where uid = actor and tbl = c.parent;
      select id into own_row     from same_t.ids where uid = actor and tbl = 'own_' || c.tbl;

      perform same_t.login(actor);
      execute 'set local role authenticated';

      -- رفض الغريب: INSERT وUPDATE
      perform same_t.foreign_ref_rejected(
        format('%s.%s: INSERT بمرجع يخص الآخر (%s)', c.tbl, c.col, case when actor = users[1] then 'A→B' else 'B→A' end),
        same_t.ins_sql(c.tbl, actor, c.col, foreign_ref), foreign_ref);
      perform same_t.foreign_ref_rejected(
        format('%s.%s: UPDATE بمرجع يخص الآخر (%s)', c.tbl, c.col, case when actor = users[1] then 'A→B' else 'B→A' end),
        format('update %I set %I = %L where id = %L', c.tbl, c.col, foreign_ref, own_row), foreign_ref);

      -- قبول الذاتي: INSERT وUPDATE
      execute same_t.ins_sql(c.tbl, actor, c.col, own_ref);
      perform same_t.check(format('%s.%s: INSERT بمرجع ذاتي مقبول (%s)', c.tbl, c.col, case when actor = users[1] then 'A' else 'B' end), true);
      execute format('update %I set %I = %L where id = %L', c.tbl, c.col, own_ref, own_row);
      get diagnostics n = row_count;
      perform same_t.check(format('%s.%s: UPDATE بمرجع ذاتي مقبول (%s)', c.tbl, c.col, case when actor = users[1] then 'A' else 'B' end), n = 1);
      execute format('update %I set %I = null where id = %L', c.tbl, c.col, own_row);   -- تفريغ المرجع دائماً مقبول
      get diagnostics n = row_count;
      perform same_t.check(format('%s.%s: تفريغ المرجع مقبول', c.tbl, c.col), n = 1);

      execute 'reset role';
    end loop;
  end loop;
end $$;

-- ───────────── 3) صف غير موجود ─────────────
do $$
declare
  c record; ghost constant uuid := '99999999-9999-9999-9999-999999999999';
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  own_row uuid; n int;
begin
  perform same_t.login(A);
  execute 'set local role authenticated';

  -- الأعمدة الاثنا عشر لها FK حقيقي: المعرّف غير الموجود يرفضه FK نفسه (23503) لا المشغّل
  for c in
    select * from (values
      ('routines','place_id'), ('routines','from_place_id'), ('routines','to_place_id'), ('routines','companion_goal_id'),
      ('events','place_id'), ('events','from_place_id'), ('events','to_place_id'), ('events','routine_id'),
      ('trips','from_place_id'), ('trips','to_place_id'), ('activities','goal_id'), ('activities','event_id')
    ) as t(tbl, col)
  loop
    perform same_t.missing_ref_rejected_by_fk(format('%s.%s: INSERT بمعرّف غير موجود', c.tbl, c.col), same_t.ins_sql(c.tbl, A, c.col, ghost));
    select id into own_row from same_t.ids where uid = A and tbl = 'own_' || c.tbl;
    perform same_t.missing_ref_rejected_by_fk(format('%s.%s: UPDATE بمعرّف غير موجود', c.tbl, c.col),
      format('update %I set %I = %L where id = %L', c.tbl, c.col, ghost, own_row));
  end loop;

  -- الرابط الناعم anchor_routine_id (بلا FK): الصف غير الموجود مقبول (دفعة مزامنة بترتيب معكوس)
  insert into routines (user_id, title, day_of_week, anchor_routine_id, anchor_side) values (A, 'يتيمة', 1, ghost, 'before');
  perform same_t.check('routines.anchor_routine_id: INSERT بمعرّف غير موجود مقبول (رابط ناعم)', true);
  select id into own_row from same_t.ids where uid = A and tbl = 'own_routines';
  update routines set anchor_routine_id = ghost, anchor_side = 'after' where id = own_row;
  get diagnostics n = row_count;
  perform same_t.check('routines.anchor_routine_id: UPDATE بمعرّف غير موجود مقبول (رابط ناعم)', n = 1);
  execute 'reset role';
end $$;

-- ───────────── 3ب) الرابط الناعم anchor_routine_id: الموجود لمستخدم آخر مرفوض، وللنفس مقبول ─────────────
do $$
declare
  actor uuid; other uuid; foreign_ref uuid; own_ref uuid; own_row uuid; n int;
  users uuid[] := array['aaaaaaaa-0000-0000-0000-00000000000a'::uuid, 'bbbbbbbb-0000-0000-0000-00000000000b'::uuid];
begin
  foreach actor in array users loop
    other := case when actor = users[1] then users[2] else users[1] end;
    select id into foreign_ref from same_t.ids where uid = other and tbl = 'routines';
    select id into own_ref     from same_t.ids where uid = actor and tbl = 'routines';
    select id into own_row     from same_t.ids where uid = actor and tbl = 'own_routines';
    perform same_t.login(actor);
    execute 'set local role authenticated';

    perform same_t.foreign_ref_rejected(format('routines.anchor_routine_id: INSERT بروتين يخص الآخر (%s)', case when actor = users[1] then 'A→B' else 'B→A' end),
      format('insert into routines (user_id,title,day_of_week,anchor_routine_id,anchor_side) values (%L,''t'',1,%L,''before'')', actor, foreign_ref), foreign_ref);
    perform same_t.foreign_ref_rejected(format('routines.anchor_routine_id: UPDATE بروتين يخص الآخر (%s)', case when actor = users[1] then 'A→B' else 'B→A' end),
      format('update routines set anchor_routine_id = %L, anchor_side = ''after'' where id = %L', foreign_ref, own_row), foreign_ref);

    insert into routines (user_id, title, day_of_week, anchor_routine_id, anchor_side) values (actor, 'رحلة', 1, own_ref, 'before');
    perform same_t.check('routines.anchor_routine_id: INSERT بروتين ذاتي مقبول', true);
    update routines set anchor_routine_id = own_ref, anchor_side = 'after' where id = own_row;
    get diagnostics n = row_count;
    perform same_t.check('routines.anchor_routine_id: UPDATE بروتين ذاتي مقبول', n = 1);
    execute 'reset role';
  end loop;
end $$;

-- ───────────── 4) on delete set null يعمل دون اعتراض المشغّل (كل الأعمدة الاثني عشر) ─────────────
do $$
declare
  c record; A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  parent_id uuid; child_id uuid; child_col uuid; child_exists int; n int;
begin
  perform same_t.login(A);
  execute 'set local role authenticated';
  for c in
    select * from (values
      ('routines','place_id','places'), ('routines','from_place_id','places'), ('routines','to_place_id','places'),
      ('routines','companion_goal_id','goals'),
      ('events','place_id','places'), ('events','from_place_id','places'), ('events','to_place_id','places'),
      ('events','routine_id','routines'),
      ('trips','from_place_id','places'), ('trips','to_place_id','places'),
      ('activities','goal_id','goals'), ('activities','event_id','events')
    ) as t(tbl, col, parent)
  loop
    -- أب جديد للمالك
    execute case c.parent
      when 'places'   then 'insert into places (user_id,name,latitude,longitude) values (auth.uid(),''مؤقت'',1,1) returning id'
      when 'goals'    then 'insert into goals (user_id,title) values (auth.uid(),''مؤقت'') returning id'
      when 'routines' then 'insert into routines (user_id,title,day_of_week) values (auth.uid(),''مؤقت'',1) returning id'
      when 'events'   then 'insert into events (user_id,title,starts_at,ends_at) values (auth.uid(),''مؤقت'',''2026-11-25 08:00+00'',''2026-11-25 09:00+00'') returning id'
    end into parent_id;
    -- ابن يشير إليه
    execute same_t.ins_sql(c.tbl, A, c.col, parent_id) || ' returning id' into child_id;

    execute format('delete from %I where id = $1', c.parent) using parent_id;
    get diagnostics n = row_count;
    perform same_t.check(format('%s.%s: حذف الأب (%s) ينجح رغم المشغّل', c.tbl, c.col, c.parent), n = 1);

    execute format('select count(*), max(%I::text)::uuid from %I where id = $1', c.col, c.tbl) into child_exists, child_col using child_id;
    perform same_t.check(format('%s.%s: on delete set null يفرّغ المرجع ويبقي الابن', c.tbl, c.col), child_exists = 1 and child_col is null);
  end loop;
  execute 'reset role';
end $$;

-- ───────────── 5) انتقال الملكية، وسريان المشغّل على كل الأدوار (لا يعتمد على RLS) ─────────────
do $$
declare
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
  b_place uuid; a_place uuid; r uuid;
begin
  select id into a_place from same_t.ids where uid = A and tbl = 'places';
  select id into b_place from same_t.ids where uid = B and tbl = 'places';

  -- بصلاحيات المالك (متجاوز RLS): المشغّل يرفض أيضاً
  perform same_t.foreign_ref_rejected('بصلاحيات المالك: routines.place_id بمكان الآخر',
    format('insert into routines (user_id,title,day_of_week,place_id) values (%L,''t'',1,%L)', A, b_place), b_place);
  perform same_t.foreign_ref_rejected('بصلاحيات المالك: trips.to_place_id بمكان الآخر',
    format('insert into trips (user_id,started_at,to_place_id) values (%L,''2026-11-20 08:00+00'',%L)', B, a_place), a_place);

  -- نقل ملكية صف إلى مستخدم آخر وهو ما زال يشير إلى مراجع صاحبه القديم
  insert into routines (user_id, title, day_of_week, place_id) values (A, 'سينتقل', 1, a_place) returning id into r;
  perform same_t.foreign_ref_rejected('routines: نقل user_id إلى B مع بقاء place_id لـ A', format('update routines set user_id = %L where id = %L', B, r), a_place);
  update routines set place_id = null where id = r;
  update routines set user_id = B where id = r;
  perform same_t.check('routines: النقل مقبول بعد فكّ المرجع (القاعدة تُطبَّق على user_id الجديد)', exists (select 1 from routines where id = r and user_id = B));
end $$;

-- ───────────── 6) الهيكل والصلاحيات ─────────────
do $$
declare n int; def text; t record; c text; prosec boolean; cfg text[];
begin
  select prosecdef, proconfig into prosec, cfg from pg_proc where oid = 'public.enforce_same_owner()'::regprocedure;
  perform same_t.check('الهيكل: enforce_same_owner security definer', prosec);
  perform same_t.check('الهيكل: enforce_same_owner بـ search_path = public ثابت', cfg is not null and 'search_path=public' = any(cfg));
  perform same_t.check('الهيكل: enforce_same_owner غير قابلة للاستدعاء من authenticated',
    not has_function_privilege('authenticated', 'public.enforce_same_owner()', 'execute'));
  perform same_t.check('الهيكل: enforce_same_owner غير قابلة للاستدعاء من anon',
    not has_function_privilege('anon', 'public.enforce_same_owner()', 'execute'));

  for t in
    select * from (values
      ('routines',   'routines_same_owner',   array['user_id','place_id','from_place_id','to_place_id','companion_goal_id','anchor_routine_id']),
      ('events',     'events_same_owner',     array['user_id','place_id','from_place_id','to_place_id','routine_id']),
      ('trips',      'trips_same_owner',      array['user_id','from_place_id','to_place_id']),
      ('activities', 'activities_same_owner', array['user_id','goal_id','event_id'])
    ) as x(tbl, trg, cols)
  loop
    select pg_get_triggerdef(oid) into def from pg_trigger where tgname = t.trg and tgrelid = ('public.' || t.tbl)::regclass and not tgisinternal;
    perform same_t.check('الهيكل: المشغّل ' || t.trg || ' موجود', def is not null);
    perform same_t.check('الهيكل: ' || t.trg || ' BEFORE INSERT OR UPDATE لكل صف', def like '%BEFORE INSERT OR UPDATE OF%' and def like '%FOR EACH ROW%');
    foreach c in array t.cols loop
      perform same_t.check('الهيكل: ' || t.trg || ' يراقب ' || c, def like '%' || c || '%');
    end loop;
  end loop;

  -- لا مشغّل على الجداول الأخرى ولا تغيير في سياسات RLS (أربع سياسات لكل جدول)
  select count(*) into n from pg_trigger where tgname like '%\_same\_owner' and tgname not like 'quran\_%' and tgname not like 'habit%' and tgname not like 'step\_%' and tgname <> 'day_changes_same_owner' and not tgisinternal;
  perform same_t.check('الهيكل: أربعة مشغّلات same_owner بالضبط', n = 4);
  select count(*) into n from pg_policies where schemaname = 'public' and tablename in ('routines','events','trips','activities')
     and roles = array['authenticated']::name[];
  perform same_t.check('الهيكل: سياسات RLS للجداول الأربعة (16) لم تتغيّر', n = 16);
end $$;

-- حذف مستخدم يحذف كل بياناته بالتتالي دون أن يعترضه المشغّل
do $$
begin
  delete from auth.users where id = 'bbbbbbbb-0000-0000-0000-00000000000b';
  perform same_t.check('حذف مستخدم (cascade) ينجح ولا يبقى له صف في الجداول الأربعة',
    not exists (select 1 from routines where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
    and not exists (select 1 from events where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
    and not exists (select 1 from trips where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b')
    and not exists (select 1 from activities where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b'));
end $$;

do $$
declare total int; failed int;
begin
  select count(*), count(*) filter (where not ok) into total, failed from same_t.results;
  if failed > 0 then raise exception 'SAME_OWNER: % فحص فاشل من %', failed, total; end if;
  raise notice 'SAME_OWNER: نجحت كل الفحوص (%)', total;
end $$;

rollback;
