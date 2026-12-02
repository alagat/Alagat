-- =====================================================================
-- 0008 — requests: منطق الخادم (تجديد الإعلان، إبطال الترجمة، قيود المدخلات)
-- المرحلة: A (إضافية؛ لا تسحب أي صلاحية — السحب في 0014 بعد نشر الواجهة)
-- يعتمد على: 0001
-- ---------------------------------------------------------------------
-- المشاكل (مؤكدة من الكود والسياسات):
--   * requests_update: using(auth.uid() = user_id) بلا WITH CHECK ولا تقييد أعمدة
--     → المالك يغيّر offers_count / views_count / ad_number / title_en / user_id(!) / created_at.
--   * زر "تحديث الإعلان" (index.html ~2185) يكتب created_at من المتصفح، ومهلة الـ24 ساعة
--     محسوبة في الواجهة فقط → يمكن رفع الإعلان كل ثانية أو وضع تاريخ مستقبلي ليبقى أولاً دائماً.
--   * الترجمة المخزنة (title_en/description_en) لا تُبطل عند تعديل العنوان/الوصف
--     → الزائر الإنجليزي يرى نصاً قديماً (وقد يكون مختلفاً عمداً).
--   * لا حدود لطول الحقول ولا لعدد/صيغة media_urls (مدخل XSS؛ انظر 0012 والواجهة).
-- الإصلاح:
--   * public.bump_request(id): يتحقق من المالك ومهلة 24 ساعة على الخادم، ويضبط created_at=now().
--   * مشغّل BEFORE UPDATE: يمنع تغيير الأعمدة المحمية من غير service_role، ويُبطل الترجمة.
--   * قيود طول NOT VALID (لا تفحص القديم).
-- ما الذي قد ينكسر:
--   * الواجهة الحالية (قبل النشر) تحدّث created_at مباشرة للتجديد → المشغّل سيرفض ذلك
--     برسالة BUMP_USE_RPC. لذلك: انشر الواجهة الجديدة (التي تستدعي bump_request) مباشرة
--     بعد تطبيق هذا الملف، أو طبّقه بعد النشر. باقي التعديلات (عنوان/وصف/صور/هاتف/is_urgent) تعمل.
--   * القيم الأطول من الحدود سترفض عند الإدراج/التعديل الجديد:
--       title ≤ 200، description ≤ 5000، category ≤ 80، city ≤ 80، budget_text ≤ 80،
--       duration ≤ 80، work_type ≤ 40، contact_phone ≤ 25. (حدود الواجهة الحالية غير محددة — غير معروف
--       إن وُجدت قيم أطول؛ شغّل Q-D1 في review-queries.sql قبل التطبيق).
-- الاختبار:
--   1) كمالك: select public.bump_request(<id>);  مرتين → الثانية ترمي BUMP_COOLDOWN.
--   2) كمالك: PATCH requests?id=eq.<id> {"offers_count":999} → يُرفض PROTECTED_COLUMN.
--   3) عدّل العنوان → title_en يصبح null.
--   4) الواجهة: تعديل طلب، تفضيل طلب، تجديد طلب (بعد النشر)، نشر طلب جديد.
-- =====================================================================

-- ---------- التجديد على الخادم ----------
create or replace function public.bump_request(p_request_id bigint)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner   uuid;
  v_created timestamptz;
  v_now     timestamptz := now();
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;
  select user_id, created_at into v_owner, v_created
  from public.requests where id = p_request_id for update;
  if v_owner is null or v_owner <> auth.uid() then
    raise exception 'NOT_OWNER' using errcode = '42501';
  end if;
  if v_created > v_now - interval '24 hours' then
    raise exception 'BUMP_COOLDOWN: يمكنك تحديث الإعلان مرة كل 24 ساعة' using errcode = 'P0001';
  end if;
  -- الدالة SECURITY DEFINER → current_user داخلها = postgres، فيسمح المشغّل بتغيير created_at
  update public.requests set created_at = v_now where id = p_request_id;
  return v_now;
end;
$$;
revoke all on function public.bump_request(bigint) from public, anon;
grant execute on function public.bump_request(bigint) to authenticated;

-- ---------- حماية الأعمدة + إبطال الترجمة ----------
-- SECURITY INVOKER عمداً: current_user يعكس المستدعي الحقيقي
--   authenticated/anon  ← طلب مباشر من المتصفح عبر REST
--   postgres            ← من داخل دوال SECURITY DEFINER (عدّادات، bump_request)
--   service_role        ← دوال Vercel بمفتاح الخدمة
create or replace function public.requests_guard_update()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user in ('authenticated', 'anon') then
    if new.user_id      is distinct from old.user_id
       or new.ad_number    is distinct from old.ad_number
       or new.offers_count is distinct from old.offers_count
       or new.views_count  is distinct from old.views_count
       or new.title_en       is distinct from old.title_en
       or new.description_en is distinct from old.description_en
    then
      raise exception 'PROTECTED_COLUMN: لا يمكن تعديل هذا الحقل' using errcode = '42501';
    end if;
    if new.created_at is distinct from old.created_at then
      raise exception 'BUMP_USE_RPC: استخدم bump_request' using errcode = '42501';
    end if;
  end if;

  if new.title is distinct from old.title or new.description is distinct from old.description then
    new.title_en := null;
    new.description_en := null;
  end if;
  return new;
end;
$$;
-- دالة مشغّل SECURITY INVOKER: لا يلزم EXECUTE للمستدعي في Postgres لمشغّلات الصفوف،
-- لكن نحصر الاستدعاء المباشر عبر RPC (PostgREST لا يعرض دوال trigger أصلاً).
revoke all on function public.requests_guard_update() from public, anon;

drop trigger if exists requests_guard_update on public.requests;
create trigger requests_guard_update
  before update on public.requests
  for each row execute function public.requests_guard_update();

-- update_offers_count و increment_request_views و bump_request: SECURITY DEFINER بمالك postgres
-- → current_user = postgres → تتجاوز الحماية تلقائياً. (يجب التأكد أن مالكها postgres: Q-F1)

-- ---------- قيود المدخلات (NOT VALID) ----------
-- لم أضف قيداً على قيم status لأن القيم المستخدمة فعلياً غير معروفة لي
-- (الكود يستخدم 'open' و 'accepted'؛ شغّل Q-D2 لمعرفة البقية).
alter table public.requests
  add constraint requests_title_len       check (char_length(title) between 1 and 200) not valid,
  add constraint requests_description_len check (description   is null or char_length(description)   <= 5000) not valid,
  add constraint requests_category_len    check (char_length(category) <= 80) not valid,
  add constraint requests_city_len        check (city          is null or char_length(city)          <= 80) not valid,
  add constraint requests_budget_text_len check (budget_text   is null or char_length(budget_text)   <= 80) not valid,
  add constraint requests_duration_len    check (duration      is null or char_length(duration)      <= 80) not valid,
  add constraint requests_work_type_len   check (work_type     is null or char_length(work_type)     <= 40) not valid,
  add constraint requests_phone_len       check (contact_phone is null or char_length(contact_phone) <= 25) not valid;

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- drop trigger if exists requests_guard_update on public.requests;
-- drop function if exists public.requests_guard_update();
-- drop function if exists public.bump_request(bigint);
-- alter table public.requests
--   drop constraint if exists requests_title_len,
--   drop constraint if exists requests_description_len,
--   drop constraint if exists requests_category_len,
--   drop constraint if exists requests_city_len,
--   drop constraint if exists requests_budget_text_len,
--   drop constraint if exists requests_duration_len,
--   drop constraint if exists requests_work_type_len,
--   drop constraint if exists requests_phone_len;
-- =====================================================================
