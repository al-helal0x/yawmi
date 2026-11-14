-- 0004_user_bootstrap: عند إنشاء مستخدم جديد يُنشأ له صف user_settings افتراضي.
-- security definer لأن المشغّل يعمل قبل وجود جلسة للمستخدم؛ ولا يكتب إلا صفاً لنفس المستخدم.

create or replace function handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.user_settings (user_id)
  values (new.id)
  on conflict (user_id) do nothing;
  return new;
end
$$;

revoke all on function handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function handle_new_user();

-- مستخدمون موجودون مسبقاً بلا إعدادات (آمن عند إعادة التشغيل)
insert into public.user_settings (user_id)
select u.id from auth.users u
on conflict (user_id) do nothing;
