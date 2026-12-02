-- تحقق بعد 0020: لا كتابة على بيانات المستخدمين.
select (not has_function_privilege('anon','public.email_exists(text)','EXECUTE') and has_function_privilege('authenticated','public.email_exists(text)','EXECUTE')) as ok limit 1;
