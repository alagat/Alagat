-- Rollback for 20261123000800_requests_server_logic
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
drop trigger if exists requests_guard_update on public.requests;
drop function if exists public.requests_guard_update();
drop function if exists public.bump_request(bigint);
alter table public.requests
  drop constraint if exists requests_title_len,
  drop constraint if exists requests_description_len,
  drop constraint if exists requests_category_len,
  drop constraint if exists requests_city_len,
  drop constraint if exists requests_budget_text_len,
  drop constraint if exists requests_duration_len,
  drop constraint if exists requests_work_type_len,
  drop constraint if exists requests_phone_len;
