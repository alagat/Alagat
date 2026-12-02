-- Rollback for 20261123000200_search_terms_lockdown
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
create policy anyone_insert_search_terms on public.search_terms for insert to public with check (true);
create policy anyone_update_search_terms on public.search_terms for update to public using (true);
grant insert, update on public.search_terms to anon, authenticated;
create or replace function public.log_search_term(p_term text)
 returns void language sql security definer as $f$
  insert into public.search_terms (term, search_count, last_searched_at)
  values (lower(trim(p_term)), 1, now())
  on conflict (term) do update set search_count = search_terms.search_count + 1, last_searched_at = now();
$f$;
