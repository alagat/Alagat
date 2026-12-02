-- تحقق بعد 0001: لا كتابة على بيانات المستخدمين.
select (not has_schema_privilege('anon','private','USAGE') and not has_function_privilege('anon','public.api_rate_limit(text,integer,integer)','EXECUTE') and has_function_privilege('service_role','public.api_rate_limit(text,integer,integer)','EXECUTE')) as ok limit 1;
