-- تحقق بعد 0011: لا كتابة على بيانات المستخدمين.
select ((select count(*) from pg_trigger where not tgisinternal and tgname in ('rl_offers','rl_offer_replies','rl_reports','rl_reviews','rl_follows','rl_saved_requests','rl_category_alerts','rl_blocks'))=8 and exists(select 1 from pg_constraint where conname='reports_reason_len')) as ok limit 1;
