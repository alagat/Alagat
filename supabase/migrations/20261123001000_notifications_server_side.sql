-- =====================================================================
-- 0010 — إنشاء الإشعارات على الخادم (مشغّلات) بدل المتصفح
-- المرحلة: A — ثم انشر الواجهة الجديدة فوراً (التي أزالت الإدراج من المتصفح)، ثم 0017.
-- ---------------------------------------------------------------------
-- المشكلة (مؤكد):
--   notifications_insert  to authenticated  check(true)
--   → أي مستخدم يرسل إشعاراً بأي عنوان/نص لأي مستخدم (تصيّد: "حسابك موقوف، ادخل هنا...").
--   والمتصفح يقرأ category_alerts لكل المستخدمين (سياسة "read alerts" true) ليُرسل
--   إشعارات الفئة، أي أن قائمة اهتمامات كل مستخدم مكشوفة لأي مسجّل.
--   والعمل الثقيل (حتى 2000 إدراج) يجري من جوال الناشر.
-- الإصلاح: مشغّلات AFTER INSERT/UPDATE تُنشئ نفس الإشعارات بنفس النصوص الحالية حرفياً:
--   offers  INSERT           → صاحب الطلب: type 'offer'
--   offers  UPDATE→accepted  → المزوّد:    type 'offer_accepted' (related_id = offer.id)
--   messages INSERT          → المستلم:    type 'msgs'
--   reviews INSERT           → المُقيَّم:   type 'review'
--   requests INSERT          → مشتركو الفئة (حد 2000، باستثناء الناشر): type 'category_alert'
-- ما الذي قد ينكسر:
--   * بين تطبيق هذا الملف ونشر الواجهة الجديدة ستصل إشعارات مكررة (المتصفح + المشغّل).
--     قلّل النافذة: طبّق ثم انشر خلال دقائق.
--   * نشر طلب في فئة لها آلاف المشتركين يصبح أبطأ بعشرات الملّي ثانية (الإدراج داخل المعاملة).
--     للحجم الكبير انظر "الطوابير" في التقرير (pgmq / Edge Function).
-- الاختبار:
--   1) قدّم عرضاً → يصل إشعار لصاحب الطلب بنفس النص السابق.
--   2) اقبل عرضاً → يصل إشعار للمزوّد. 3) أرسل رسالة ونصاً ومرفقاً → إشعار للمستلم.
--   4) قيّم → إشعار. 5) اشترك بفئة من حساب آخر وانشر طلباً فيها → إشعار category_alert.
-- =====================================================================

create or replace function public.notify_on_offer_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_owner uuid; v_title text;
begin
  select r.user_id, r.title into v_owner, v_title from public.requests r where r.id = new.request_id;
  if v_owner is not null and v_owner is distinct from new.provider_id then
    insert into public.notifications (user_id, type, title, body, is_read, related_id)
    values (v_owner, 'offer', 'عرض جديد على طلبك',
            'قدّم شخص عرضاً على طلبك «' || coalesce(v_title, '') || '»', false, new.request_id);
  end if;
  return new;
end; $$;

create or replace function public.notify_on_offer_accepted()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status = 'accepted' and old.status is distinct from 'accepted' and new.provider_id is not null then
    insert into public.notifications (user_id, type, title, body, is_read, related_id)
    values (new.provider_id, 'offer_accepted', 'تم قبول عرضك! 🎉',
            'وافق صاحب الطلب على عرضك، تواصل معه لإتمام التفاصيل', false, new.id);
  end if;
  return new;
end; $$;

create or replace function public.notify_on_message_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.receiver_id is not null and new.receiver_id is distinct from new.sender_id then
    insert into public.notifications (user_id, type, title, body, is_read)
    values (new.receiver_id, 'msgs', 'رسالة جديدة',
            case when new.attachment_url is not null then 'أرسل لك شخص ملفاً'
                 else 'أرسل لك شخص رسالة جديدة' end,
            false);
  end if;
  return new;
end; $$;

create or replace function public.notify_on_review_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.provider_id is not null then
    insert into public.notifications (user_id, type, title, body, is_read)
    values (new.provider_id, 'review', 'تقييم جديد',
            case when nullif(btrim(coalesce(new.comment, '')), '') is not null
                 then 'علّق شخص على ملفك: «' || new.comment || '»'
                 else 'قيّمك شخص بـ ' || coalesce(new.rating, 0) || ' نجوم' end,
            false);
  end if;
  return new;
end; $$;

create or replace function public.notify_on_request_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.category is null then return new; end if;
  insert into public.notifications (user_id, type, title, body, is_read, related_id)
  select ca.user_id, 'category_alert', 'طلب جديد بفئة «' || new.category || '»', new.title, false, new.id
  from public.category_alerts ca
  where ca.category = new.category
    and ca.user_id is distinct from new.user_id
  limit 2000;
  return new;
end; $$;

revoke all on function public.notify_on_offer_insert()    from public, anon, authenticated;
revoke all on function public.notify_on_offer_accepted()  from public, anon, authenticated;
revoke all on function public.notify_on_message_insert()  from public, anon, authenticated;
revoke all on function public.notify_on_review_insert()   from public, anon, authenticated;
revoke all on function public.notify_on_request_insert()  from public, anon, authenticated;

drop trigger if exists notify_on_offer_insert   on public.offers;
drop trigger if exists notify_on_offer_accepted on public.offers;
drop trigger if exists notify_on_message_insert on public.messages;
drop trigger if exists notify_on_review_insert  on public.reviews;
drop trigger if exists notify_on_request_insert on public.requests;

create trigger notify_on_offer_insert   after insert on public.offers   for each row execute function public.notify_on_offer_insert();
create trigger notify_on_offer_accepted after update of status on public.offers for each row execute function public.notify_on_offer_accepted();
create trigger notify_on_message_insert after insert on public.messages for each row execute function public.notify_on_message_insert();
create trigger notify_on_review_insert  after insert on public.reviews  for each row execute function public.notify_on_review_insert();
create trigger notify_on_request_insert after insert on public.requests for each row execute function public.notify_on_request_insert();

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- drop trigger if exists notify_on_offer_insert   on public.offers;
-- drop trigger if exists notify_on_offer_accepted on public.offers;
-- drop trigger if exists notify_on_message_insert on public.messages;
-- drop trigger if exists notify_on_review_insert  on public.reviews;
-- drop trigger if exists notify_on_request_insert on public.requests;
-- drop function if exists public.notify_on_offer_insert();
-- drop function if exists public.notify_on_offer_accepted();
-- drop function if exists public.notify_on_message_insert();
-- drop function if exists public.notify_on_review_insert();
-- drop function if exists public.notify_on_request_insert();
-- -- ثم أعد نشر الواجهة السابقة (التي تُنشئ الإشعارات من المتصفح) — commit: feat(client): server-side notifications
-- =====================================================================
