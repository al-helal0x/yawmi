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
rollback;
