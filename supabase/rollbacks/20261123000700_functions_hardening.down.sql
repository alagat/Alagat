-- ROLLBACK لـ 20261123000700_functions_hardening.sql
-- يعيد النصوص الأصلية كما قُرئت من pg_proc بتاريخ 2026-11-23 (المسافات البادئة مبسّطة).

alter function public.check_duplicate_offer()              reset search_path;
alter function public.check_message_rate_limit()           reset search_path;
alter function public.check_request_rate_limit()           reset search_path;
alter function public.delete_auth_user_on_profile_delete() reset search_path;
alter function public.update_followers_count()             reset search_path;
alter function public.generate_ad_number()                 reset search_path;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer as $$
begin
  insert into public.profiles (id, username, full_name, avatar_letter)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'username', split_part(new.email, '@', 1)),
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    coalesce(substring(new.raw_user_meta_data->>'full_name' from 1 for 1), 'م')
  );
  return new;
end;
$$;
alter function public.handle_new_user() reset search_path;

drop function if exists public.archive_old_requests();
create function public.archive_old_requests()
returns void language plpgsql security definer as $$
begin
  insert into public.requests_archive
    select * from public.requests where created_at < now() - interval '30 days';
  delete from public.requests where created_at < now() - interval '30 days';
end;
$$;

create or replace function public.update_offers_count()
returns trigger language plpgsql security definer as $$
begin
  update public.requests
  set offers_count = (select count(*) from public.offers where request_id = new.request_id)
  where id = new.request_id;
  return new;
end;
$$;
alter function public.update_offers_count() reset search_path;

create or replace function public.update_provider_rating()
returns trigger language plpgsql security definer as $$
begin
  update public.profiles
    set rating = (select round(avg(rating)::numeric, 1) from public.reviews where provider_id = new.provider_id)
    where id = new.provider_id;
  return new;
end;
$$;
alter function public.update_provider_rating() reset search_path;

create or replace function public.increment_request_views(req_id bigint)
returns void language sql security definer as $$
  update public.requests set views_count = views_count + 1 where id = req_id;
$$;
alter function public.increment_request_views(bigint) reset search_path;

create or replace function public.get_hot_categories()
returns table(category text, cnt bigint) language sql stable as $$
  with weekly as (
    select r.category, count(*)::bigint as cnt from public.requests r
    where r.created_at >= now() - interval '7 days' group by r.category
  ), alltime as (
    select r.category, count(*)::bigint as cnt from public.requests r group by r.category
  ), ranked as (
    select category, cnt, 0 as grp from weekly
    union all
    select a.category, a.cnt, 1 as grp from alltime a
    where not exists (select 1 from weekly w where w.category = a.category)
  )
  select category, cnt from ranked order by grp, cnt desc limit 5;
$$;
alter function public.get_hot_categories() security invoker;
alter function public.get_hot_categories() reset search_path;
drop table if exists private.hot_categories_cache;

drop function if exists public.get_my_hidden_conversations();

-- إعادة EXECUTE الافتراضي
grant execute on function public.archive_old_requests()               to anon, authenticated;
grant execute on function public.delete_auth_user_on_profile_delete() to anon, authenticated;
grant execute on function public.handle_new_user()                    to anon, authenticated;
grant execute on function public.check_duplicate_offer()              to anon, authenticated;
grant execute on function public.check_message_rate_limit()           to anon, authenticated;
grant execute on function public.check_request_rate_limit()           to anon, authenticated;
grant execute on function public.update_followers_count()             to anon, authenticated;
grant execute on function public.update_offers_count()                to anon, authenticated;
grant execute on function public.update_provider_rating()             to anon, authenticated;
grant execute on function public.update_provider_rating(uuid)         to anon, authenticated;

drop trigger if exists on_offer_created on public.offers;
create trigger on_offer_created after insert on public.offers for each row execute function public.update_offers_count();
drop trigger if exists on_review_created on public.reviews;
create trigger on_review_created after insert on public.reviews for each row execute function public.update_provider_rating();
