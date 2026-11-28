-- =====================================================================
-- 0003 — error_logs: منع الإضافة المباشرة من المتصفح + حدود الحقول + تنظيف دوري
-- المرحلة: B (طبّقها بعد نشر الواجهة الجديدة التي ترسل الأخطاء إلى /api/log-error)
-- ---------------------------------------------------------------------
-- المشكلة (مؤكد): anyone_insert_error_logs  INSERT to public  check(true)
--   → أي شخص يملك مفتاح anon (موجود في الواجهة) يملأ الجدول بلا حد (سبام/تكلفة تخزين).
-- الإصلاح:
--   * حذف السياسة وسحب INSERT/UPDATE من anon/authenticated.
--   * الإضافة تتم فقط من دالة Vercel api/log-error.js بمفتاح service_role
--     (يتجاوز RLS) بعد Rate Limiting وقصّ الحقول.
--   * قيود طول (NOT VALID: لا تفحص الصفوف القديمة).
--   * دالة purge_old_error_logs(days) لـ service_role؛ تُستدعى انتهازياً من api/log-error.
--   * DELETE يبقى ممنوحاً لـ authenticated لأن لوحة admin.html تحذف السجلات
--     (السياسة admin_delete_error_logs تحصره بالمشرف).
-- ما الذي قد ينكسر:
--   * إن طُبّقت قبل نشر الواجهة الجديدة: تتوقف كتابة الأخطاء من المتصفح بصمت (الدالة
--     logErrorToServer تتجاهل الفشل)، لا يتأثر المستخدم.
--   * إن لم يكن SUPABASE_SERVICE_ROLE_KEY مضبوطاً في Vercel: api/log-error يرجع 503
--     ولن تُسجَّل الأخطاء في الجدول (تبقى في سجلات Vercel). تحقّق من وجوده (غير معروف لي).
-- الاختبار قبل التطبيق:
--   1) بمفتاح anon: POST /rest/v1/error_logs  → يجب أن يفشل بعد التطبيق.
--   2) curl -X POST https://<preview>/api/log-error -H 'content-type: application/json' \
--        -d '{"message":"test"}'   → 204، والصف يظهر في الجدول.
--   3) لوحة admin.html: عرض/حذف السجلات يعمل.
-- =====================================================================

drop policy if exists anyone_insert_error_logs on public.error_logs;
revoke insert, update, truncate on public.error_logs from anon, authenticated;

alter table public.error_logs
  add constraint error_logs_message_len  check (message    is null or char_length(message)    <= 2000) not valid,
  add constraint error_logs_stack_len    check (stack      is null or char_length(stack)      <= 4000) not valid,
  add constraint error_logs_page_url_len check (page_url   is null or char_length(page_url)   <= 1000) not valid,
  add constraint error_logs_ua_len       check (user_agent is null or char_length(user_agent) <= 500)  not valid;

create or replace function public.purge_old_error_logs(p_days integer default 30)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare v_deleted integer;
begin
  with d as (
    delete from public.error_logs
    where id in (
      select id from public.error_logs
      where created_at < now() - make_interval(days => greatest(p_days, 1))
      order by id
      limit 5000
    )
    returning 1
  )
  select count(*) into v_deleted from d;
  return v_deleted;
end;
$$;
revoke all on function public.purge_old_error_logs(integer) from public, anon, authenticated;
grant execute on function public.purge_old_error_logs(integer) to service_role;

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- drop function if exists public.purge_old_error_logs(integer);
-- alter table public.error_logs
--   drop constraint if exists error_logs_message_len,
--   drop constraint if exists error_logs_stack_len,
--   drop constraint if exists error_logs_page_url_len,
--   drop constraint if exists error_logs_ua_len;
-- grant insert on public.error_logs to anon, authenticated;
-- create policy anyone_insert_error_logs on public.error_logs for insert to public with check (true);
-- =====================================================================
