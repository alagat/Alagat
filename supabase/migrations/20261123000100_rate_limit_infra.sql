-- =====================================================================
-- 0001 — بنية تحديد المعدل (Rate Limiting) داخل قاعدة البيانات
-- المرحلة: A (إضافية وآمنة، تُطبّق قبل نشر الواجهة الجديدة)
-- ---------------------------------------------------------------------
-- ماذا تفعل:
--   * تنشئ مخططاً خاصاً `private` غير مكشوف لـ PostgREST.
--   * جدول UNLOGGED سريع لعدّادات النوافذ الزمنية (لا يُكتب في WAL، يُفقد عند
--     إعادة تشغيل القاعدة وهذا مقبول لعدّادات مؤقتة).
--   * private.hit_rate_limit(bucket, limit, window_seconds) → true إذا ضمن الحد.
--   * private.client_ip() → عنوان IP للزائر من ترويسات PostgREST.
--   * public.api_rate_limit(...) → نسخة لدوال Vercel فقط (service_role).
-- ما الذي قد ينكسر: لا شيء؛ لا تغيّر أي جدول أو سياسة قائمة.
-- كيف تختبره قبل التطبيق (على مشروع نسخة/فرع):
--   select private.hit_rate_limit('test', 2, 60);  -- true
--   select private.hit_rate_limit('test', 2, 60);  -- true
--   select private.hit_rate_limit('test', 2, 60);  -- false
--   select private.client_ip();                    -- 'unknown' من محرر SQL
--   -- من الواجهة (anon) يجب أن يفشل: select public.api_rate_limit('x',1,60);
-- =====================================================================

create schema if not exists private;
revoke all on schema private from public;
revoke all on schema private from anon, authenticated;
-- لا نمنح USAGE لـ anon/authenticated: كل استدعاء لـ private.* يتم من دوال
-- SECURITY DEFINER في public (تعمل بصلاحية مالكها postgres).
grant usage on schema private to service_role;

create unlogged table if not exists private.rate_limits (
  bucket       text        not null,
  window_start timestamptz not null,
  hits         integer     not null default 0,
  primary key (bucket, window_start)
);
revoke all on private.rate_limits from public, anon, authenticated;

create or replace function private.client_ip()
returns text
language sql
stable
set search_path = ''
as $$
  select coalesce(
    nullif(btrim(split_part(coalesce(
      (nullif(current_setting('request.headers', true), '')::json ->> 'x-forwarded-for'), ''), ',', 1)), ''),
    nullif(nullif(current_setting('request.headers', true), '')::json ->> 'cf-connecting-ip', ''),
    'unknown'
  );
$$;

create or replace function private.hit_rate_limit(p_bucket text, p_limit integer, p_window_seconds integer)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_window timestamptz;
  v_hits   integer;
begin
  if p_bucket is null or p_limit is null or p_window_seconds is null or p_window_seconds <= 0 then
    return true;
  end if;
  v_window := to_timestamp(floor(extract(epoch from now()) / p_window_seconds) * p_window_seconds);

  insert into private.rate_limits as rl (bucket, window_start, hits)
  values (left(p_bucket, 200), v_window, 1)
  on conflict (bucket, window_start) do update set hits = rl.hits + 1
  returning rl.hits into v_hits;

  -- تنظيف انتهازي بلا pg_cron (غير مثبّت في المشروع): ~1 من كل 2000 استدعاء
  if random() < 0.0005 then
    delete from private.rate_limits where window_start < now() - interval '1 day';
  end if;

  return v_hits <= p_limit;
end;
$$;

revoke all on function private.client_ip() from public;
revoke all on function private.hit_rate_limit(text, integer, integer) from public;
grant execute on function private.client_ip() to service_role;
grant execute on function private.hit_rate_limit(text, integer, integer) to service_role;

-- واجهة لدوال Vercel (تستدعيها بمفتاح service_role فقط)
create or replace function public.api_rate_limit(p_bucket text, p_limit integer, p_window_seconds integer)
returns boolean
language sql
security definer
set search_path = ''
as $$
  select private.hit_rate_limit('api:' || p_bucket, p_limit, p_window_seconds);
$$;
revoke all on function public.api_rate_limit(text, integer, integer) from public, anon, authenticated;
grant execute on function public.api_rate_limit(text, integer, integer) to service_role;

-- =====================================================================
-- ROLLBACK (انسخه وشغّله يدوياً عند الحاجة؛ موجود أيضاً في supabase/rollbacks/)
-- ---------------------------------------------------------------------
-- drop function if exists public.api_rate_limit(text, integer, integer);
-- drop function if exists private.hit_rate_limit(text, integer, integer);
-- drop function if exists private.client_ip();
-- drop table if exists private.rate_limits;
-- -- لا تحذف المخطط private إن كانت migrations لاحقة تستخدمه:
-- drop schema if exists private;
-- =====================================================================
