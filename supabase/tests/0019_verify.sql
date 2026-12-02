-- تحقق بعد 0019: لا كتابة على بيانات المستخدمين.
select (pg_get_functiondef('public.generate_ad_number()'::regprocedure) like '%nextval%' and exists(select 1 from pg_sequences where schemaname='public' and sequencename='ad_number_seq') and not has_function_privilege('anon','public.generate_ad_number()','EXECUTE')) as ok limit 1;
