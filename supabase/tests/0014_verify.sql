-- تحقق بعد 0014: لا كتابة على بيانات المستخدمين.
select (exists(select 1 from pg_trigger where tgname='requests_guard_insert') and pg_get_functiondef('public.requests_guard_insert()'::regprocedure) like '%new.views_count := 0%' and pg_get_functiondef('public.requests_guard_insert()'::regprocedure) not like '%new.is_urgent%') as ok limit 1;
