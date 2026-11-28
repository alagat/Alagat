-- Rollback for 20261123001700_notifications_insert_close
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop policy if exists category_alerts_select_own on public.category_alerts;
create policy "read alerts" on public.category_alerts for select to authenticated using (true);
grant insert on public.notifications to authenticated;
create policy notifications_insert on public.notifications for insert to authenticated with check (true);
