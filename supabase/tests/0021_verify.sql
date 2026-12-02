-- تحقق بعد 0021: لا كتابة على بيانات المستخدمين.
select (not has_column_privilege('anon','public.requests','contact_phone','SELECT') and has_column_privilege('authenticated','public.requests','contact_phone','SELECT') and has_column_privilege('anon','public.requests','title','SELECT')) as ok limit 1;
