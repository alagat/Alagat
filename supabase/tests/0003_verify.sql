-- تحقق بعد 0003: لا كتابة على بيانات المستخدمين.
select (not has_table_privilege('anon','public.error_logs','INSERT') and exists(select 1 from pg_constraint where conname='error_logs_message_len') and not exists(select 1 from pg_policies where tablename='error_logs' and policyname='anyone_insert_error_logs')) as ok limit 1;
