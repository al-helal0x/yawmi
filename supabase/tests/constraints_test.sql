-- اختبار قيود التحقق في 0005_constraints.sql: القيمة الصحيحة تُقبل والخاطئة ترفع check_violation.
-- التشغيل: psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/constraints_test.sql   (داخل معاملة تُلغى)

begin;

create temp table results (name text, ok boolean);

create function pg_temp.bad(name text, stmt text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
    insert into results values (name, false);
    raise exception 'CONSTRAINT FAIL (قُبلت قيمة خاطئة): %', name;
  exception when check_violation then
    insert into results values (name, true);
  end;
end $$;

create function pg_temp.good(name text, stmt text) returns void language plpgsql as $$
begin
  execute stmt;
  insert into results values (name, true);
end $$;

insert into auth.users (id, email) values ('cccccccc-0000-0000-0000-00000000000c', 'c@test.local');

-- day_of_week 1..7
select pg_temp.good('routines.day_of_week = 1 مقبول', $$insert into routines (user_id,title,day_of_week) values ('cccccccc-0000-0000-0000-00000000000c','x',1)$$);
select pg_temp.good('routines.day_of_week = 7 مقبول', $$insert into routines (user_id,title,day_of_week) values ('cccccccc-0000-0000-0000-00000000000c','x',7)$$);
select pg_temp.bad ('routines.day_of_week = 0 مرفوض', $$insert into routines (user_id,title,day_of_week) values ('cccccccc-0000-0000-0000-00000000000c','x',0)$$);
select pg_temp.bad ('routines.day_of_week = 8 مرفوض', $$insert into routines (user_id,title,day_of_week) values ('cccccccc-0000-0000-0000-00000000000c','x',8)$$);

-- صيغة HH:MM
select pg_temp.good('routines.start_time = 08:30 مقبول', $$insert into routines (user_id,title,day_of_week,start_time,end_time) values ('cccccccc-0000-0000-0000-00000000000c','x',1,'08:30','23:59')$$);
select pg_temp.good('routines.start_time = 00:00 مقبول', $$insert into routines (user_id,title,day_of_week,start_time) values ('cccccccc-0000-0000-0000-00000000000c','x',1,'00:00')$$);
select pg_temp.good('routines.start_time = null مقبول', $$insert into routines (user_id,title,day_of_week,start_time) values ('cccccccc-0000-0000-0000-00000000000c','x',1,null)$$);
select pg_temp.bad ('routines.start_time = 24:00 مرفوض', $$insert into routines (user_id,title,day_of_week,start_time) values ('cccccccc-0000-0000-0000-00000000000c','x',1,'24:00')$$);
select pg_temp.bad ('routines.start_time = 8:30 مرفوض (بلا صفر)', $$insert into routines (user_id,title,day_of_week,start_time) values ('cccccccc-0000-0000-0000-00000000000c','x',1,'8:30')$$);
select pg_temp.bad ('routines.start_time = 08:60 مرفوض', $$insert into routines (user_id,title,day_of_week,start_time) values ('cccccccc-0000-0000-0000-00000000000c','x',1,'08:60')$$);
select pg_temp.bad ('routines.end_time نص عشوائي مرفوض', $$insert into routines (user_id,title,day_of_week,end_time) values ('cccccccc-0000-0000-0000-00000000000c','x',1,'abc')$$);
select pg_temp.bad ('routines.end_time = 12:00:00 مرفوض (ثوانٍ)', $$insert into routines (user_id,title,day_of_week,end_time) values ('cccccccc-0000-0000-0000-00000000000c','x',1,'12:00:00')$$);
select pg_temp.good('prayer_cache أوقات صحيحة مقبولة', $$insert into prayer_cache (user_id,date,latitude,longitude,method,fajr,sunrise,dhuhr,asr,maghrib,isha) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-15',1,1,3,'05:10','06:30','11:40','14:30','16:55','18:20')$$);
select pg_temp.bad ('prayer_cache وقت بصيغة خاطئة مرفوض', $$insert into prayer_cache (user_id,date,latitude,longitude,method,fajr,sunrise,dhuhr,asr,maghrib,isha) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-16',1,1,3,'5:10 (EET)','06:30','11:40','14:30','16:55','18:20')$$);

-- quality / mood / energy 1..5
select pg_temp.good('sleep_logs.quality = 5 مقبول', $$insert into sleep_logs (user_id,sleep_start,sleep_end,quality) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-14 22:00+00','2026-11-15 05:00+00',5)$$);
select pg_temp.good('sleep_logs.quality = null مقبول', $$insert into sleep_logs (user_id,sleep_start,sleep_end) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-13 22:00+00','2026-11-14 05:00+00')$$);
select pg_temp.bad ('sleep_logs.quality = 0 مرفوض', $$insert into sleep_logs (user_id,sleep_start,sleep_end,quality) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-12 22:00+00','2026-11-13 05:00+00',0)$$);
select pg_temp.bad ('sleep_logs.quality = 6 مرفوض', $$insert into sleep_logs (user_id,sleep_start,sleep_end,quality) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-12 22:00+00','2026-11-13 05:00+00',6)$$);
select pg_temp.good('journal mood/energy = 1 و 5 مقبولان', $$insert into journal_entries (user_id,entry_date,mood,energy) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-15',1,5)$$);
select pg_temp.bad ('journal.mood = 6 مرفوض', $$insert into journal_entries (user_id,entry_date,mood) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-16',6)$$);
select pg_temp.bad ('journal.mood = 0 مرفوض', $$insert into journal_entries (user_id,entry_date,mood) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-16',0)$$);
select pg_temp.bad ('journal.energy = 0 مرفوض', $$insert into journal_entries (user_id,entry_date,energy) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-16',0)$$);
select pg_temp.bad ('journal.energy = 6 مرفوض', $$insert into journal_entries (user_id,entry_date,energy) values ('cccccccc-0000-0000-0000-00000000000c','2026-11-16',6)$$);

-- radius_m > 0
select pg_temp.good('places.radius_m = 1 مقبول', $$insert into places (user_id,name,latitude,longitude,radius_m) values ('cccccccc-0000-0000-0000-00000000000c','p',1,1,1)$$);
select pg_temp.bad ('places.radius_m = 0 مرفوض', $$insert into places (user_id,name,latitude,longitude,radius_m) values ('cccccccc-0000-0000-0000-00000000000c','p',1,1,0)$$);
select pg_temp.bad ('places.radius_m < 0 مرفوض', $$insert into places (user_id,name,latitude,longitude,radius_m) values ('cccccccc-0000-0000-0000-00000000000c','p',1,1,-5)$$);

-- weekly_target_min >= 0
select pg_temp.good('goals.weekly_target_min = 0 مقبول', $$insert into goals (user_id,title,weekly_target_min) values ('cccccccc-0000-0000-0000-00000000000c','g',0)$$);
select pg_temp.bad ('goals.weekly_target_min < 0 مرفوض', $$insert into goals (user_id,title,weekly_target_min) values ('cccccccc-0000-0000-0000-00000000000c','g',-1)$$);

-- ends_at > starts_at
select pg_temp.good('events.ends_at > starts_at مقبول', $$insert into events (user_id,title,starts_at,ends_at) values ('cccccccc-0000-0000-0000-00000000000c','e','2026-11-15 08:00+00','2026-11-15 09:00+00')$$);
select pg_temp.bad ('events.ends_at = starts_at مرفوض', $$insert into events (user_id,title,starts_at,ends_at) values ('cccccccc-0000-0000-0000-00000000000c','e','2026-11-15 08:00+00','2026-11-15 08:00+00')$$);
select pg_temp.bad ('events.ends_at < starts_at مرفوض', $$insert into events (user_id,title,starts_at,ends_at) values ('cccccccc-0000-0000-0000-00000000000c','e','2026-11-15 09:00+00','2026-11-15 08:00+00')$$);

-- القيود تسري أيضاً عند التحديث
select pg_temp.bad ('UPDATE: routines.day_of_week = 9 مرفوض', $$update routines set day_of_week = 9 where user_id = 'cccccccc-0000-0000-0000-00000000000c'$$);
select pg_temp.bad ('UPDATE: events.ends_at قبل starts_at مرفوض', $$update events set ends_at = starts_at - interval '1 hour' where user_id = 'cccccccc-0000-0000-0000-00000000000c'$$);

do $$
declare total int; failed int;
begin
  select count(*), count(*) filter (where not ok) into total, failed from results;
  if failed > 0 then raise exception 'CONSTRAINTS: % فحص فاشل من %', failed, total; end if;
  raise notice 'CONSTRAINTS: نجحت كل الفحوص (%)', total;
end $$;

rollback;
