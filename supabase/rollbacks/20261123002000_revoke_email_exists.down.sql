-- Rollback for 20261123002000_revoke_email_exists
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
grant execute on function public.email_exists(text) to anon, authenticated;
