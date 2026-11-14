-- 0003_rpc_search_ideas: بحث نصي في صندوق الأفكار (العنوان + النص).
-- security invoker => سياسات RLS تُطبَّق على المستدعي (لا يرى إلا أفكاره).
-- الصياغة 'simple' لا تستخدم تجذيعاً، فالمطابقة على الكلمة كاملة (كما في العقد).

create or replace function search_ideas(q text)
returns setof ideas
language sql
stable
security invoker
set search_path = public
as $$
  select i.*
  from ideas i
  where i.deleted_at is null
    and i.user_id = auth.uid()
    and i.search @@ plainto_tsquery('simple', coalesce(q, ''))
  order by ts_rank(i.search, plainto_tsquery('simple', coalesce(q, ''))) desc,
           i.updated_at desc
$$;

revoke all on function search_ideas(text) from public, anon;
grant execute on function search_ideas(text) to authenticated;
