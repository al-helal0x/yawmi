-- Round M: routine step tables (0016). Runs in one transaction and rolls back.
\set ON_ERROR_STOP on
begin;
insert into auth.users (id) values ('a1111111-1111-1111-1111-111111111116'), ('b2222222-2222-2222-2222-222222222226');
set local role authenticated;
set local request.jwt.claim.sub = 'a1111111-1111-1111-1111-111111111116';
insert into step_lists (id, title, start_time, start_date) values ('c3333333-3333-3333-3333-333333333336', 'الصباح', '06:30', '2026-12-27');
insert into step_logs (list_id, step_id, date, state) values ('c3333333-3333-3333-3333-333333333336', 's1', '2026-12-27', 'done');
do $$
declare bad text; n int;
begin
  foreach bad in array array[
    'insert into step_lists (title, start_time, start_date) values (''x'', ''24:00'', ''2026-12-27'')',
    'insert into step_lists (title, start_time, start_date, days_mask) values (''x'', ''06:00'', ''2026-12-27'', 0)',
    'insert into step_lists (title, start_time, start_date, steps) values (''x'', ''06:00'', ''2026-12-27'', ''[]'')',
    'insert into step_lists (title, start_time, start_date, steps) values (''x'', ''06:00'', ''2026-12-27'', ''{}'')',
    'insert into step_logs (step_id, date, state) values (''s1'', ''2026-12-27'', ''late'')'
  ] loop
    begin
      execute bad;
      raise exception 'accepted: %', bad;
    exception when check_violation then null;
    end;
  end loop;
  perform set_config('request.jwt.claim.sub', 'b2222222-2222-2222-2222-222222222226', true);
  select count(*) into n from step_lists; if n <> 0 then raise exception 'RLS step_lists'; end if;
  select count(*) into n from step_logs; if n <> 0 then raise exception 'RLS step_logs'; end if;
  begin
    insert into step_logs (list_id, step_id, date) values ('c3333333-3333-3333-3333-333333333336', 's1', '2026-12-27');
    raise exception 'other owner''s list accepted';
  exception when foreign_key_violation then null;
  end;
end $$;
rollback;
