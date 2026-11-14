-- 0006_views: مجموع دقائق الإنجاز (status = 'done') لكل هدف لكل أسبوع، لدعم التقارير.
-- بداية الأسبوع حسب user_settings.week_start_day (ISO: 1=الاثنين … 7=الأحد، الافتراضي 6=السبت)
-- والتاريخ يُحسب بمنطقة المستخدم الزمنية (user_settings.timezone).
-- security_invoker => RLS تُطبَّق على المستدعي. goal_id قد يكون null لأنشطة غير مرتبطة بهدف.

create or replace view v_week_activity_totals
with (security_invoker = true) as
select
  d.user_id,
  d.goal_id,
  (d.local_date - (((extract(isodow from d.local_date)::int - d.week_start_day) + 7) % 7))::date as week_start,
  sum(d.duration_min)::int as done_min,
  count(*)::int as activities_count
from (
  select
    a.user_id,
    a.goal_id,
    a.duration_min,
    coalesce(s.week_start_day, 6) as week_start_day,
    (a.started_at at time zone coalesce(s.timezone, 'UTC'))::date as local_date
  from activities a
  left join user_settings s
    on s.user_id = a.user_id and s.deleted_at is null
  where a.deleted_at is null
    and a.status = 'done'
) d
group by d.user_id, d.goal_id, 3;

grant select on v_week_activity_totals to authenticated;
