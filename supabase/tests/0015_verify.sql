-- تحقق بعد 0015: لا كتابة على بيانات المستخدمين.
select (not has_column_privilege('anon','public.offers','phone','SELECT') and has_column_privilege('anon','public.offers','price','SELECT')) as ok limit 1;
