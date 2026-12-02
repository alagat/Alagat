-- تحقق بعد 0005: لا كتابة على بيانات المستخدمين.
select (not has_column_privilege('authenticated','public.messages','content','UPDATE') and has_column_privilege('authenticated','public.messages','is_read','UPDATE') and exists(select 1 from pg_policies where tablename='messages' and policyname='messages_insert' and with_check like '%blocks%')) as ok limit 1;
