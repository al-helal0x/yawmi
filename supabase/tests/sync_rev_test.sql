-- Round R (0017): version check for concurrent edits. One transaction, rolled back.
begin;
insert into auth.users (id) values ('c3333333-3333-3333-3333-333333333333'), ('d4444444-4444-4444-4444-444444444444');
set local role authenticated;
select set_config('request.jwt.claim.sub', 'c3333333-3333-3333-3333-333333333333', true),
       set_config('request.jwt.claims', '{"sub":"c3333333-3333-3333-3333-333333333333","role":"authenticated"}', true);

do $$
declare
  i uuid := 'e5555555-5555-5555-5555-555555555555';
  w1 uuid := 'f6666666-6666-6666-6666-666666666601';
  w2 uuid := 'f6666666-6666-6666-6666-666666666602';
  r record;
  n int;
begin
  insert into goals (id, title) values (i, 'first');
  select rev, base_rev into r from goals where id = i;
  if r.rev <> 1 or r.base_rev is not null then raise exception 'FAIL insert: %', r; end if;

  -- v2 write on the current rev
  insert into goals (id, title, base_rev, write_id) values (i, 'phone', 1, w1)
    on conflict (id) do update set title = excluded.title, base_rev = excluded.base_rev, write_id = excluded.write_id;
  select rev, base_rev, title into r from goals where id = i;
  if r.rev <> 2 or r.base_rev is not null or r.title <> 'phone' then raise exception 'FAIL v2 write: %', r; end if;

  -- the same write resent (answer lost): nothing changes, no error
  insert into goals (id, title, base_rev, write_id) values (i, 'phone', 1, w1)
    on conflict (id) do update set title = excluded.title, base_rev = excluded.base_rev, write_id = excluded.write_id;
  select rev into r from goals where id = i;
  if r.rev <> 2 then raise exception 'FAIL resend bumped rev: %', r; end if;

  -- another device still holds rev 1
  begin
    insert into goals (id, title, base_rev, write_id) values (i, 'stale', 1, w2)
      on conflict (id) do update set title = excluded.title, base_rev = excluded.base_rev, write_id = excluded.write_id;
    raise exception 'FAIL stale write accepted';
  exception when sqlstate 'PT409' then null;
  end;
  select title into r from goals where id = i;
  if r.title <> 'phone' then raise exception 'FAIL stale write changed the row: %', r; end if;

  -- a stale soft delete is a stale write too
  begin
    update goals set deleted_at = now(), base_rev = 1, write_id = w2 where id = i;
    raise exception 'FAIL stale delete accepted';
  exception when sqlstate 'PT409' then null;
  end;

  -- v1 client: no base_rev, and it may echo an old rev it read; accepted as before, rev stays server-owned
  update goals set title = 'old client', rev = 1 where id = i;
  select rev, title into r from goals where id = i;
  if r.rev <> 3 or r.title <> 'old client' then raise exception 'FAIL v1 write: %', r; end if;

  -- restoring a backup sends base_rev = null explicitly
  insert into goals (id, title, rev, base_rev) values (i, 'restored', 1, null)
    on conflict (id) do update set title = excluded.title, rev = excluded.rev, base_rev = excluded.base_rev;
  select rev into r from goals where id = i;
  if r.rev <> 4 then raise exception 'FAIL restore: %', r; end if;

  -- another account can neither change nor delete the row
  perform set_config('request.jwt.claim.sub', 'd4444444-4444-4444-4444-444444444444', true);
  perform set_config('request.jwt.claims', '{"sub":"d4444444-4444-4444-4444-444444444444","role":"authenticated"}', true);
  update goals set title = 'intruder', base_rev = 4 where id = i;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAIL RLS update'; end if;
end $$;
rollback;
