-- Rollback for 20261123000300_error_logs_lockdown
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop function if exists public.purge_old_error_logs(integer);
alter table public.error_logs
  drop constraint if exists error_logs_message_len,
  drop constraint if exists error_logs_stack_len,
  drop constraint if exists error_logs_page_url_len,
  drop constraint if exists error_logs_ua_len;
grant insert on public.error_logs to anon, authenticated;
create policy anyone_insert_error_logs on public.error_logs for insert to public with check (true);
