-- Rollback for 20261123000100_rate_limit_infra
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop function if exists public.api_rate_limit(text, integer, integer);
drop function if exists private.hit_rate_limit(text, integer, integer);
drop function if exists private.client_ip();
drop table if exists private.rate_limits;
-- لا تحذف المخطط private إن كانت migrations لاحقة تستخدمه:
drop schema if exists private;
