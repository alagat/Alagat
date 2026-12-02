-- Rollback for 20261123000500_messages_update_restrict
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
alter table public.messages drop constraint if exists messages_content_len;
drop policy if exists messages_insert on public.messages;
create policy messages_insert on public.messages for insert to public with check (auth.uid() = sender_id);
drop policy if exists messages_update on public.messages;
create policy messages_update on public.messages for update to public using (auth.uid() = receiver_id);
grant update on public.messages to anon, authenticated;
