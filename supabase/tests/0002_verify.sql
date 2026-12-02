-- تحقق بعد 0002: لا كتابة على بيانات المستخدمين.
select (not has_table_privilege('anon','public.search_terms','INSERT,UPDATE') and has_function_privilege('anon','public.log_search_term(text)','EXECUTE') and not exists(select 1 from pg_policies where schemaname='public' and tablename='search_terms' and cmd in ('INSERT','UPDATE'))) as ok limit 1;
