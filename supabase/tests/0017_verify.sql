-- تحقق بعد 0017: لا كتابة على بيانات المستخدمين.
select (not has_table_privilege('authenticated','public.notifications','INSERT') and exists(select 1 from pg_policies where tablename='category_alerts' and policyname='category_alerts_select_own') and not exists(select 1 from pg_policies where tablename='category_alerts' and cmd='SELECT' and qual='true')) as ok limit 1;
