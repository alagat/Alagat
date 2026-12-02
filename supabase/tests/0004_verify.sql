-- تحقق بعد 0004: لا كتابة على بيانات المستخدمين.
select (not has_column_privilege('authenticated','public.notifications','title','UPDATE') and has_column_privilege('authenticated','public.notifications','is_read','UPDATE') and (select count(*) from pg_policies where schemaname='public' and tablename='notifications' and cmd in ('SELECT','UPDATE'))=2) as ok limit 1;
