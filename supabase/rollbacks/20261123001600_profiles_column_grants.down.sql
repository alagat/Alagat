-- Rollback for 20261123001600_profiles_column_grants
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
grant select, insert, update on public.profiles to anon, authenticated;
