-- Round G: quran_segments / quran_tests (migration 0014). Run after all migrations; everything is rolled back.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id, email) values ('aaaaaaaa-0000-0000-0000-0000000000a7', 'ga@test.local'), ('bbbbbbbb-0000-0000-0000-0000000000b7', 'gb@test.local');
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-0000000000a7', true), set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-0000000000a7","role":"authenticated"}', true);
set local role authenticated;
insert into quran_segments (id,surah,ayah_from,ayah_to,page,rating10,memorized_on) values ('cccccccc-0000-0000-0000-0000000000c7',13,1,5,249,70,'2026-12-01');
insert into quran_tests (segment_id, tested_on, at, errors, error_ayat) values ('cccccccc-0000-0000-0000-0000000000c7', '2026-12-02', now(), 1, '{3}');
do $$ begin
  if not exists (select 1 from quran_segments where id = 'cccccccc-0000-0000-0000-0000000000c7' and halves = 2 and is_new = false and user_id = 'aaaaaaaa-0000-0000-0000-0000000000a7') then raise exception 'FAIL: defaults'; end if;
end $$;
do $$ begin
  begin insert into quran_segments (surah,ayah_from,ayah_to,page,rating10,memorized_on) values (115,1,1,1,50,'2026-12-01'); exception when check_violation then return; end;
  raise exception 'FAIL: surah 115';
end $$;
do $$ begin
  begin insert into quran_segments (surah,ayah_from,ayah_to,page,rating10,memorized_on) values (2,5,4,2,50,'2026-12-01'); exception when check_violation then return; end;
  raise exception 'FAIL: reversed range';
end $$;
do $$ begin
  begin insert into quran_segments (surah,ayah_from,ayah_to,page,rating10,memorized_on) values (2,1,2,2,101,'2026-12-01'); exception when check_violation then return; end;
  raise exception 'FAIL: rating 101';
end $$;
do $$ begin
  begin insert into quran_segments (surah,ayah_from,ayah_to,page,rating10,memorized_on,halves) values (2,1,2,2,50,'2026-12-01',3); exception when check_violation then return; end;
  raise exception 'FAIL: halves 3';
end $$;
do $$ begin
  begin insert into quran_tests (segment_id, tested_on, at) values ('cccccccc-0000-0000-0000-0000000000c7', '2026-12-02', now()); exception when check_violation then return; end;
  raise exception 'FAIL: empty result';
end $$;
do $$ begin
  begin insert into quran_tests (segment_id, tested_on, at, start) values ('cccccccc-0000-0000-0000-0000000000c7', '2026-12-02', now(), 'x'); exception when check_violation then return; end;
  raise exception 'FAIL: unknown start';
end $$;
do $$ begin
  begin update user_settings set quran = '[]'::jsonb; exception when check_violation then return; end;
  raise exception 'FAIL: quran settings not an object';
end $$;
update user_settings set quran = '{"focus":{}}'::jsonb;
reset role;
select set_config('request.jwt.claim.sub', 'bbbbbbbb-0000-0000-0000-0000000000b7', true), set_config('request.jwt.claims', '{"sub":"bbbbbbbb-0000-0000-0000-0000000000b7","role":"authenticated"}', true);
set local role authenticated;
do $$ begin
  if exists (select 1 from quran_segments) or exists (select 1 from quran_tests) then raise exception 'FAIL: RLS leaks rows'; end if;
end $$;
do $$ begin
  begin insert into quran_segments (user_id,surah,ayah_from,ayah_to,page,rating10,memorized_on) values ('aaaaaaaa-0000-0000-0000-0000000000a7',2,1,2,2,50,'2026-12-01'); exception when insufficient_privilege then return; end;
  raise exception 'FAIL: insert as another user';
end $$;
do $$ begin
  begin insert into quran_tests (segment_id, tested_on, at, errors) values ('cccccccc-0000-0000-0000-0000000000c7', '2026-12-02', now(), 0); exception when foreign_key_violation then return; end;
  raise exception 'FAIL: test on a segment of another user';
end $$;
reset role;
delete from quran_segments where id = 'cccccccc-0000-0000-0000-0000000000c7';
do $$ begin
  if not exists (select 1 from quran_tests where user_id = 'aaaaaaaa-0000-0000-0000-0000000000a7' and segment_id is null) then raise exception 'FAIL: set null'; end if;
end $$;
---------------------------------------------------------------- Member 1 review: isolation, anon, limits, account deletion, re-run
-- helpers (temporary, gone with the session): a statement must fail with exactly this SQLSTATE / must touch exactly n rows
create function pg_temp.expect_error(q text, code text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if sqlstate = code then return; end if;
    raise exception 'FAIL: % (expected %, got % %)', label, code, sqlstate, sqlerrm;
  end;
  raise exception 'FAIL: % (accepted)', label;
end $$;
create function pg_temp.expect_rows(q text, expected bigint, label text) returns void language plpgsql as $$
declare n bigint;
begin
  execute q; get diagnostics n = row_count;
  if n <> expected then raise exception 'FAIL: % (% rows, expected %)', label, n, expected; end if;
end $$;

insert into auth.users (id, email) values ('aaaaaaaa-0000-0000-0000-0000000000a8', 'gc@test.local'), ('bbbbbbbb-0000-0000-0000-0000000000b8', 'gd@test.local');
insert into quran_segments (id,user_id,surah,ayah_from,ayah_to,page,rating10,memorized_on) values
  ('cccccccc-0000-0000-0000-0000000000a8','aaaaaaaa-0000-0000-0000-0000000000a8',2,1,5,2,80,'2026-12-01'),
  ('cccccccc-0000-0000-0000-0000000000b8','bbbbbbbb-0000-0000-0000-0000000000b8',3,1,9,50,60,'2026-12-01');
insert into quran_tests (id,user_id,segment_id,tested_on,at,errors) values
  ('dddddddd-0000-0000-0000-0000000000a8','aaaaaaaa-0000-0000-0000-0000000000a8','cccccccc-0000-0000-0000-0000000000a8','2026-12-02','2026-12-02T10:00:00Z',2),
  ('dddddddd-0000-0000-0000-0000000000b8','bbbbbbbb-0000-0000-0000-0000000000b8','cccccccc-0000-0000-0000-0000000000b8','2026-12-02','2026-12-02T10:00:00Z',3);

-- another signed-in user: cannot update, soft delete, delete or take over rows
select set_config('request.jwt.claim.sub', 'bbbbbbbb-0000-0000-0000-0000000000b8', true), set_config('request.jwt.claims', '{"sub":"bbbbbbbb-0000-0000-0000-0000000000b8","role":"authenticated"}', true);
set local role authenticated;
select pg_temp.expect_rows($q$update quran_segments set rating10 = 0 where id = 'cccccccc-0000-0000-0000-0000000000a8'$q$, 0, 'update segment of another user');
select pg_temp.expect_rows($q$update quran_segments set deleted_at = now() where id = 'cccccccc-0000-0000-0000-0000000000a8'$q$, 0, 'soft delete segment of another user');
select pg_temp.expect_rows($q$delete from quran_segments where id = 'cccccccc-0000-0000-0000-0000000000a8'$q$, 0, 'delete segment of another user');
select pg_temp.expect_rows($q$update quran_tests set errors = 99 where id = 'dddddddd-0000-0000-0000-0000000000a8'$q$, 0, 'update test of another user');
select pg_temp.expect_rows($q$delete from quran_tests where id = 'dddddddd-0000-0000-0000-0000000000a8'$q$, 0, 'delete test of another user');
select pg_temp.expect_error($q$update quran_tests set segment_id = 'cccccccc-0000-0000-0000-0000000000a8' where id = 'dddddddd-0000-0000-0000-0000000000b8'$q$, '23503', 'move own test onto segment of another user');
select pg_temp.expect_error($q$update quran_segments set user_id = 'aaaaaaaa-0000-0000-0000-0000000000a8' where id = 'cccccccc-0000-0000-0000-0000000000b8'$q$, '42501', 'give own segment to another user');
select pg_temp.expect_error($q$insert into quran_tests (user_id,tested_on,at,errors) values ('aaaaaaaa-0000-0000-0000-0000000000a8','2026-12-02',now(),0)$q$, '42501', 'insert test as another user');
reset role;
do $$ begin
  if not exists (select 1 from quran_segments where id = 'cccccccc-0000-0000-0000-0000000000a8' and rating10 = 80 and deleted_at is null)
     or not exists (select 1 from quran_tests where id = 'dddddddd-0000-0000-0000-0000000000a8' and errors = 2) then
    raise exception 'FAIL: rows of another user changed';
  end if;
end $$;

-- anon sees and changes nothing. Whether anon holds table privileges depends on the project's default privileges:
-- with them RLS filters every row, without them the statement is refused (42501). Both are accepted here.
select set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '{"role":"anon"}', true);
set local role anon;
do $$
declare q text; n bigint;
begin
  foreach q in array array[
    'select 1 from quran_segments', 'select 1 from quran_tests',
    'update quran_segments set rating10 = 0', 'update quran_tests set errors = 0',
    'delete from quran_segments', 'delete from quran_tests']
  loop
    begin
      execute q; get diagnostics n = row_count;
      if n <> 0 then raise exception 'FAIL: anon reached % rows: %', n, q; end if;
    exception when insufficient_privilege then null;
    end;
  end loop;
end $$;
select pg_temp.expect_error($q$insert into quran_segments (user_id,surah,ayah_from,ayah_to,page,rating10,memorized_on) values ('aaaaaaaa-0000-0000-0000-0000000000a8',2,1,2,2,50,'2026-12-01')$q$, '42501', 'anon insert segment');
select pg_temp.expect_error($q$insert into quran_tests (user_id,tested_on,at,errors) values ('aaaaaaaa-0000-0000-0000-0000000000a8','2026-12-02',now(),0)$q$, '42501', 'anon insert test');
reset role;

-- limits, as the owner
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-0000-0000-0000000000a8', true), set_config('request.jwt.claims', '{"sub":"aaaaaaaa-0000-0000-0000-0000000000a8","role":"authenticated"}', true);
set local role authenticated;
insert into quran_tests (tested_on,at,errors) values ('2026-12-03',now(),0), ('2026-12-03',now(),99);
insert into quran_tests (tested_on,at,start) values ('2026-12-03',now(),'direct'), ('2026-12-03',now(),'cued'), ('2026-12-03',now(),'none');
insert into quran_tests (tested_on,at,errors,start,other) values ('2026-12-03',now(),1,'cued',true);
insert into quran_tests (tested_on,at,errors,error_ayat) values ('2026-12-03',now(),50, array(select generate_series(1,50)));
select pg_temp.expect_error($q$insert into quran_tests (tested_on,at,errors) values ('2026-12-03',now(),-1)$q$, '23514', 'errors -1');
select pg_temp.expect_error($q$insert into quran_tests (tested_on,at,errors) values ('2026-12-03',now(),100)$q$, '23514', 'errors 100');
select pg_temp.expect_error($q$insert into quran_tests (tested_on,at,errors,error_ayat) values ('2026-12-03',now(),51, array(select generate_series(1,51)))$q$, '23514', '51 error_ayat');
select pg_temp.expect_error($q$insert into quran_tests (tested_on,at,errors,error_ayat) values ('2026-12-03',now(),1, array[1,null]::integer[])$q$, '23514', 'null inside error_ayat');
select pg_temp.expect_error($q$insert into quran_tests (tested_on,at,errors,error_ayat) values ('2026-12-03',now(),1, null)$q$, '23502', 'error_ayat NULL');
select pg_temp.expect_error($q$update quran_tests set errors = null where id = 'dddddddd-0000-0000-0000-0000000000a8'$q$, '23514', 'update leaving no result');

insert into quran_segments (surah,ayah_from,ayah_to,page,rating10,memorized_on,halves) values
  (1,1,1,1,0,'2026-12-01',1), (114,1,6,604,100,'2026-12-01',2), (2,286,286,49,50,'2026-12-01',2);
do $$
declare c record;
begin
  for c in select * from (values
      ('surah 0', '0,1,1,1,50,2'), ('ayah_from 0', '2,0,1,1,50,2'), ('ayah_to 287', '2,1,287,1,50,2'),
      ('page 0', '2,1,2,0,50,2'), ('page 605', '2,1,2,605,50,2'), ('rating -1', '2,1,2,2,-1,2'), ('halves 0', '2,1,2,2,50,0')
    ) as v(label, vals) loop
    perform pg_temp.expect_error(format(
      'insert into quran_segments (surah,ayah_from,ayah_to,page,rating10,halves,memorized_on) values (%s,''2026-12-01'')', c.vals), '23514', c.label);
  end loop;
end $$;

-- sync: the server owns updated_at, and the owner can soft delete
insert into quran_segments (id,surah,ayah_from,ayah_to,page,rating10,memorized_on,updated_at) values ('cccccccc-0000-0000-0000-0000000000e8',4,1,2,77,50,'2026-12-01','2000-01-01');
select pg_temp.expect_rows($q$update quran_segments set deleted_at = now() where id = 'cccccccc-0000-0000-0000-0000000000e8'$q$, 1, 'owner soft delete');
do $$ begin
  if not exists (select 1 from quran_segments where id = 'cccccccc-0000-0000-0000-0000000000e8' and updated_at = now()) then raise exception 'FAIL: updated_at not set by trigger'; end if;
end $$;
reset role;

-- deleting an account removes its Quran rows and leaves other accounts alone
delete from auth.users where id = 'aaaaaaaa-0000-0000-0000-0000000000a8';
do $$ begin
  if exists (select 1 from quran_segments where user_id = 'aaaaaaaa-0000-0000-0000-0000000000a8')
     or exists (select 1 from quran_tests where user_id = 'aaaaaaaa-0000-0000-0000-0000000000a8') then raise exception 'FAIL: account deletion left rows'; end if;
  if not exists (select 1 from quran_tests where id = 'dddddddd-0000-0000-0000-0000000000b8' and segment_id is not null) then raise exception 'FAIL: account deletion touched another user'; end if;
end $$;

-- 0014 re-run with data present, on tables stripped of privileges (a new cloud project): it must grant authenticated, never anon
revoke all on public.quran_segments, public.quran_tests from anon, authenticated;
create temp table before_rerun on commit drop as select (select count(*) from quran_segments) as segs, (select count(*) from quran_tests) as tests;
\ir ../migrations/0014_quran.sql
do $$
declare t text; p text; n int;
begin
  if (select segs from before_rerun) <> (select count(*) from quran_segments) or (select tests from before_rerun) <> (select count(*) from quran_tests) then
    raise exception 'FAIL: re-run changed rows';
  end if;
  foreach t in array array['quran_segments', 'quran_tests'] loop
    foreach p in array array['SELECT', 'INSERT', 'UPDATE', 'DELETE'] loop
      if not has_table_privilege('authenticated', 'public.' || t, p) then raise exception 'FAIL: authenticated lacks % on %', p, t; end if;
      if has_table_privilege('anon', 'public.' || t, p) then raise exception 'FAIL: 0014 granted % on % to anon', p, t; end if;
    end loop;
    select count(*) into n from pg_policies where schemaname = 'public' and tablename = t and roles = array['authenticated']::name[];
    if n <> 4 then raise exception 'FAIL: % has % policies after re-run', t, n; end if;
    select count(*) into n from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t;
    if n <> 1 then raise exception 'FAIL: % not published once', t; end if;
  end loop;
  select count(*) into n from pg_constraint where conname in ('user_settings_quran_check', 'quran_segments_range_check', 'quran_tests_result_check') and convalidated;
  if n <> 3 then raise exception 'FAIL: % of 3 checks after re-run', n; end if;
  select count(*) into n from pg_trigger where not tgisinternal and tgname in ('quran_segments_set_updated', 'quran_tests_set_updated', 'quran_tests_same_owner');
  if n <> 3 then raise exception 'FAIL: % of 3 triggers after re-run', n; end if;
end $$;
rollback;
