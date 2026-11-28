-- Rollback for 20261123000900_offers_reviews_rules
-- راجع الملف الأصلي قبل التشغيل؛ الأسطر التي تحتوي "..." أو تعليقات تحتاج استكمالاً يدوياً.
alter table public.reviews drop constraint if exists reviews_rating_range, drop constraint if exists reviews_comment_len;
drop policy if exists reviews_insert on public.reviews;
create policy reviews_insert on public.reviews for insert to public with check (auth.uid() = reviewer_id);
alter table public.offers drop constraint if exists offers_price_range,
  drop constraint if exists offers_text_len, drop constraint if exists offers_duration_len;
drop policy if exists offers_insert on public.offers;
create policy offers_insert on public.offers for insert to public with check (auth.uid() = provider_id);
drop trigger if exists offers_guard_update on public.offers;
drop function if exists public.offers_guard_update();
drop policy if exists offers_update_by_request_owner on public.offers;
create policy offers_update_by_request_owner_or_provider on public.offers for update to public
  using ((auth.uid() = provider_id) or (auth.uid() = (select requests.user_id from requests where requests.id = offers.request_id)))
  with check ((auth.uid() = provider_id) or (auth.uid() = (select requests.user_id from requests where requests.id = offers.request_id)));
