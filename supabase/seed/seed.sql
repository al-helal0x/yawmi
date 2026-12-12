-- بيانات تجريبية لمستخدم واحد (للتطوير المحلي فقط — لا تُشغَّل على الإنتاج).
-- الدخول:  demo@yawmi.test  /  Demo-Yawmi-2026!
-- أسبوع المستخدم (ISO: الاثنين=1 … الأحد=7؛ days_mask: bit = isoDow-1، الاثنين=1 … الأحد=64):
--   روتين واحد متعدد الأيام لكل نشاط (contracts/phase3_routines.md §2):
--     الدوام الجامعي الأحد+الاثنين (mask 65) 08:35–13:30 مع تخصيص الاثنين: ينتهي 14:45
--     معهد المحاسبة الاثنين+الأربعاء (mask 5) 17:00–19:00 مع تخصيص الأربعاء: يبدأ 17:30
--     قراءة الصباح يومياً (mask 127) 06:00–06:30 وتُعطَّل الجمعة بتخصيص active=false
--     كورس السبت: روتين قديم بـ day_of_week فقط (days_mask = null) لإثبات التوافق
--   رحلتا الدوام مرتبطتان به (anchor_routine_id + anchor_side، 120 د): ذهاب before وعودة after (الاثنين لا عودة: تخصيص active=false)
--   ومواصلات بمسار معروف (from_place_id/to_place_id) للاثنين: جامعة→معهد (105 د)، معهد→بيت (الاثنين والأربعاء).
--   الثلاثاء والخميس: قراءة الصباح فقط ثم فراغ؛ الجمعة: فراغ كامل.
-- المرحلة 4 (contracts/phase4_prayer.md §1): للمستخدم مكانان بعلامة مسجد (places.prayer_venue): «مسجد الحي» mosque_home و«مسجد الجامعة» mosque_campus.
--   user_settings.prayer_settings تُترك NULL عمداً (= كتل الصلاة المولَّدة معطَّلة) فتبقى كل المتجهات والعروض القديمة صحيحة.
--   المكانان kind = 'other' (المسجد ليس نوع مكان) وخارج نطاق (نصف قطر) البيت والجامعة فلا يتداخل معهما أي نطاق، ولا يرتبط بهما روتين.
-- التواريخ نسبية لليوم (الأسبوع الحالي والسابق) فتبقى البيانات حديثة دائماً.
-- قابل لإعادة التشغيل: يحذف المستخدم التجريبي (وكل بياناته بالتتالي) ثم يعيد إنشاءه.
-- افتراض مدوَّن: موقع المستخدم الرياض (UTC+3)، تتوافق أوقات الصلاة مع contracts/test_vectors/free_gaps.json.

create function pg_temp.seed_ts(d date, t time) returns timestamptz
language sql immutable as $$ select (d + t) at time zone 'Asia/Riyadh' $$;

do $seed$
declare
  uid  constant uuid := 'd0000000-0000-4000-8000-000000000001';
  tz   constant text := 'Asia/Riyadh';
  today date := (now() at time zone tz)::date;
  ws    date := today - (((extract(isodow from today)::int - 6) + 7) % 7);  -- بداية الأسبوع الحالي (السبت)
  pw    date := ws - 7;                                                     -- بداية الأسبوع السابق
  d date; dow int; n int;
  p_home uuid; p_uni uuid; p_inst uuid; p_course uuid;
  g_read uuid; g_quran uuid; g_skill uuid; g_study uuid; g_course uuid;
  r_inst uuid; r_uni uuid;
  -- انزياحات (بالدقائق) عن 23:00 و05:30: خارج ±30 = ليلة فائتة (-50 مبكر زائد، 75 متأخر، 50/-40 استيقاظ خارج الهامش)
  bed_off int[] := array[-10, 5, 75, -5, 20, -50, 10];
  wake_off int[] := array[-10, 20, 50, 0, -40];
  d1 date; maghrib_txt text;
  bodies text[] := array[
    'يوم هادئ، أنجزت القراءة وراجعت جدول الأسبوع.',
    'كان الطريق طويلاً لكن استفدت منه بالاستماع إلى كتاب صوتي.',
    'تعبت قليلاً بعد الجامعة، لكن حافظت على ورد القرآن.',
    'يوم فراغ جيد: برمجة ساعة كاملة وقراءة قبل النوم.',
    'أجّلت الدراسة لأن الوقت ضاق، سأعوّضها غداً بإذن الله.',
    'حضرت الكورس وكان مفيداً، دوّنت عدة أفكار لمشروعي.',
    'نمت متأخراً فشعرت بالخمول صباحاً.'];
begin
  -- ── المستخدم التجريبي (يُنشئ مشغّل 0004 صف user_settings تلقائياً) ──
  delete from auth.users where id = uid;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                          confirmation_token, email_change, email_change_token_new, recovery_token)
  values ('00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated', 'demo@yawmi.test',
          crypt('Demo-Yawmi-2026!', gen_salt('bf')), now(),
          '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', '');
  insert into auth.identities (user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (uid, uid::text, jsonb_build_object('sub', uid::text, 'email', 'demo@yawmi.test', 'email_verified', true),
          'email', now(), now(), now());

  update user_settings
     set display_name = 'مستخدم تجريبي', locale = 'ar', timezone = tz, city = 'الرياض',
         latitude = 24.7136, longitude = 46.6753, prayer_method = 3, theme = 'system',
         week_start_day = 6, bedtime_after_isha_min = 90, safety_margin_pct = 10,
         trip_margin_min = 15,
         target_bedtime = '23:00', bedtime_tolerance_min = 30,
         target_wake_time = '05:30', wake_tolerance_min = 30
   where user_id = uid;

  -- ── الأماكن ──
  insert into places (user_id, name, kind, latitude, longitude, radius_m, note) values (uid, 'البيت', 'home', 24.7136, 46.6753, 150, null) returning id into p_home;
  insert into places (user_id, name, kind, latitude, longitude, radius_m, note) values (uid, 'الجامعة', 'university', 24.7240, 46.6190, 300, 'البوابة الشرقية') returning id into p_uni;
  insert into places (user_id, name, kind, latitude, longitude, radius_m, note) values (uid, 'المعهد', 'institute', 24.6877, 46.7219, 200, null) returning id into p_inst;
  insert into places (user_id, name, kind, latitude, longitude, radius_m, note) values (uid, 'مقر الكورس', 'other', 24.7743, 46.7386, 150, 'الطابق الثالث') returning id into p_course;
  -- علامة المسجد (المرحلة 4): prayer_venue على المكان؛ places.kind يبقى 'other'
  insert into places (user_id, name, kind, latitude, longitude, radius_m, note, prayer_venue) values (uid, 'مسجد الحي', 'other', 24.7152, 46.6779, 60, 'قرب البيت', 'mosque_home');
  insert into places (user_id, name, kind, latitude, longitude, radius_m, note, prayer_venue) values (uid, 'مسجد الجامعة', 'other', 24.7278, 46.6196, 60, 'شمال سكن الجامعة', 'mosque_campus');

  -- ── الأهداف الأسبوعية ──
  insert into goals (user_id, title, domain, weekly_target_min, color) values (uid, 'القراءة', 'reading', 300, '#3B82F6') returning id into g_read;
  insert into goals (user_id, title, domain, weekly_target_min, color) values (uid, 'حفظ القرآن', 'quran', 140, '#10B981') returning id into g_quran;
  insert into goals (user_id, title, domain, weekly_target_min, color) values (uid, 'تعلّم البرمجة', 'skill', 240, '#8B5CF6') returning id into g_skill;
  insert into goals (user_id, title, domain, weekly_target_min, color) values (uid, 'مراجعة مواد الجامعة', 'study', 360, '#F59E0B') returning id into g_study;
  insert into goals (user_id, title, domain, weekly_target_min, color) values (uid, 'واجبات الكورس', 'course', 120, '#EF4444') returning id into g_course;

  -- ── القوالب الأسبوعية (routines): كيان واحد لكل نشاط، day_of_week = أصغر يوم ISO في الماسك ──
  -- صباح الأحد والاثنين: قهوة بعد الفجر ثم ارتداء الملابس (mask 65 = الاثنين+الأحد)
  insert into routines (user_id, title, kind, day_of_week, days_mask, sort_order, start_mode, start_prayer, start_offset_min, end_mode, duration_min, color)
    values (uid, 'قهوة', 'other', 1, 65, 1, 'prayer_relative', 'fajr', 20, 'duration', 5, '#A16207');
  insert into routines (user_id, title, kind, day_of_week, days_mask, sort_order, start_mode, end_mode, duration_min, color)
    values (uid, 'ارتداء الملابس', 'other', 1, 65, 2, 'after_previous', 'duration', 20, '#A16207');
  -- قراءة الصباح يومياً (mask 127) وتُعطَّل الجمعة (ISO 5) بتخصيص active=false
  insert into routines (user_id, title, kind, day_of_week, days_mask, day_overrides, sort_order, start_mode, start_time, end_mode, end_time, companion_goal_id, color)
    values (uid, 'قراءة الصباح', 'other', 1, 127, '{"5":{"active":false}}', 3, 'fixed', '06:00', 'fixed', '06:30', g_read, '#3B82F6');
  -- الدوام الجامعي الأحد+الاثنين: روتين واحد، والاثنين ينتهي 14:45 بدل 13:30
  insert into routines (user_id, title, kind, day_of_week, days_mask, day_overrides, sort_order, start_mode, start_time, end_mode, end_time, place_id, color)
    values (uid, 'الدوام الجامعي', 'university', 1, 65, '{"1":{"end_time":"14:45"}}', 5, 'fixed', '08:35', 'fixed', '13:30', p_uni, '#2563EB') returning id into r_uni;
  -- رحلتا الدوام (rule T، contracts/phase3_routines.md §3b): كل رحلة روتين commute عادي مرتبط بالدوام بـ anchor_routine_id + anchor_side،
  -- start_mode = after_previous و end_mode = duration (يتجاهل المحرك حقول البداية). تعمل في أيام الدوام نفسها وتتبع أوقاته الفعلية.
  -- ذهاب (before): تنتهي حيث يبدأ الدوام (08:35 - 120 د = 06:35).
  insert into routines (user_id, title, kind, day_of_week, days_mask, sort_order, start_mode, end_mode, duration_min,
                        place_id, from_place_id, to_place_id, companion_goal_id, anchor_routine_id, anchor_side, learn, color)
    values (uid, 'رحلة: البيت ← الجامعة', 'commute', 1, 65, 4, 'after_previous', 'duration', 120,
            p_uni, p_home, p_uni, g_read, r_uni, 'before', false, '#64748B');
  -- عودة (after): تبدأ حيث ينتهي الدوام. الاثنين لا عودة إلى البيت (يذهب إلى المعهد) فيُعطَّلها تخصيص الاثنين active=false.
  insert into routines (user_id, title, kind, day_of_week, days_mask, day_overrides, sort_order, start_mode, end_mode, duration_min,
                        place_id, from_place_id, to_place_id, companion_goal_id, anchor_routine_id, anchor_side, learn, color)
    values (uid, 'رحلة: الجامعة ← البيت', 'commute', 1, 65, '{"1":{"active":false}}', 6, 'after_previous', 'duration', 120,
            p_home, p_uni, p_home, g_read, r_uni, 'after', false, '#64748B');
  -- الاثنين فقط: من الجامعة إلى المعهد (هامش مخصّص 10 د بدل هامش الإعدادات)
  insert into routines (user_id, title, kind, day_of_week, days_mask, sort_order, start_mode, end_mode, duration_min, place_id, from_place_id, to_place_id, margin_min, color)
    values (uid, 'مواصلات إلى المعهد', 'commute', 1, 1, 7, 'after_previous', 'duration', 105, p_inst, p_uni, p_inst, 10, '#64748B');
  -- معهد المحاسبة الاثنين+الأربعاء: الأربعاء يبدأ 17:30
  insert into routines (user_id, title, kind, day_of_week, days_mask, day_overrides, sort_order, start_mode, start_time, end_mode, end_time, place_id, color)
    values (uid, 'معهد المحاسبة البريطاني', 'course', 1, 5, '{"3":{"start_time":"17:30"}}', 8, 'fixed', '17:00', 'fixed', '19:00', p_inst, '#0EA5E9') returning id into r_inst;
  -- الاثنين والأربعاء: العودة من المعهد إلى البيت
  insert into routines (user_id, title, kind, day_of_week, days_mask, sort_order, start_mode, end_mode, duration_min, place_id, from_place_id, to_place_id, color)
    values (uid, 'مواصلات من المعهد للبيت', 'commute', 1, 5, 9, 'after_previous', 'duration', 60, p_home, p_inst, p_home, '#64748B');
  -- السبت: روتين قديم بلا days_mask (day_of_week فقط) لإثبات التوافق مع الصفوف القديمة
  insert into routines (user_id, title, kind, day_of_week, sort_order, start_mode, start_time, end_mode, end_time, place_id, color)
    values (uid, 'كورس المحاسبة', 'course', 6, 10, 'fixed', '17:00', 'fixed', '19:00', p_course, '#DC2626');

  -- ── أحداث (استثناءات وحالات خاصة) ──
  -- استثناء ليوم واحد: ألغي المعهد يوم الأربعاء هذا الأسبوع (status = skipped يلغي كتلة الروتين في ذلك التاريخ)
  insert into events (user_id, title, kind, starts_at, ends_at, status, place_id, routine_id, notes, is_exception)
    values (uid, 'معهد المحاسبة البريطاني', 'course', pg_temp.seed_ts(ws + 4, '17:30'), pg_temp.seed_ts(ws + 4, '19:00'),
            'skipped', p_inst, r_inst, 'أُلغيت جلسة هذا الأسبوع', true);
  insert into events (user_id, title, kind, starts_at, ends_at, status, place_id, notes)
    values (uid, 'موعد الطبيب', 'other', pg_temp.seed_ts(ws, '09:00'), pg_temp.seed_ts(ws, '10:00'), 'planned', null, 'عيادة الأسنان');
  insert into events (user_id, title, kind, starts_at, ends_at, status, place_id, notes)
    values (uid, 'محاضرة تعويضية', 'university', pg_temp.seed_ts(pw + 3, '15:00'), pg_temp.seed_ts(pw + 3, '16:30'), 'done', p_uni, null);

  -- مرات منجزة من روتين المعهد بأوقات فعلية (§4): starts_at/ends_at = الخطة الأصلية لذلك التاريخ،
  -- و actual_* ما حدث. مفتاح التعلّم = (الروتين، يوم الأسبوع): الاثنين وحده هنا يحصل على متوسط.
  -- انحرافات نهاية الاثنين: -10 و 0 و -5 (ويُضاف 0 للخطة نفسها لأن العدد < 8).
  insert into events (user_id, title, kind, starts_at, ends_at, status, place_id, routine_id, is_exception, actual_start_at, actual_end_at)
    select uid, 'معهد المحاسبة البريطاني', 'course',
           pg_temp.seed_ts(x.day, x.plan_start), pg_temp.seed_ts(x.day, '19:00'), 'done', p_inst, r_inst, true,
           pg_temp.seed_ts(x.day, x.plan_start), pg_temp.seed_ts(x.day, '19:00') + make_interval(mins => x.dev)
    from (values (pw + 2, '17:00'::time, -10),    -- الاثنين الماضي: انتهى مبكراً 10 د
                 (pw - 5, '17:00'::time, 0),      -- الاثنين قبله: في موعده
                 (pw - 12, '17:00'::time, -5),    -- وقبله: مبكراً 5 د
                 (pw + 4, '17:30'::time, -5)      -- الأربعاء الماضي (يتعلم بمفتاح مستقل)
         ) as x(day, plan_start, dev);

  -- رحلة مفاجئة لمرة واحدة بين مكانين (حدث commute مع from/to)، وليست روتيناً
  insert into events (user_id, title, kind, starts_at, ends_at, status, place_id, from_place_id, to_place_id, notes)
    values (uid, 'توصيل إلى مقر الكورس', 'commute', pg_temp.seed_ts(ws + 5, '11:00'), pg_temp.seed_ts(ws + 5, '11:45'),
            'planned', p_course, p_home, p_course, 'رحلة طارئة لمرة واحدة');

  -- ── رحلات، نوم، أنشطة: للأسبوع السابق والحالي حتى اليوم ──
  n := 0;
  for d in select generate_series(pw, ws + 6, interval '1 day')::date loop
    exit when d > today;
    dow := extract(isodow from d)::int;
    n := n + 1;

    if dow = 7 then
      insert into trips (user_id, from_place_id, to_place_id, started_at, ended_at, duration_min, distance_m, source)
        values (uid, p_home, p_uni, pg_temp.seed_ts(d, '05:55'), pg_temp.seed_ts(d, '07:53'), 118, 62000, 'auto'),
               (uid, p_uni, p_home, pg_temp.seed_ts(d, '13:30'), pg_temp.seed_ts(d, '15:35'), 125, 62000, 'auto');
    elsif dow = 1 then
      insert into trips (user_id, from_place_id, to_place_id, started_at, ended_at, duration_min, distance_m, source)
        values (uid, p_home, p_uni, pg_temp.seed_ts(d, '05:55'), pg_temp.seed_ts(d, '07:50'), 115, 62000, 'auto'),
               (uid, p_uni, p_inst, pg_temp.seed_ts(d, '12:30'), pg_temp.seed_ts(d, '13:20'), 50, 18000, 'manual'),
               (uid, p_inst, p_home, pg_temp.seed_ts(d, '17:30'), pg_temp.seed_ts(d, '18:35'), 65, 21000, 'auto');
    end if;

    -- نوم الليلة السابقة (يُنسب ليوم الاستيقاظ d). الانزياحات تنتج ليالي محققة وفائتة
    -- بالنسبة لـ 23:00 ± 30 و05:30 ± 30؛ وكل ليلة سابعة بلا سجل (لا تُحتسب لا نجاحاً ولا فشلاً).
    if n % 7 <> 5 then
      insert into sleep_logs (user_id, sleep_start, sleep_end, source, quality, notes)
        values (uid, pg_temp.seed_ts(d - 1, '23:00') + make_interval(mins => bed_off[1 + (n % 7)]),
                     pg_temp.seed_ts(d, '05:30') + make_interval(mins => wake_off[1 + (n % 5)]),
                     case when n % 3 = 0 then 'manual' else 'watch' end::sleep_source,
                     3 + (n % 3), case when n % 4 = 0 then 'استيقظت مرتين' else null end);
    end if;

    -- قراءة يومية
    insert into activities (user_id, goal_id, title, domain, started_at, duration_min, status, notes)
      values (uid, g_read, 'قراءة كتاب', 'reading', pg_temp.seed_ts(d, '21:00'), 30 + (n % 3) * 10,
              (case when d < today then 'done' else 'planned' end)::activity_status, null);

    -- أيام الفراغ (الثلاثاء/الخميس/الجمعة): قرآن + برمجة أو دراسة
    if dow in (2, 4, 5) then
      insert into activities (user_id, goal_id, title, domain, started_at, duration_min, status)
        values (uid, g_quran, 'مراجعة المحفوظ', 'quran', pg_temp.seed_ts(d, '06:30'), 25,
                (case when d < today then 'done' else 'planned' end)::activity_status);
      insert into activities (user_id, goal_id, title, domain, started_at, duration_min, status)
        values (uid, case when dow = 5 then g_study else g_skill end,
                case when dow = 5 then 'مراجعة مادة الخوارزميات' else 'تمارين برمجة' end,
                case when dow = 5 then 'study' else 'skill' end::goal_domain,
                pg_temp.seed_ts(d, '10:00'), 90,
                (case when d < today then 'done' else 'planned' end)::activity_status);
    end if;

    -- يوما الكورس: واجبات بعد الجلسة
    if dow in (6, 3) and d < today then
      insert into activities (user_id, goal_id, title, domain, started_at, duration_min, status)
        values (uid, g_course, 'واجب الكورس', 'course', pg_temp.seed_ts(d, '20:00'), 45, 'done');
    end if;
  end loop;

  -- نشاط مؤجَّل في الأسبوع السابق
  insert into activities (user_id, goal_id, title, domain, started_at, duration_min, status, notes)
    values (uid, g_study, 'مراجعة الفصل الثالث', 'study', pg_temp.seed_ts(pw + 5, '16:00'), 60, 'postponed', 'ضاق الوقت');

  -- ── اليوميات: آخر 7 أيام ──
  n := 0;
  for d in select generate_series(today - 6, today, interval '1 day')::date loop
    n := n + 1;
    insert into journal_entries (user_id, entry_date, body, mood, energy)
      values (uid, d, bodies[1 + (n % array_length(bodies, 1))], 2 + (n % 4), 2 + ((n * 2) % 4));
  end loop;

  -- ── الأفكار (صندوق Quick Capture) ──
  insert into ideas (user_id, title, body, kind, status, priority, tags, source, link_url, pinned, created_at, updated_at) values
    (uid, 'كتاب: العادات الذرية', 'أقرؤه خلال مواصلات الأحد والاثنين.', 'book', 'active', 2, '{قراءة,عادات}', 'typed', null, true, now() - interval '9 days', now() - interval '9 days'),
    (uid, 'تطبيق لتتبّع الماء', 'فكرة مشروع صغير بـ Flutter مع تذكيرات.', 'project', 'inbox', 1, '{مشروع,flutter}', 'voice', null, false, now() - interval '6 days', now() - interval '6 days'),
    (uid, 'خطة حفظ جزء عمّ', 'نصف صفحة يومياً بعد الفجر.', 'plan', 'active', 3, '{قرآن}', 'typed', null, true, now() - interval '5 days', now() - interval '5 days'),
    (uid, 'تعلّم SQL المتقدم', 'نوافذ التحليل وفهارس البحث.', 'skill', 'inbox', 0, '{برمجة,قواعد}', 'typed', null, false, now() - interval '4 days', now() - interval '4 days'),
    (uid, 'مقال عن إدارة الوقت', 'وصلني من صديق، أقرؤه لاحقاً.', 'other', 'inbox', 0, '{مقالات}', 'share', 'https://example.com/time-management', false, now() - interval '3 days', now() - interval '3 days'),
    (uid, 'تجديد بطاقة الجامعة', null, 'task', 'inbox', 2, '{جامعة}', 'typed', null, false, now() - interval '3 days', now() - interval '3 days'),
    (uid, 'كتاب أقرؤه بعد الاختبارات', 'رواية من قائمة الأصدقاء.', 'book', 'inbox', 0, '{قراءة}', 'voice', null, false, now() - interval '2 days', now() - interval '2 days'),
    (uid, 'ملخص محاضرة الخوارزميات', 'أرتّب الملاحظات في ملف واحد قبل الاختبار.', 'task', 'active', 3, '{جامعة,دراسة}', 'typed', null, false, now() - interval '1 day', now() - interval '1 day'),
    (uid, 'فكرة: لوحة إنجاز أسبوعية على الجدار', null, 'project', 'archived', 0, '{}', 'typed', null, false, now() - interval '20 days', now() - interval '12 days'),
    (uid, 'رحلة نهاية الأسبوع', 'اختيار وجهة قريبة بعد الاختبارات.', 'plan', 'inbox', 1, '{سفر}', 'voice', null, false, now() - interval '2 hours', now() - interval '2 hours');
  update ideas set remind_at = pg_temp.seed_ts(today + 2, '20:00') where user_id = uid and title = 'تجديد بطاقة الجامعة';

  -- ── مهمتان سريعتان (contracts/phase3_routines.md §8): صف ideas بـ kind='task'؛ status: active = مفتوحة، done = منجزة؛ مستعجلة = priority 3 ──
  insert into ideas (user_id, title, body, kind, status, priority, tags, source, remind_date, created_at, updated_at) values
    (uid, 'حجز موعد تجديد الإقامة', null, 'task', 'active', 3, '{}', 'typed', today, now() - interval '3 hours', now() - interval '3 hours'),   -- مستعجلة، موعدها اليوم
    (uid, 'طباعة جدول الاختبارات', null, 'task', 'done', 1, '{}', 'typed', null, now() - interval '1 day', now() - interval '2 hours');          -- منجزة

  -- ── مواقيت الصلاة المخزَّنة (من متجه الاختبار، بانزياح دقيقة لكل يوم) ──
  for d in select generate_series(today - 1, today + 7, interval '1 day')::date loop
    insert into prayer_cache (user_id, date, latitude, longitude, method, fajr, sunrise, dhuhr, asr, maghrib, isha)
    values (uid, d, 24.7136, 46.6753, 3,
            to_char(time '05:10' + make_interval(mins => d - date '2026-11-15'), 'HH24:MI'),
            to_char(time '06:30' + make_interval(mins => d - date '2026-11-15'), 'HH24:MI'),
            to_char(time '11:40', 'HH24:MI'),
            to_char(time '14:30', 'HH24:MI'),
            to_char(time '16:55' - make_interval(mins => d - date '2026-11-15'), 'HH24:MI'),
            to_char(time '18:20' - make_interval(mins => d - date '2026-11-15'), 'HH24:MI'));
  end loop;

  -- ── ربط بالصلاة (المرحلة 2) ──
  -- حدث غداً قبل المغرب بـ 30 دقيقة: starts_at المحسوبة = وقت المغرب المخزَّن − 30 (وفق algorithms.md §5)
  d1 := today + 1;
  select maghrib into maghrib_txt from prayer_cache where user_id = uid and date = d1 and method = 3;
  insert into events (user_id, title, kind, starts_at, ends_at, status, notes, anchor_prayer, anchor_offset_min)
    values (uid, 'مشي قبل المغرب', 'other',
            pg_temp.seed_ts(d1, maghrib_txt::time - interval '30 minutes'),
            pg_temp.seed_ts(d1, maghrib_txt::time - interval '30 minutes' + interval '45 minutes'),
            'planned', 'مرتبط بالمغرب: −30', 'maghrib', -30);

  -- فكرة مهمة بتذكير عند الفجر غداً
  insert into ideas (user_id, title, body, kind, status, priority, tags, source, remind_prayer, remind_offset_min, remind_date)
    values (uid, 'مراجعة ملخص الخوارزميات بعد الفجر', 'عشر دقائق قبل الخروج للجامعة.', 'task', 'active', 3,
            '{دراسة}', 'typed', 'fajr', 0, d1);
end
$seed$;
