-- Rollback for 20261123001100_write_rate_limits
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop trigger if exists rl_offers on public.offers;
drop trigger if exists rl_offer_replies on public.offer_replies;
drop trigger if exists rl_reports on public.reports;
drop trigger if exists rl_reviews on public.reviews;
drop trigger if exists rl_follows on public.follows;
drop trigger if exists rl_saved_requests on public.saved_requests;
drop trigger if exists rl_category_alerts on public.category_alerts;
drop trigger if exists rl_blocks on public.blocks;
drop function if exists public.enforce_user_rate_limit();
alter table public.offer_replies drop constraint if exists offer_replies_len;
alter table public.reports drop constraint if exists reports_reason_len;
