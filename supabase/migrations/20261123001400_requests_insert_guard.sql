-- =====================================================================
-- 0014 — حماية إدراج requests: العدّادات والحالة لا يحددها المستخدم
-- المرحلة: A
-- المشكلة (مؤكد من سياسة insert + أعمدة الجدول): سياسة الإدراج تفحص user_id فقط، فيستطيع المستخدم
--   عبر REST مباشرة إدراج طلب بـ views_count/offers_count مضخّمة، status='closed'/غيره، أو created_at مستقبلي
--   (يبقى أعلى القائمة)، أو media/نصوص ضخمة (طُبّقت حدود الطول في 0008).
-- الإصلاح: مشغّل BEFORE INSERT (SECURITY INVOKER) يفرض للمستخدمين authenticated/anon:
--   offers_count=0, views_count=0, status='open', created_at=now(), title_en/description_en=null.
--   لا يمسّ is_urgent (ميزة "تفضيل" مجانية حالياً — قرار منتج في التقرير).
-- ما الذي قد ينكسر: أي كود يُدرج طلباً بحالة غير 'open' (لم أجد في الواجهة). الواجهة لا تمرّر هذه الأعمدة.
-- الاختبار: أدرج عبر REST طلباً بـ views_count=999 و status='x' → يُخزَّن 0 و 'open'.
-- =====================================================================
create or replace function public.requests_guard_insert()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user in ('authenticated', 'anon') then
    new.offers_count := 0;
    new.views_count := 0;
    new.status := 'open';
    new.created_at := now();
    new.title_en := null;
    new.description_en := null;
  end if;
  return new;
end;
$$;
drop trigger if exists requests_guard_insert on public.requests;
create trigger requests_guard_insert before insert on public.requests
  for each row execute function public.requests_guard_insert();

-- ROLLBACK
-- drop trigger if exists requests_guard_insert on public.requests;
-- drop function if exists public.requests_guard_insert();
