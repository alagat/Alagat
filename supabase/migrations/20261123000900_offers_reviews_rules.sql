-- =====================================================================
-- 0009 — offers و reviews: قواعد الخادم
-- المرحلة: A (متوافقة مع الواجهة الحالية)
-- ---------------------------------------------------------------------
-- المشاكل (مؤكدة):
--   offers_update_by_request_owner_or_provider: المزوّد نفسه يستطيع تحديث عرضه إلى
--     status='accepted' (قبول ذاتي)، أو تغيير request_id/price بعد التقديم؛ وصاحب الطلب
--     يستطيع تعديل نص وسعر عرض غيره.
--   offers_insert: يكفي provider_id = auth.uid() → عرض على طلب مغلق أو على طلبي أنا.
--   reviews_insert: يكفي reviewer_id = auth.uid() → أي شخص يقيّم أي شخص بلا صفقة وبلا حد،
--     ولا قيد على rating (محتمل: لا يوجد CHECK — القيود لم تُقرأ؛ Q-C1) → تلاعب بالتقييم.
--     الواجهة نفسها تقول للمستخدم "يمكنك التقييم فقط بعد إتمام صفقة فعلية" (index.html ~4092)
--     أي أن النية موجودة لكنها غير مطبقة في القاعدة.
-- الإصلاح:
--   * UPDATE على offers لصاحب الطلب فقط، والمسموح تغييره هو status فقط (مشغّل)،
--     ولا يُسمح بقبول عرض ثانٍ على نفس الطلب.
--   * INSERT على offers: الطلب موجود ومفتوح، ومقدّم العرض ليس صاحب الطلب.
--   * INSERT على reviews: يوجد عرض مقبول بين الطرفين (بالاتجاهين كما في الواجهة)، ولا تقييم ذاتي.
--   * قيود NOT VALID: price > 0، rating بين 1 و5، أطوال النصوص.
-- ما الذي قد ينكسر:
--   * المزوّد لا يستطيع تعديل عرضه بعد إرساله (الواجهة لا تملك هذه الميزة أصلاً).
--   * لا يمكن تقديم عرض على طلب status ≠ 'open'، ولا على طلبك أنت.
--   * التقييم بلا صفقة مقبولة يُرفض (الواجهة تعرض الرسالة المناسبة أصلاً عند خطأ RLS).
-- الاختبار:
--   1) كمزوّد: PATCH offers?id=eq.<عرضي> {"status":"accepted"} → 0 صفوف.
--   2) كصاحب طلب: قبول عرض من الواجهة → ينجح؛ قبول عرض ثانٍ → يُرفض ONE_ACCEPTED.
--   3) تقييم مستخدم بلا صفقة → يُرفض؛ بعد قبول عرض → ينجح.
--   4) تقديم عرض على طلب مفتوح → ينجح، وعلى طلبك → يُرفض.
-- =====================================================================

-- ---------- offers: UPDATE ----------
drop policy if exists offers_update_by_request_owner_or_provider on public.offers;
create policy offers_update_by_request_owner on public.offers
  for update to authenticated
  using (exists (select 1 from public.requests r
                 where r.id = offers.request_id and r.user_id = (select auth.uid())))
  with check (exists (select 1 from public.requests r
                      where r.id = offers.request_id and r.user_id = (select auth.uid())));

create or replace function public.offers_guard_update()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user in ('authenticated', 'anon') then
    if new.request_id  is distinct from old.request_id
       or new.provider_id is distinct from old.provider_id
       or new.offer_text  is distinct from old.offer_text
       or new.price       is distinct from old.price
       or new.duration    is distinct from old.duration
       or new.phone       is distinct from old.phone
       or new.created_at  is distinct from old.created_at
    then
      raise exception 'PROTECTED_COLUMN: يمكن تغيير حالة العرض فقط' using errcode = '42501';
    end if;
  end if;
  if new.status = 'accepted' and old.status is distinct from 'accepted' then
    if exists (select 1 from public.offers o
               where o.request_id = new.request_id and o.status = 'accepted' and o.id <> new.id) then
      raise exception 'ONE_ACCEPTED: يوجد عرض مقبول مسبقاً على هذا الطلب' using errcode = '23505';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function public.offers_guard_update() from public, anon;

drop trigger if exists offers_guard_update on public.offers;
create trigger offers_guard_update
  before update on public.offers
  for each row execute function public.offers_guard_update();

-- ---------- offers: INSERT ----------
drop policy if exists offers_insert on public.offers;
create policy offers_insert on public.offers
  for insert to authenticated
  with check (
    provider_id = (select auth.uid())
    and exists (select 1 from public.requests r
                where r.id = offers.request_id
                  and r.status = 'open'
                  and r.user_id <> (select auth.uid()))
  );

alter table public.offers
  add constraint offers_price_range check (price > 0 and price <= 100000000) not valid,
  add constraint offers_text_len    check (char_length(offer_text) between 1 and 3000) not valid,
  add constraint offers_duration_len check (duration is null or char_length(duration) <= 80) not valid;

-- ---------- reviews: INSERT ----------
drop policy if exists reviews_insert on public.reviews;
create policy reviews_insert on public.reviews
  for insert to authenticated
  with check (
    reviewer_id = (select auth.uid())
    and provider_id is not null
    and provider_id <> (select auth.uid())
    and exists (
      select 1
      from public.offers o
      join public.requests r on r.id = o.request_id
      where o.status = 'accepted'
        and (
          (o.provider_id = reviews.provider_id and r.user_id = (select auth.uid()))   -- صاحب الطلب يقيّم المزوّد
          or (o.provider_id = (select auth.uid()) and r.user_id = reviews.provider_id) -- المزوّد يقيّم صاحب الطلب
        )
    )
  );

alter table public.reviews
  add constraint reviews_rating_range check (rating between 1 and 5) not valid,
  add constraint reviews_comment_len  check (comment is null or char_length(comment) <= 1000) not valid;

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- alter table public.reviews drop constraint if exists reviews_rating_range, drop constraint if exists reviews_comment_len;
-- drop policy if exists reviews_insert on public.reviews;
-- create policy reviews_insert on public.reviews for insert to public with check (auth.uid() = reviewer_id);
-- alter table public.offers drop constraint if exists offers_price_range,
--   drop constraint if exists offers_text_len, drop constraint if exists offers_duration_len;
-- drop policy if exists offers_insert on public.offers;
-- create policy offers_insert on public.offers for insert to public with check (auth.uid() = provider_id);
-- drop trigger if exists offers_guard_update on public.offers;
-- drop function if exists public.offers_guard_update();
-- drop policy if exists offers_update_by_request_owner on public.offers;
-- create policy offers_update_by_request_owner_or_provider on public.offers for update to public
--   using ((auth.uid() = provider_id) or (auth.uid() = (select requests.user_id from requests where requests.id = offers.request_id)))
--   with check ((auth.uid() = provider_id) or (auth.uid() = (select requests.user_id from requests where requests.id = offers.request_id)));
-- =====================================================================
