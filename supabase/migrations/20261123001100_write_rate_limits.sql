-- =====================================================================
-- 0011 — تحديد معدل الكتابة لكل مستخدم (مشغّلات BEFORE INSERT)
-- المرحلة: A
-- يعتمد على: 0001
-- ---------------------------------------------------------------------
-- الموجود حالياً (مؤكد): requests 5/ساعة، messages 30/دقيقة، offers ≤2 لكل طلب لكل مزوّد.
-- الناقص: لا حد عام لعدد العروض، الردود، البلاغات، التقييمات، المتابعات، الحفظ، تنبيهات الفئات، الحظر.
-- الحدود المقترحة (قابلة للتعديل — قرار يحتاج موافقتك):
--   offers 20/ساعة · offer_replies 30/ساعة · reports 10/يوم · reviews 10/يوم
--   follows 100/ساعة · saved_requests 200/ساعة · category_alerts 50/يوم · blocks 50/يوم
-- الرسالة: 'RATE_LIMIT_EXCEEDED: ...' (نفس البادئة المستخدمة في check_request_rate_limit).
-- ما الذي قد ينكسر: مستخدم نشط جداً قد يصل للحد؛ الواجهة تعرض نص الخطأ كما هو في العروض،
--   وفي غيرها تعرض رسالة فشل عامة.
-- الاختبار: نفّذ 21 إدراج عرض متتالية على 21 طلباً مختلفاً من نفس المستخدم → الأخير يُرفض.
-- =====================================================================

create or replace function public.enforce_user_rate_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid    uuid := auth.uid();
  v_limit  integer := tg_argv[0]::integer;
  v_window integer := tg_argv[1]::integer;
begin
  if v_uid is null then
    return new;  -- service_role / مشغّلات داخلية
  end if;
  if not private.hit_rate_limit('w:' || tg_table_name || ':' || v_uid, v_limit, v_window) then
    raise exception 'RATE_LIMIT_EXCEEDED: لقد تجاوزت الحد المسموح، حاول لاحقاً' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function public.enforce_user_rate_limit() from public, anon, authenticated;

drop trigger if exists rl_offers          on public.offers;
drop trigger if exists rl_offer_replies   on public.offer_replies;
drop trigger if exists rl_reports         on public.reports;
drop trigger if exists rl_reviews         on public.reviews;
drop trigger if exists rl_follows         on public.follows;
drop trigger if exists rl_saved_requests  on public.saved_requests;
drop trigger if exists rl_category_alerts on public.category_alerts;
drop trigger if exists rl_blocks          on public.blocks;

create trigger rl_offers          before insert on public.offers          for each row execute function public.enforce_user_rate_limit('20',  '3600');
create trigger rl_offer_replies   before insert on public.offer_replies   for each row execute function public.enforce_user_rate_limit('30',  '3600');
create trigger rl_reports         before insert on public.reports         for each row execute function public.enforce_user_rate_limit('10',  '86400');
create trigger rl_reviews         before insert on public.reviews         for each row execute function public.enforce_user_rate_limit('10',  '86400');
create trigger rl_follows         before insert on public.follows         for each row execute function public.enforce_user_rate_limit('100', '3600');
create trigger rl_saved_requests  before insert on public.saved_requests  for each row execute function public.enforce_user_rate_limit('200', '3600');
create trigger rl_category_alerts before insert on public.category_alerts for each row execute function public.enforce_user_rate_limit('50',  '86400');
create trigger rl_blocks          before insert on public.blocks          for each row execute function public.enforce_user_rate_limit('50',  '86400');

alter table public.offer_replies add constraint offer_replies_len check (char_length(reply_text) between 1 and 1000) not valid;
alter table public.reports       add constraint reports_reason_len check (char_length(reason) between 1 and 1000) not valid;

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- drop trigger if exists rl_offers on public.offers;
-- drop trigger if exists rl_offer_replies on public.offer_replies;
-- drop trigger if exists rl_reports on public.reports;
-- drop trigger if exists rl_reviews on public.reviews;
-- drop trigger if exists rl_follows on public.follows;
-- drop trigger if exists rl_saved_requests on public.saved_requests;
-- drop trigger if exists rl_category_alerts on public.category_alerts;
-- drop trigger if exists rl_blocks on public.blocks;
-- drop function if exists public.enforce_user_rate_limit();
-- alter table public.offer_replies drop constraint if exists offer_replies_len;
-- alter table public.reports drop constraint if exists reports_reason_len;
-- =====================================================================
