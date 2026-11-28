-- Rollback for 20261123001000_notifications_server_side
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop trigger if exists notify_on_offer_insert   on public.offers;
drop trigger if exists notify_on_offer_accepted on public.offers;
drop trigger if exists notify_on_message_insert on public.messages;
drop trigger if exists notify_on_review_insert  on public.reviews;
drop trigger if exists notify_on_request_insert on public.requests;
drop function if exists public.notify_on_offer_insert();
drop function if exists public.notify_on_offer_accepted();
drop function if exists public.notify_on_message_insert();
drop function if exists public.notify_on_review_insert();
drop function if exists public.notify_on_request_insert();
-- ثم أعد نشر الواجهة السابقة (التي تُنشئ الإشعارات من المتصفح) — commit: feat(client): server-side notifications
