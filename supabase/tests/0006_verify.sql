-- تحقق بعد 0006: لا كتابة على بيانات المستخدمين.
select (exists(select 1 from pg_policies where tablename='blocks' and policyname='blocks_insert' and roles=array['authenticated']::name[] and with_check like '%blocked_id <> blocker_id%') and not exists(select 1 from pg_policies where tablename='reports' and policyname='only admin can delete reports')) as ok limit 1;
