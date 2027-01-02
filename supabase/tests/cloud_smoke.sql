-- cloud_smoke.sql — فحص جاهزية قاعدة Supabase السحابية بعد تطبيق الهجرات. **للقراءة فقط**: لا إدراج ولا تعديل ولا حذف ولا DDL.
--   * أول أمر ينفّذه السكربت يجعل المعاملة للقراءة فقط (transaction_read_only = on)، فأي كتابة تُرفض من PostgreSQL نفسه.
--   * يعمل بامتيازات من يشغّله (محرّر SQL في لوحة Supabase يكفي؛ لا يحتاج service_role ولا كلمة سر القاعدة).
--   * يجمع **كل** المشكلات ثم يفشل مرة واحدة برسالة تسردها؛ وإن نجح كل شيء يعيد صفاً واحداً: CLOUD SMOKE: ok
-- التشغيل (أيٌّ مما يلي):
--   1) لوحة Supabase ← SQL Editor ← الصق محتوى الملف ← Run.   (انظر docs/deploy/SUPABASE_CLOUD_QUICKSTART.md)
--   2) psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/cloud_smoke.sql

do $smoke$
declare
  -- يجعل بقية هذه المعاملة للقراءة فقط (يمكن تشديد الوضع إلى on في أي وقت، والعكس ممنوع)
  _ro text := set_config('transaction_read_only', 'on', true);

  tbls constant text[] := array['user_settings', 'places', 'goals', 'routines', 'events', 'trips',
                                'sleep_logs', 'activities', 'journal_entries', 'ideas', 'prayer_cache', 'quran_segments', 'quran_tests', 'habits', 'habit_logs', 'step_lists', 'step_logs'];
  t text;
  n int;
  def text;
  rec record;
  ok boolean;
  problems text[] := array[]::text[];
  checks int := 0;
  missing_priv text[];
  missing_0013 text[];
  fix_hint constant text := E'\n    الإصلاح: طبّق الهجرة 0012_api_grants.sql، ولجدولي القرآن 0014_quran.sql (الخطوتان 5 و11 في SUPABASE_CLOUD_QUICKSTART.md؛ بـ db push --remote أو بلصقها في SQL Editor) ثم أعد هذا السكربت.';
begin
  ---------------------------------------------------------------- 1) الجداول الـ17 (أساسية، في public)
  for t in select unnest(tbls) loop
    checks := checks + 1;
    select count(*) into n from pg_class c join pg_namespace s on s.oid = c.relnamespace
     where s.nspname = 'public' and c.relname = t and c.relkind in ('r', 'p');
    if n <> 1 then problems := array_append(problems, (format('الجدول public.%s غير موجود (هل طُبّقت الهجرة %s كاملة؟)', t, case when t like 'quran\_%%' then '0014' else '0001' end))::text); end if;
  end loop;

  ---------------------------------------------------------------- 2) RLS مفعّلة على كل جدول
  for t in select unnest(tbls) loop
    checks := checks + 1;
    select count(*) into n from pg_class c join pg_namespace s on s.oid = c.relnamespace
     where s.nspname = 'public' and c.relname = t and c.relrowsecurity;
    if n = 0 and exists (select 1 from pg_class c join pg_namespace s on s.oid = c.relnamespace where s.nspname = 'public' and c.relname = t) then
      problems := array_append(problems, (format('RLS غير مفعّلة على public.%s (خطر: بياناته مكشوفة لكل مستخدم مسجَّل)', t))::text);
    end if;
  end loop;

  ---------------------------------------------------------------- 3) أربع سياسات لكل جدول (SELECT/INSERT/UPDATE/DELETE) للدور authenticated فقط
  for t in select unnest(tbls) loop
    checks := checks + 1;
    select count(*) into n from pg_policies where schemaname = 'public' and tablename = t;
    if n <> 4 then
      problems := array_append(problems, (format('public.%s فيه %s سياسة RLS والمتوقع 4', t, n))::text);
    else
      select count(distinct cmd) into n from pg_policies
       where schemaname = 'public' and tablename = t and cmd in ('SELECT', 'INSERT', 'UPDATE', 'DELETE');
      if n <> 4 then problems := array_append(problems, (format('سياسات public.%s لا تغطي الأوامر الأربعة SELECT/INSERT/UPDATE/DELETE', t))::text); end if;
      select count(*) into n from pg_policies where schemaname = 'public' and tablename = t and roles <> array['authenticated']::name[];
      if n > 0 then problems := array_append(problems, (format('public.%s فيه سياسة لدور غير authenticated', t))::text); end if;
    end if;
  end loop;

  ---------------------------------------------------------------- 4) الدوران authenticated و anon موجودان
  checks := checks + 1;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then problems := array_append(problems, ('الدور authenticated غير موجود (هل هذه قاعدة Supabase؟)')::text); end if;
  checks := checks + 1;
  if not exists (select 1 from pg_roles where rolname = 'anon') then problems := array_append(problems, ('الدور anon غير موجود (هل هذه قاعدة Supabase؟)')::text); end if;

  ---------------------------------------------------------------- 5) صلاحيات الجداول للدور authenticated (مشروع Supabase جديد لا يمنحها تلقائياً)
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    missing_priv := array[]::text[];
    for t in select unnest(tbls) loop
      if to_regclass(format('public.%I', t)) is not null then
        -- كل صلاحية على حدة: has_table_privilege بقائمة أوامر يعيد true إن وُجدت واحدة منها فقط
        for def in select unnest(array['SELECT', 'INSERT', 'UPDATE', 'DELETE']) loop
          checks := checks + 1;
          if not has_table_privilege('authenticated', format('public.%I', t), def) then
            missing_priv := missing_priv || format('%s(%s)', t, def);
          end if;
        end loop;
      end if;
    end loop;
    if array_length(missing_priv, 1) > 0 then
      problems := array_append(problems, ((format('الدور authenticated ينقصه (جدول(أمر)): %s. التطبيق سيرى خطأ «permission denied for table» (42501) رغم سلامة RLS.',
                                      array_to_string(missing_priv, ', ')) || fix_hint))::text);
    end if;
  end if;

  ---------------------------------------------------------------- 6) العمودان الجديدان وقيداهما (الهجرة 0011)
  -- (pg_attribute لا information_schema: الأخيرة تُخفي الأعمدة عمّن لا يملك صلاحية على الجدول)
  checks := checks + 1;
  select count(*) into n from pg_attribute a
   where a.attrelid = to_regclass('public.user_settings') and a.attname = 'prayer_settings' and not a.attisdropped
     and a.atttypid = 'jsonb'::regtype and not a.attnotnull and not a.atthasdef;
  if n <> 1 then problems := array_append(problems, 'user_settings.prayer_settings غير موجود بالشكل المتوقع (jsonb, nullable, بلا افتراضي) — الهجرة 0011'); end if;

  checks := checks + 1;
  select count(*) into n from pg_attribute a
   where a.attrelid = to_regclass('public.places') and a.attname = 'prayer_venue' and not a.attisdropped
     and a.atttypid = 'text'::regtype and not a.attnotnull and not a.atthasdef;
  if n <> 1 then problems := array_append(problems, 'places.prayer_venue غير موجود بالشكل المتوقع (text, nullable, بلا افتراضي) — الهجرة 0011'); end if;

  checks := checks + 1;
  select pg_get_constraintdef(oid) into def from pg_constraint
   where conname = 'user_settings_prayer_check' and conrelid = to_regclass('public.user_settings') and contype = 'c' and convalidated;
  if def is null or def not like '%jsonb_typeof%' or def not like '%object%' then
    problems := array_append(problems, ('القيد user_settings_prayer_check مفقود أو لا يقصر prayer_settings على NULL/كائن JSON')::text);
  end if;

  checks := checks + 1;
  select pg_get_constraintdef(oid) into def from pg_constraint
   where conname = 'places_prayer_venue_check' and conrelid = to_regclass('public.places') and contype = 'c' and convalidated;
  if def is null or def not like '%mosque_home%' or def not like '%mosque_campus%' or def not like '%mosque_travel%' then
    problems := array_append(problems, ('القيد places_prayer_venue_check مفقود أو لا يحصر prayer_venue في القيم الثلاث')::text);
  end if;

  ---------------------------------------------------------------- 7) مشغّل updated_at (BEFORE UPDATE، مفعَّل) على كل جدول
  for t in select unnest(tbls) loop
    checks := checks + 1;
    select count(*) into n from pg_trigger g
     where g.tgrelid = to_regclass(format('public.%I', t)) and g.tgname = t || '_set_updated'
       and not g.tgisinternal and g.tgenabled = 'O' and (g.tgtype & 2) = 2 and (g.tgtype & 16) = 16;
    if n <> 1 and to_regclass(format('public.%I', t)) is not null then
      problems := array_append(problems, (format('مشغّل %s_set_updated (BEFORE UPDATE) مفقود أو معطَّل على public.%s: المزامنة لن ترى التعديلات', t, t))::text);
    end if;
  end loop;

  ---------------------------------------------------------------- 8) فحوص إضافية لما يتعطّل عادةً (للقراءة فقط أيضاً)
  -- 8أ) قيود المراحل 2–3 ومشغّلات «المالك نفسه» (0010) ومشغّل إنشاء الإعدادات (0004)
  checks := checks + 1;
  select count(*) into n from pg_constraint where contype = 'c' and convalidated and conname in (
    'user_settings_p2_check', 'events_anchor_check', 'ideas_remind_check', 'user_settings_p3_check', 'routines_p3_check', 'routines_p3b_check');
  if n <> 6 then problems := array_append(problems, (format('قيود المرحلتين 2 و3: وُجد %s من 6 (الهجرات 0007–0009)', n))::text); end if;

  checks := checks + 1;
  select count(*) into n from pg_trigger where tgname like '%\_same\_owner' and not tgisinternal and tgenabled = 'O';
  if n <> 9 then problems := array_append(problems, (format('مشغّلات *_same_owner: وُجد %s من 9 (الهجرات 0010 و0014 و0015 و0016 و0018)', n))::text); end if;

  checks := checks + 1;
  select count(*) into n from pg_trigger g join pg_class c on c.oid = g.tgrelid join pg_namespace s on s.oid = c.relnamespace
   where g.tgname = 'on_auth_user_created' and s.nspname = 'auth' and c.relname = 'users' and not g.tgisinternal and g.tgenabled = 'O';
  if n <> 1 then problems := array_append(problems, ('المشغّل on_auth_user_created على auth.users مفقود (الهجرة 0004): المستخدم الجديد لن يحصل على صف user_settings')::text); end if;

  -- 8ب) Realtime
  checks := checks + 1;
  select count(*) into n from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = any (tbls);
  if n <> 17 then problems := array_append(problems, (format('منشور supabase_realtime يحوي %s من 17 جدولاً', n))::text); end if;

  -- 8ج) الدالة والعرض
  checks := checks + 1;
  if to_regprocedure('public.search_ideas(text)') is null then
    problems := array_append(problems, ('الدالة search_ideas(text) مفقودة (الهجرة 0003)')::text);
  elsif exists (select 1 from pg_roles where rolname = 'authenticated') and not has_function_privilege('authenticated', 'public.search_ideas(text)', 'EXECUTE') then
    problems := array_append(problems, ('الدور authenticated لا يملك EXECUTE على search_ideas(text)')::text);
  end if;

  checks := checks + 1;
  select count(*) into n from pg_class c join pg_namespace s on s.oid = c.relnamespace
   where s.nspname = 'public' and c.relname = 'v_week_activity_totals' and c.relkind = 'v'
     and coalesce(c.reloptions, array[]::text[]) @> array['security_invoker=true'];
  if n <> 1 then problems := array_append(problems, ('العرض v_week_activity_totals مفقود أو ليس security_invoker (الهجرة 0006)')::text); end if;

  -- 8د) حاوية الصوت الخاصة (قد لا يملك المستخدم صلاحية قراءة storage.buckets: نتخطّى حينئذٍ ولا نفشل)
  checks := checks + 1;
  begin
    select count(*) into n from storage.buckets where id = 'journal-audio' and public = false;
    if n <> 1 then problems := array_append(problems, ('حاوية journal-audio مفقودة أو عامة (الهجرة 0002)')::text); end if;
  exception when insufficient_privilege or undefined_table or invalid_schema_name then
    raise notice 'CLOUD SMOKE: تُخطّي فحص حاوية journal-audio (لا صلاحية قراءة storage.buckets) — تحقق منها يدوياً في Storage';
  end;

  ---------------------------------------------------------------- 9) أعمدة الهجرة 0013 وقيودها الستة (الوضع الميداني، الصفحات، تذكير المهام)
  missing_0013 := array[]::text[];
  for rec in select * from (values
      ('user_settings', 'field_mode'), ('user_settings', 'field_state'),
      ('goals', 'unit'), ('goals', 'weekly_target_pages'),
      ('activities', 'pages'),
      ('ideas', 'remind_before_min'), ('ideas', 'group_name')
    ) as v(tbl, col) loop
    checks := checks + 1;
    if not exists (select 1 from information_schema.columns
                    where table_schema = 'public' and table_name = rec.tbl and column_name = rec.col) then
      missing_0013 := array_append(missing_0013, format('العمود %s.%s', rec.tbl, rec.col));
    end if;
  end loop;

  for rec in select * from (values
      ('user_settings', 'user_settings_field_state_check'),
      ('goals', 'goals_unit_check'), ('goals', 'goals_weekly_target_pages_check'),
      ('activities', 'activities_pages_check'),
      ('ideas', 'ideas_remind_before_check'), ('ideas', 'ideas_group_name_check')
    ) as v(tbl, con) loop
    checks := checks + 1;
    if not exists (select 1 from pg_constraint
                    where conname = rec.con and conrelid = to_regclass(format('public.%I', rec.tbl))
                      and contype = 'c' and convalidated) then
      missing_0013 := array_append(missing_0013, format('القيد %s', rec.con));
    end if;
  end loop;

  if array_length(missing_0013, 1) > 0 then
    problems := array_append(problems, format('الهجرة 0013 غير مطبَّقة أو ناقصة. الغائب: %s. الإصلاح: طبّق 0013_phase4_field.sql ثم أعد هذا السكربت.',
                                              array_to_string(missing_0013, '، ')));
  end if;

  ---------------------------------------------------------------- 10) الهجرة 0014: إعداد القرآن وقيود الجدولين ومشغّل المالك
  checks := checks + 1;
  if not exists (select 1 from pg_attribute a
                  where a.attrelid = to_regclass('public.user_settings') and a.attname = 'quran' and not a.attisdropped
                    and a.atttypid = 'jsonb'::regtype and not a.attnotnull) then
    problems := array_append(problems, 'العمود user_settings.quran مفقود أو بشكل غير متوقع — الهجرة 0014'::text);
  end if;

  for rec in select * from (values
      ('user_settings', 'user_settings_quran_check'),
      ('quran_segments', 'quran_segments_range_check'),
      ('quran_tests', 'quran_tests_result_check')
    ) as v(tbl, con) loop
    checks := checks + 1;
    if not exists (select 1 from pg_constraint
                    where conname = rec.con and conrelid = to_regclass(format('public.%I', rec.tbl))
                      and contype = 'c' and convalidated) then
      problems := array_append(problems, format('القيد %s مفقود — الهجرة 0014', rec.con));
    end if;
  end loop;

  checks := checks + 1;
  if not exists (select 1 from pg_trigger where tgrelid = to_regclass('public.quran_tests')
                  and tgname = 'quran_tests_same_owner' and not tgisinternal and tgenabled = 'O') then
    problems := array_append(problems, 'المشغّل quran_tests_same_owner مفقود أو معطَّل — الهجرة 0014'::text);
  end if;

  ---------------------------------------------------------------- النتيجة
  if array_length(problems, 1) > 0 then
    raise exception E'CLOUD SMOKE FAILED (% مشكلة من % فحصاً):\n - %', array_length(problems, 1), checks, array_to_string(problems, E'\n - ');
  end if;
  raise notice 'CLOUD SMOKE: % فحصاً نجحت كلها', checks;
end
$smoke$;

select 'CLOUD SMOKE: ok' as result;
