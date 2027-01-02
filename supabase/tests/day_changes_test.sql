\set ON_ERROR_STOP on
begin;
insert into auth.users (id, email) values ('18000000-0000-0000-0000-00000000000a','a18@x.y'), ('18000000-0000-0000-0000-00000000000b','b18@x.y');
set local role authenticated;
select set_config('request.jwt.claim.sub','18000000-0000-0000-0000-00000000000a', true);
insert into day_changes (id, date, kind, recorded_at) values ('18000000-0000-0000-0000-000000000001', '2027-01-04', 'done', '2027-01-05T21:40Z');
insert into day_changes (date, kind, reverses_id) values ('2027-01-04', 'done', '18000000-0000-0000-0000-000000000001');
update day_changes set kind = 'done' where id = '18000000-0000-0000-0000-000000000001';   -- a resend is fine
do $$ begin
  begin update day_changes set kind = 'cancelled'; raise exception 'FAIL: history changed';
  exception when others then if sqlerrm not like '%append only%' then raise; end if; end;
  begin update day_changes set created_at = created_at - interval '1 day'; raise exception 'FAIL: add time changed';
  exception when others then if sqlerrm not like '%append only%' then raise; end if; end;
  begin update day_changes set id = gen_random_uuid() where reverses_id is not null; raise exception 'FAIL: id changed';
  exception when others then if sqlerrm not like '%append only%' then raise; end if; end;
  begin delete from day_changes; raise exception 'FAIL: history deleted';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub','18000000-0000-0000-0000-00000000000b', true);
do $$ begin
  if (select count(*) from day_changes) <> 0 then raise exception 'FAIL: another account reads it'; end if;
  begin insert into day_changes (date, kind, reverses_id) values ('2027-01-04','done','18000000-0000-0000-0000-000000000001');
    raise exception 'FAIL: reversed another account''s row';
  exception when others then if sqlerrm like 'FAIL%' then raise; end if; end;
end $$;
rollback;
