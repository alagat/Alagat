-- تحقق بعد 0010: لا كتابة على بيانات المستخدمين.
select ((select count(*) from pg_trigger where not tgisinternal and tgname in ('notify_on_offer_insert','notify_on_offer_accepted','notify_on_message_insert','notify_on_review_insert','notify_on_request_insert'))=5 and not has_function_privilege('anon','public.notify_on_offer_insert()','EXECUTE')) as ok limit 1;
