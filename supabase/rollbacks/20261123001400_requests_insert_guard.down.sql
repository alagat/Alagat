-- Rollback for 20261123001400_requests_insert_guard
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop trigger if exists requests_guard_insert on public.requests;
drop function if exists public.requests_guard_insert();
