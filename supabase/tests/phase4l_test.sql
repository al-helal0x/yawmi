-- Round L: habit tables (0015). Runs in one transaction and rolls back.
begin;
insert into auth.users (id) values ('a1111111-1111-1111-1111-111111111111'), ('b2222222-2222-2222-2222-222222222222');
set local role authenticated;
set local request.jwt.claim.sub = 'a1111111-1111-1111-1111-111111111111';
insert into habits (id, title, start_date) values ('c3333333-3333-3333-3333-333333333333', 'ورد', '2026-12-26');
insert into habit_logs (habit_id, date, value) values ('c3333333-3333-3333-3333-333333333333', '2026-12-26', 1);
-- the same day twice is allowed (two devices): the newest row wins in the app
insert into habit_logs (habit_id, date, value) values ('c3333333-3333-3333-3333-333333333333', '2026-12-26', 0);

do $$
declare bad text; n int;
begin
  foreach bad in array array[
    'insert into habits (title, start_date, freq) values (''x'', ''2026-12-26'', ''days'')',
    'insert into habits (title, start_date, freq) values (''x'', ''2026-12-26'', ''weekly'')',
    'insert into habits (title, start_date, time_mode) values (''x'', ''2026-12-26'', ''prayer'')',
    'insert into habits (title, start_date, time_mode, time_of_day) values (''x'', ''2026-12-26'', ''time'', ''25:00'')',
    'insert into habits (title, start_date, target) values (''x'', ''2026-12-26'', 3)',
    'insert into habit_logs (date, value) values (''2026-12-26'', -1)'
  ] loop
    begin
      execute bad;
      raise exception 'accepted: %', bad;
    exception when check_violation then null;
    end;
  end loop;

  perform set_config('request.jwt.claim.sub', 'b2222222-2222-2222-2222-222222222222', true);
  select count(*) into n from habits; if n <> 0 then raise exception 'RLS habits'; end if;
  select count(*) into n from habit_logs; if n <> 0 then raise exception 'RLS habit_logs'; end if;
  begin
    insert into habit_logs (habit_id, date, value) values ('c3333333-3333-3333-3333-333333333333', '2026-12-26', 1);
    raise exception 'other owner''s habit accepted';
  exception when foreign_key_violation then null;
  end;
end $$;
rollback;
