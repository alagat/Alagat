-- Rollback for 20261123000400_notifications_policies_dedupe
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop policy if exists notifications_select on public.notifications;
drop policy if exists notifications_update on public.notifications;
create policy notifications_select on public.notifications for select to authenticated using (user_id = auth.uid());
create policy notifs_read on public.notifications for select to public using (auth.uid() = user_id);
create policy notifications_update on public.notifications for update to authenticated using (user_id = auth.uid());
create policy notifs_update on public.notifications for update to public using (auth.uid() = user_id);
grant update on public.notifications to anon, authenticated;
