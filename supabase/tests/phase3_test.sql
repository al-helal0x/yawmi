-- اختبار هجرة المرحلة 3 (0008): روتين واحد لعدة أيام، هوامش الرحلات، الأوقات الفعلية، مراسي النوم.
--   1) الافتراضيات  2) القيود (days_mask / margin_min / trip_margin_min / day_overrides / الإزاحات)
--   3) المفاتيح الأجنبية  4) القاعدة R على متجه routine_multiday  5) RLS  6) المزامنة  7) الهيكل
-- التشغيل: psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/phase3_test.sql   (داخل معاملة تُلغى)

begin;

create schema p3_t;
grant usage on schema p3_t to anon, authenticated;
create table p3_t.results (name text, ok boolean);
grant all on p3_t.results to anon, authenticated;

create function p3_t.check(name text, cond boolean) returns void
language plpgsql as $$
begin
  insert into p3_t.results values (name, coalesce(cond, false));
  if not coalesce(cond, false) then raise exception 'PHASE3 FAIL: %', name; end if;
end $$;
grant execute on function p3_t.check(text, boolean) to anon, authenticated;

-- العبارة يجب أن ترفع check_violation
create function p3_t.rejects(name text, stmt text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when check_violation then
    perform p3_t.check(name, true);
    return;
  end;
  perform p3_t.check(name || ' (قُبلت قيمة خاطئة!)', false);
end $$;

create function p3_t.accepts(name text, stmt text) returns void language plpgsql as $$
begin
  execute stmt;
  perform p3_t.check(name, true);
end $$;

create function p3_t.login(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function p3_t.login(uuid) to anon, authenticated;

-- ───────────── تجهيز ─────────────
insert into auth.users (id, email) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'a@test.local'),
  ('bbbbbbbb-0000-0000-0000-00000000000b', 'b@test.local');

insert into places (id, user_id, name, kind, latitude, longitude) values
  ('a1000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'بيت A', 'home', 1, 1),
  ('a2000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'جامعة A', 'university', 2, 2),
  ('b1000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-00000000000b', 'بيت B', 'home', 3, 3),
  ('b2000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-00000000000b', 'جامعة B', 'university', 4, 4);

-- صفوف A: روتين متعدد الأيام بتخصيص الاثنين، ومواصلات بمسار، وحدث بأوقات فعلية
insert into routines (id, user_id, title, kind, day_of_week, days_mask, day_overrides, start_mode, start_time, end_mode, end_time, margin_min, learn, from_place_id, to_place_id) values
  ('c0000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'الدوام', 'university', 1, 65,
   '{"1":{"end_time":"14:45"}}', 'fixed', '08:35', 'fixed', '13:30', null, true, null, null),
  ('c1000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'مواصلات', 'commute', 7, 64,
   '{}', 'fixed', '14:00', 'duration', null, 10, false, 'a2000000-0000-0000-0000-00000000000a', 'a1000000-0000-0000-0000-00000000000a');
update routines set duration_min = 120 where id = 'c1000000-0000-0000-0000-00000000000a';

insert into events (id, user_id, title, kind, starts_at, ends_at, status, is_exception, routine_id,
                    actual_start_at, actual_end_at, from_place_id, to_place_id) values
  ('e0000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'الدوام', 'university',
   '2026-11-16 05:35+00', '2026-11-16 11:45+00', 'done', true, 'c0000000-0000-0000-0000-00000000000a',
   '2026-11-16 05:35+00', '2026-11-16 11:30+00', null, null),
  ('e1000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000a', 'رحلة مفاجئة', 'commute',
   '2026-11-17 09:00+00', '2026-11-17 09:45+00', 'planned', false, null, null, null,
   'a1000000-0000-0000-0000-00000000000a', 'a2000000-0000-0000-0000-00000000000a');

update user_settings set bedtime_prayer = 'isha', bedtime_offset_min = 90, wake_prayer = 'fajr',
       wake_offset_min = -10, trip_margin_min = 20
 where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a';

-- ───────────── 1) الافتراضيات (صفوف قديمة/عميل قديم لا يرسل الحقول الجديدة) ─────────────
do $$
declare s user_settings; r routines; e events;
begin
  select * into s from user_settings where user_id = 'bbbbbbbb-0000-0000-0000-00000000000b';
  perform p3_t.check('الافتراضي: bedtime_prayer = null', s.bedtime_prayer is null);
  perform p3_t.check('الافتراضي: bedtime_offset_min = 0', s.bedtime_offset_min = 0);
  perform p3_t.check('الافتراضي: wake_prayer = null', s.wake_prayer is null);
  perform p3_t.check('الافتراضي: wake_offset_min = 0', s.wake_offset_min = 0);
  perform p3_t.check('الافتراضي: trip_margin_min = 15', s.trip_margin_min = 15);

  insert into routines (user_id, title, day_of_week) values ('bbbbbbbb-0000-0000-0000-00000000000b', 'قديم', 3) returning * into r;
  perform p3_t.check('الافتراضي: routines.days_mask = null (قديم)', r.days_mask is null);
  perform p3_t.check('الافتراضي: routines.day_overrides = {}', r.day_overrides = '{}'::jsonb);
  perform p3_t.check('الافتراضي: routines.from_place_id/to_place_id = null', r.from_place_id is null and r.to_place_id is null);
  perform p3_t.check('الافتراضي: routines.margin_min = null', r.margin_min is null);
  perform p3_t.check('الافتراضي: routines.learn = true', r.learn = true);

  insert into events (user_id, title, starts_at, ends_at)
    values ('bbbbbbbb-0000-0000-0000-00000000000b', 'قديم', '2026-11-20 08:00+00', '2026-11-20 09:00+00') returning * into e;
  perform p3_t.check('الافتراضي: events.actual_start_at/actual_end_at = null', e.actual_start_at is null and e.actual_end_at is null);
  perform p3_t.check('الافتراضي: events.from_place_id/to_place_id = null', e.from_place_id is null and e.to_place_id is null);
end $$;

-- ───────────── 2) القيود ─────────────
do $$
declare
  B constant text := 'bbbbbbbb-0000-0000-0000-00000000000b';
  v text;
  ins constant text := $q$insert into routines (user_id,title,day_of_week,%I) values ('bbbbbbbb-0000-0000-0000-00000000000b','x',1,%L)$q$;
begin
  -- days_mask بين 0 و127 (null مسموح = روتين قديم)
  foreach v in array array['-1','128','255','1000','-127'] loop
    perform p3_t.rejects('يرفض days_mask = ' || v, format('insert into routines (user_id,title,day_of_week,days_mask) values (%L,''x'',1,%s)', B, v));
  end loop;
  foreach v in array array['0','1','5','64','65','127'] loop
    perform p3_t.accepts('يقبل days_mask = ' || v, format('insert into routines (user_id,title,day_of_week,days_mask) values (%L,''x'',1,%s)', B, v));
  end loop;
  perform p3_t.accepts('يقبل days_mask = null', format('insert into routines (user_id,title,day_of_week,days_mask) values (%L,''x'',1,null)', B));
  perform p3_t.rejects('UPDATE: days_mask = 128 مرفوض', format('update routines set days_mask = 128 where user_id = %L', B));

  -- margin_min بين 0 و60
  foreach v in array array['-1','61','100','-60'] loop
    perform p3_t.rejects('يرفض margin_min = ' || v, format('insert into routines (user_id,title,day_of_week,margin_min) values (%L,''x'',1,%s)', B, v));
  end loop;
  foreach v in array array['0','10','60'] loop
    perform p3_t.accepts('يقبل margin_min = ' || v, format('insert into routines (user_id,title,day_of_week,margin_min) values (%L,''x'',1,%s)', B, v));
  end loop;
  perform p3_t.accepts('يقبل margin_min = null', format('insert into routines (user_id,title,day_of_week,margin_min) values (%L,''x'',1,null)', B));
  perform p3_t.rejects('UPDATE: margin_min = 61 مرفوض', format('update routines set margin_min = 61 where user_id = %L', B));

  -- trip_margin_min بين 0 و60 (إعدادات المستخدم)
  foreach v in array array['-1','61','1000'] loop
    perform p3_t.rejects('يرفض trip_margin_min = ' || v, format('update user_settings set trip_margin_min = %s where user_id = %L', v, B));
  end loop;
  foreach v in array array['0','15','60'] loop
    perform p3_t.accepts('يقبل trip_margin_min = ' || v, format('update user_settings set trip_margin_min = %s where user_id = %L', v, B));
  end loop;

  -- day_overrides يجب أن يكون كائن JSON
  foreach v in array array['[]','[1,2]','"x"','5','true','null'] loop
    perform p3_t.rejects('يرفض day_overrides = ' || v, format('insert into routines (user_id,title,day_of_week,day_overrides) values (%L,''x'',1,%L::jsonb)', B, v));
  end loop;
  foreach v in array array['{}','{"1":{"end_time":"14:45"}}','{"5":{"active":false}}','{"1":{"end_time":"14:45"},"3":{"start_time":"17:30"}}'] loop
    perform p3_t.accepts('يقبل day_overrides = ' || v, format('insert into routines (user_id,title,day_of_week,day_overrides) values (%L,''x'',1,%L::jsonb)', B, v));
  end loop;
  perform p3_t.rejects('UPDATE: day_overrides = [] مرفوض', format('update routines set day_overrides = ''[]'' where user_id = %L', B));
  begin  -- NULL الـ SQL ممنوع أيضاً (not null)
    execute format('insert into routines (user_id,title,day_of_week,day_overrides) values (%L,''x'',1,null)', B);
    perform p3_t.check('يرفض day_overrides = SQL NULL', false);
  exception when not_null_violation then
    perform p3_t.check('يرفض day_overrides = SQL NULL (not null)', true);
  end;

  -- إزاحات الصلاة للنوم/الاستيقاظ ±720
  foreach v in array array['721','-721','5000','-5000'] loop
    perform p3_t.rejects('يرفض bedtime_offset_min = ' || v, format('update user_settings set bedtime_offset_min = %s where user_id = %L', v, B));
    perform p3_t.rejects('يرفض wake_offset_min = ' || v, format('update user_settings set wake_offset_min = %s where user_id = %L', v, B));
  end loop;
  foreach v in array array['0','-10','90','720','-720'] loop
    perform p3_t.accepts('يقبل bedtime_offset_min = ' || v, format('update user_settings set bedtime_offset_min = %s where user_id = %L', v, B));
    perform p3_t.accepts('يقبل wake_offset_min = ' || v, format('update user_settings set wake_offset_min = %s where user_id = %L', v, B));
  end loop;

  -- أسماء الصلوات (enum) للمراسي
  foreach v in array array['fajr','sunrise','dhuhr','asr','maghrib','isha'] loop
    perform p3_t.accepts('يقبل bedtime_prayer/wake_prayer = ' || v,
      format('update user_settings set bedtime_prayer = %L, wake_prayer = %L where user_id = %L', v, v, B));
  end loop;
  perform p3_t.accepts('يقبل bedtime_prayer = null (وقت ثابت)', format('update user_settings set bedtime_prayer = null, wake_prayer = null where user_id = %L', B));
  begin
    execute format('update user_settings set bedtime_prayer = %L where user_id = %L', 'noon', B);
    perform p3_t.check('يرفض bedtime_prayer = noon', false);
  exception when invalid_text_representation then
    perform p3_t.check('يرفض bedtime_prayer = noon (enum)', true);
  end;
end $$;

-- ───────────── 3) المفاتيح الأجنبية: from/to مكانان حقيقيان، والحذف يفرّغهما ─────────────
do $$
declare r routines; e events; ok boolean;
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
begin
  ok := false;
  begin
    insert into routines (user_id, title, day_of_week, from_place_id) values (A, 'x', 1, gen_random_uuid());
  exception when foreign_key_violation then ok := true; end;
  perform p3_t.check('FK: routines.from_place_id يجب أن يشير إلى مكان موجود', ok);
  ok := false;
  begin
    insert into events (user_id, title, starts_at, ends_at, to_place_id)
      values (A, 'x', '2026-11-22 08:00+00', '2026-11-22 09:00+00', gen_random_uuid());
  exception when foreign_key_violation then ok := true; end;
  perform p3_t.check('FK: events.to_place_id يجب أن يشير إلى مكان موجود', ok);

  -- حذف المكان (فعلياً) يجعل from/to = null في الروتين والحدث دون حذفهما
  delete from places where id = 'a2000000-0000-0000-0000-00000000000a';
  select * into r from routines where id = 'c1000000-0000-0000-0000-00000000000a';
  perform p3_t.check('FK: حذف المكان يفرّغ routines.from_place_id ويبقي الروتين', r.id is not null and r.from_place_id is null and r.to_place_id is not null);
  select * into e from events where id = 'e1000000-0000-0000-0000-00000000000a';
  perform p3_t.check('FK: حذف المكان يفرّغ events.to_place_id ويبقي الحدث', e.id is not null and e.to_place_id is null and e.from_place_id is not null);
  -- أعد المكان لاستكمال الاختبارات
  insert into places (id, user_id, name, kind, latitude, longitude)
    values ('a2000000-0000-0000-0000-00000000000a', A, 'جامعة A', 'university', 2, 2);
  update routines set from_place_id = 'a2000000-0000-0000-0000-00000000000a' where id = 'c1000000-0000-0000-0000-00000000000a';
  update events set to_place_id = 'a2000000-0000-0000-0000-00000000000a' where id = 'e1000000-0000-0000-0000-00000000000a';
end $$;

-- ───────────── 4) القاعدة R (متجه routine_multiday) على صفوف مخزَّنة فعلاً ─────────────
-- نفس الروتينات الأربعة في contracts/test_vectors/routine_multiday.json؛ تُقيَّم القاعدة R بـ SQL من الأعمدة المخزّنة
-- (ISO: bit = isoDow-1؛ day_of_week قديم عند days_mask null/0؛ override.active=false يعطّل؛ الحقول الفعلية = دمج سطحي).
do $$
declare
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  rec record; got text[]; exp text[]; w int;
begin
  insert into routines (user_id, title, kind, sort_order, day_of_week, days_mask, day_overrides, start_mode, start_time, end_mode, end_time) values
    (A, 'الدوام الجامعي',          'university', 11, 1, 65,   '{"1":{"end_time":"14:45"}}',   'fixed', '08:35', 'fixed', '13:30'),
    (A, 'معهد المحاسبة البريطاني', 'course',     12, 1, 5,    '{"3":{"start_time":"17:30"}}', 'fixed', '17:00', 'fixed', '19:00'),
    (A, 'كورس المحاسبة',           'course',     13, 6, null, '{}',                           'fixed', '17:00', 'fixed', '19:00'),
    (A, 'قراءة الصباح',            'other',      14, 1, 127,  '{"5":{"active":false}}',      'fixed', '06:00', 'fixed', '06:30');

  for rec in
    select * from (values
      (7, array['قراءة الصباح|06:00|06:30','الدوام الجامعي|08:35|13:30']),
      (1, array['قراءة الصباح|06:00|06:30','الدوام الجامعي|08:35|14:45','معهد المحاسبة البريطاني|17:00|19:00']),
      (2, array['قراءة الصباح|06:00|06:30']),
      (3, array['قراءة الصباح|06:00|06:30','معهد المحاسبة البريطاني|17:30|19:00']),
      (5, array[]::text[]),
      (6, array['قراءة الصباح|06:00|06:30','كورس المحاسبة|17:00|19:00'])
    ) as t(dow, expected)
  loop
    w := rec.dow;
    select coalesce(array_agg(x.blk order by x.st), array[]::text[]) into got from (
      select r.title || '|' || e.start_time || '|' || e.end_time as blk, e.start_time as st
      from routines r
      cross join lateral (select
          coalesce(r.day_overrides -> w::text ->> 'start_time', r.start_time) as start_time,
          coalesce(r.day_overrides -> w::text ->> 'end_time',   r.end_time)   as end_time) e
      where r.user_id = A and r.sort_order between 11 and 14 and r.active and r.deleted_at is null
        and ( (coalesce(r.days_mask, 0) <> 0 and ((r.days_mask >> (w - 1)) & 1) = 1)
           or (coalesce(r.days_mask, 0) = 0 and r.day_of_week = w) )
        and (r.day_overrides -> w::text ->> 'active') is distinct from 'false'
    ) x;
    perform p3_t.check('القاعدة R: يوم ISO ' || w || ' => ' || array_to_string(rec.expected, ' ; '), got = rec.expected);
  end loop;

  -- ترقيم البتات: السبت=6 → 32، والأحد=7 → 64، وكل الأيام = 127
  perform p3_t.check('days_mask: bit = isoDow-1 (Mon=1 … Sun=64، كلها=127)',
    (select sum(1 << (d - 1)) from generate_series(1, 7) d) = 127 and (1 << 5) = 32 and (1 << 6) = 64);
  -- day_of_week = أصغر يوم ISO مختار (يطابق عقد المرحلة 3 للقارئين القدامى)
  perform p3_t.check('day_of_week = أصغر يوم في الماسك (65 → 1، 5 → 1، 64 → 7)',
    (select bool_and(r.day_of_week = (select min(d) from generate_series(1, 7) d where ((r.days_mask >> (d - 1)) & 1) = 1))
       from routines r where r.user_id = A and r.days_mask in (65, 5, 64)));
end $$;

-- ───────────── 5) RLS على الأعمدة الجديدة ─────────────
do $$
declare
  n int; ok boolean;
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  B constant uuid := 'bbbbbbbb-0000-0000-0000-00000000000b';
  ra constant uuid := 'c0000000-0000-0000-0000-00000000000a';
  ea constant uuid := 'e0000000-0000-0000-0000-00000000000a';
begin
  perform p3_t.login(B);
  execute 'set local role authenticated';

  select count(*) into n from routines where id = ra;
  perform p3_t.check('RLS: B لا يقرأ روتين A متعدد الأيام', n = 0);
  select count(*) into n from routines where user_id = A and days_mask is not null;
  perform p3_t.check('RLS: B لا يرى أي days_mask لـ A', n = 0);
  select count(*) into n from routines where user_id = A and day_overrides <> '{}';
  perform p3_t.check('RLS: B لا يرى أي day_overrides لـ A', n = 0);
  select count(*) into n from events where id = ea;
  perform p3_t.check('RLS: B لا يقرأ حدث A بأوقاته الفعلية', n = 0);
  select count(*) into n from events where user_id = A and actual_end_at is not null;
  perform p3_t.check('RLS: B لا يرى أي actual_end_at لـ A', n = 0);
  select count(*) into n from user_settings where user_id = A and (wake_prayer is not null or trip_margin_min = 20);
  perform p3_t.check('RLS: B لا يقرأ مراسي نوم A ولا هامش رحلاته', n = 0);

  update routines set days_mask = 127, day_overrides = '{"1":{"active":false}}', margin_min = 0, learn = true where id = ra;
  get diagnostics n = row_count;
  perform p3_t.check('RLS: B لا يعدّل روتين A', n = 0);
  update events set actual_end_at = now(), actual_start_at = now() where id = ea;
  get diagnostics n = row_count;
  perform p3_t.check('RLS: B لا يعدّل الأوقات الفعلية لحدث A', n = 0);
  update user_settings set trip_margin_min = 0, wake_prayer = 'isha', wake_offset_min = 5 where user_id = A;
  get diagnostics n = row_count;
  perform p3_t.check('RLS: B لا يعدّل إعدادات A', n = 0);

  ok := false;
  begin
    insert into routines (user_id, title, day_of_week, days_mask, day_overrides) values (A, 'اختراق', 1, 127, '{"1":{}}');
  exception when insufficient_privilege then ok := true; end;
  perform p3_t.check('RLS: B لا يدرج روتيناً باسم A', ok);
  ok := false;
  begin
    insert into events (user_id, title, starts_at, ends_at, actual_end_at)
      values (A, 'اختراق', '2026-11-22 08:00+00', '2026-11-22 09:00+00', now());
  exception when insufficient_privilege then ok := true; end;
  perform p3_t.check('RLS: B لا يدرج حدثاً بأوقات فعلية باسم A', ok);

  -- ضوابط إيجابية
  update user_settings set trip_margin_min = 25, wake_prayer = 'fajr', wake_offset_min = -5 where user_id = B;
  get diagnostics n = row_count;
  perform p3_t.check('RLS: B يعدّل إعداداته الجديدة (ضابط إيجابي)', n = 1);
  insert into routines (user_id, title, day_of_week, days_mask, day_overrides, from_place_id, to_place_id)
    values (B, 'روتين B', 2, 10, '{"4":{"duration_min":30}}', 'b1000000-0000-0000-0000-00000000000b', 'b2000000-0000-0000-0000-00000000000b');
  perform p3_t.check('RLS: B يدرج روتيناً متعدد الأيام بمساره (ضابط إيجابي)', true);
  update routines set margin_min = 5, learn = false where user_id = B and title = 'روتين B';
  get diagnostics n = row_count;
  perform p3_t.check('RLS: B يعدّل روتينه (ضابط إيجابي)', n = 1);

  -- anon
  execute 'reset role';
  execute 'set local role anon';
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
  n := 0;
  begin select count(*) into n from routines where days_mask is not null;
  exception when insufficient_privilege then n := 0; end;
  perform p3_t.check('RLS: anon لا يقرأ routines.days_mask', n = 0);
  n := 0;
  begin select count(*) into n from events where actual_end_at is not null;
  exception when insufficient_privilege then n := 0; end;
  perform p3_t.check('RLS: anon لا يقرأ events.actual_end_at', n = 0);
  execute 'reset role';

  select count(*) into n from routines
   where id = ra and days_mask = 65 and day_overrides = '{"1":{"end_time":"14:45"}}'::jsonb and learn = true;
  perform p3_t.check('RLS: روتين A لم يتغيّر', n = 1);
  select count(*) into n from events where id = ea and actual_end_at = '2026-11-16 11:30+00';
  perform p3_t.check('RLS: حدث A لم يتغيّر', n = 1);
  select count(*) into n from user_settings where user_id = A and trip_margin_min = 20 and wake_prayer = 'fajr' and wake_offset_min = -10;
  perform p3_t.check('RLS: إعدادات A لم تتغيّر', n = 1);
end $$;

-- ───────────── 6) المزامنة: تغيّر الأعمدة الجديدة يرفع updated_at ─────────────
do $$
declare
  A constant uuid := 'aaaaaaaa-0000-0000-0000-00000000000a';
  old constant timestamptz := '2020-01-01 00:00:00+00';
  ts timestamptz;
begin
  alter table routines disable trigger user; alter table events disable trigger user; alter table user_settings disable trigger user;
  update routines set updated_at = old where id = 'c0000000-0000-0000-0000-00000000000a';
  update events set updated_at = old where id = 'e0000000-0000-0000-0000-00000000000a';
  update user_settings set updated_at = old where user_id = A;
  alter table routines enable trigger user; alter table events enable trigger user; alter table user_settings enable trigger user;

  perform p3_t.login(A);
  execute 'set local role authenticated';
  update routines set day_overrides = '{"1":{"end_time":"15:00"}}' where id = 'c0000000-0000-0000-0000-00000000000a';
  update events set actual_end_at = '2026-11-16 11:40+00' where id = 'e0000000-0000-0000-0000-00000000000a';
  update user_settings set trip_margin_min = 30 where user_id = A;

  select updated_at into ts from routines where id = 'c0000000-0000-0000-0000-00000000000a';
  perform p3_t.check('المزامنة: تعديل day_overrides يرفع updated_at', ts > old and ts = now());
  select updated_at into ts from events where id = 'e0000000-0000-0000-0000-00000000000a';
  perform p3_t.check('المزامنة: تعديل actual_end_at يرفع updated_at', ts > old and ts = now());
  select updated_at into ts from user_settings where user_id = A;
  perform p3_t.check('المزامنة: تعديل trip_margin_min يرفع updated_at', ts > old and ts = now());
  execute 'reset role';
end $$;

-- ───────────── 7) هيكل الأعمدة والقيود (يطابق contracts/phase3_routines.md) ─────────────
do $$
declare r record; n int;
begin
  for r in
    select * from (values
      ('user_settings','bedtime_prayer','USER-DEFINED','YES',null),
      ('user_settings','bedtime_offset_min','integer','NO','0'),
      ('user_settings','wake_prayer','USER-DEFINED','YES',null),
      ('user_settings','wake_offset_min','integer','NO','0'),
      ('user_settings','trip_margin_min','integer','NO','15'),
      ('routines','days_mask','integer','YES',null),
      ('routines','day_overrides','jsonb','NO','''{}''::jsonb'),
      ('routines','from_place_id','uuid','YES',null),
      ('routines','to_place_id','uuid','YES',null),
      ('routines','margin_min','integer','YES',null),
      ('routines','learn','boolean','NO','true'),
      ('events','actual_start_at','timestamp with time zone','YES',null),
      ('events','actual_end_at','timestamp with time zone','YES',null),
      ('events','from_place_id','uuid','YES',null),
      ('events','to_place_id','uuid','YES',null)
    ) as t(tbl, col, typ, nullable, def)
  loop
    select count(*) into n from information_schema.columns
     where table_schema = 'public' and table_name = r.tbl and column_name = r.col
       and data_type = r.typ and is_nullable = r.nullable
       and column_default is not distinct from r.def;
    perform p3_t.check('الهيكل: ' || r.tbl || '.' || r.col || ' (' || r.typ || ', nullable=' || r.nullable || ')', n = 1);
  end loop;

  for r in select * from (values ('user_settings','user_settings_p3_check'), ('routines','routines_p3_check')) as t(tbl, c) loop
    select count(*) into n from pg_constraint where conname = r.c and conrelid = ('public.' || r.tbl)::regclass;
    perform p3_t.check('الهيكل: القيد ' || r.c || ' موجود', n = 1);
  end loop;

  for r in select * from (values ('routines','from_place_id'),('routines','to_place_id'),('events','from_place_id'),('events','to_place_id')) as t(tbl, col) loop
    select count(*) into n from pg_constraint c
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
     where c.contype = 'f' and c.conrelid = ('public.' || r.tbl)::regclass and a.attname = r.col
       and c.confrelid = 'public.places'::regclass and c.confdeltype = 'n';
    perform p3_t.check('الهيكل: ' || r.tbl || '.' || r.col || ' → places(id) on delete set null', n = 1);
  end loop;

  for r in select unnest(array['user_settings','routines','events']) as t loop
    select count(*) into n from pg_policies where schemaname = 'public' and tablename = r.t and roles = array['authenticated']::name[];
    perform p3_t.check('الهيكل: ' || r.t || ' ما زالت أربع سياسات authenticated', n = 4);
  end loop;
end $$;

do $$
declare total int; failed int;
begin
  select count(*), count(*) filter (where not ok) into total, failed from p3_t.results;
  if failed > 0 then raise exception 'PHASE3: % فحص فاشل من %', failed, total; end if;
  raise notice 'PHASE3: نجحت كل الفحوص (%)', total;
end $$;

rollback;
