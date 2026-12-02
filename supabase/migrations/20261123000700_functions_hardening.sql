-- =====================================================================
-- 0007 — تقوية الدوال: search_path ثابت، صلاحيات EXECUTE محدودة، إصلاح أخطاء منطقية
-- المرحلة: A
-- يعتمد على: 0001
-- ---------------------------------------------------------------------
-- ما رأيته (مؤكد من pg_proc): كل الدوال التالية SECURITY DEFINER بلا search_path
-- ومنح EXECUTE لـ anon و authenticated (الافتراضي):
--   archive_old_requests, check_duplicate_offer, check_message_rate_limit,
--   check_request_rate_limit, delete_auth_user_on_profile_delete, handle_new_user,
--   increment_request_views, update_followers_count, update_offers_count,
--   update_provider_rating() [trigger]
-- إصلاحات منطقية (مؤكدة من نص الدوال وأعمدة الجداول):
--   1) archive_old_requests: `insert into requests_archive select * from requests`
--      — requests فيها 21 عموداً و requests_archive فيها 19 (لا title_en/description_en)
--      → الدالة تفشل دائماً بخطأ عدد الأعمدة. وأي زائر (anon) يستطيع استدعاءها عبر RPC.
--      الإصلاح: أعمدة صريحة + دفعات 2000 صف + EXECUTE لـ service_role فقط.
--   2) update_offers_count: تستخدم NEW فقط؛ إن كان المشغّل مربوطاً بـ DELETE (غير معروف —
--      استعلام المشغّلات فشل) فلن ينقص العدّاد عند حذف عرض. الإصلاح يدعم INSERT/UPDATE/DELETE.
--   3) update_provider_rating() [trigger]: تستخدم NEW فقط وتُرجع NULL إن لم تبقَ تقييمات.
--   4) increment_request_views: أي زائر يضخّم المشاهدات بلا حد → حد مرة/10 دقائق لكل زائر لكل طلب.
--   5) get_hot_categories: تمسح جدول requests كاملاً مرتين في كل تحميل صفحة → ذاكرة مؤقتة 10 دقائق.
--   6) دالة جديدة get_my_hidden_conversations() تمهيداً لإخفاء العمود عن العامة (0016).
-- ما الذي قد ينكسر:
--   * أي استدعاء لـ archive_old_requests من الواجهة/جدولة بدور anon سيفشل (لم أجده في الكود؛
--     الجدولة غير معروفة — pg_cron غير مثبّت حسب خطأ الاستعلام الأخير).
--   * عدّاد المشاهدات سيزيد أبطأ (مرة لكل زائر لكل 10 دقائق بدل كل فتح).
--   * "الأكثر طلباً" قد يتأخر حتى 10 دقائق في التحديث.
-- الاختبار (مشروع نسخة):
--   select proname, proconfig from pg_proc where pronamespace='public'::regnamespace and prosecdef;
--     → كل الدوال لها search_path.
--   select public.archive_old_requests();  (كـ postgres) → لا خطأ.
--   انشر طلباً/عرضاً/تقييماً/متابعة → العدادات تتحدث كما قبل. احذف عرضاً → offers_count ينقص.
-- =====================================================================

-- ---------- search_path ثابت للدوال التي لا نعيد كتابتها ----------
alter function public.check_duplicate_offer()              set search_path = public, pg_temp;
alter function public.check_message_rate_limit()           set search_path = public, pg_temp;
alter function public.check_request_rate_limit()           set search_path = public, pg_temp;
alter function public.delete_auth_user_on_profile_delete() set search_path = public, auth, pg_temp;
alter function public.update_followers_count()             set search_path = public, pg_temp;
alter function public.generate_ad_number()                 set search_path = public, pg_temp;
alter function public.get_hot_categories()                 set search_path = public, pg_temp;

-- ---------- handle_new_user: search_path + قصّ القيم القادمة من metadata (يتحكم بها العميل) ----------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, username, full_name, avatar_letter)
  values (
    new.id,
    left(coalesce(nullif(btrim(new.raw_user_meta_data->>'username'), ''), split_part(new.email, '@', 1)), 40),
    left(coalesce(new.raw_user_meta_data->>'full_name', ''), 80),
    coalesce(substring(new.raw_user_meta_data->>'full_name' from 1 for 1), 'م')
  );
  return new;
end;
$$;

-- ---------- archive_old_requests: أعمدة صريحة + دفعات ----------
-- نوع الإرجاع يتغير من void إلى integer؛ create or replace لا يسمح بذلك فنحذفها أولاً.
drop function if exists public.archive_old_requests();
create or replace function public.archive_old_requests()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare v_moved integer;
begin
  with victims as (
    select id from public.requests
    where created_at < now() - interval '30 days'
    order by created_at
    limit 2000
    for update skip locked
  ), moved as (
    insert into public.requests_archive (
      id, user_id, title, description, category, budget_min, budget_max, budget_text,
      duration, work_type, is_urgent, offers_count, status, created_at, media_urls,
      ad_number, city, contact_phone, views_count)
    select r.id, r.user_id, r.title, r.description, r.category, r.budget_min, r.budget_max, r.budget_text,
           r.duration, r.work_type, r.is_urgent, r.offers_count, r.status, r.created_at, r.media_urls,
           r.ad_number, r.city, r.contact_phone, r.views_count
    from public.requests r join victims v on v.id = r.id
    on conflict do nothing
    returning id
  )
  select count(*) into v_moved from moved;
  -- نسخة أرشيفية فقط: لا DELETE على requests، التزاماً بالقاعدة الثابتة.
  return v_moved;
end;
$$;

-- ---------- update_offers_count: يدعم الحذف والتعديل ----------
create or replace function public.update_offers_count()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare v_req bigint;
begin
  if tg_op = 'DELETE' then
    v_req := old.request_id;
  else
    v_req := new.request_id;
  end if;
  update public.requests
     set offers_count = (select count(*) from public.offers where request_id = v_req)
   where id = v_req;
  if tg_op = 'UPDATE' and old.request_id is distinct from new.request_id then
    update public.requests
       set offers_count = (select count(*) from public.offers where request_id = old.request_id)
     where id = old.request_id;
  end if;
  return coalesce(new, old);
end;
$$;

-- ---------- update_provider_rating() [trigger]: يدعم الحذف ----------
create or replace function public.update_provider_rating()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare v_provider uuid;
begin
  v_provider := case when tg_op = 'DELETE' then old.provider_id else new.provider_id end;
  update public.profiles
     set rating = coalesce((select round(avg(rating)::numeric, 1)
                            from public.reviews where provider_id = v_provider), 0)
   where id = v_provider;
  return coalesce(new, old);
end;
$$;

-- ---------- increment_request_views: حد لكل زائر ----------
create or replace function public.increment_request_views(req_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if req_id is null then return; end if;
  if not private.hit_rate_limit(
       'views:' || req_id || ':' || coalesce(auth.uid()::text, private.client_ip()), 1, 600) then
    return;
  end if;
  if not private.hit_rate_limit('views_any:' || coalesce(auth.uid()::text, private.client_ip()), 120, 60) then
    return;
  end if;
  update public.requests set views_count = views_count + 1 where id = req_id;
end;
$$;

-- ---------- get_hot_categories: ذاكرة مؤقتة 10 دقائق ----------
create table if not exists private.hot_categories_cache (
  id          smallint primary key default 1 check (id = 1),
  computed_at timestamptz not null,
  payload     jsonb not null
);
revoke all on private.hot_categories_cache from public, anon, authenticated;

create or replace function public.get_hot_categories()
returns table(category text, cnt bigint)
language plpgsql
security definer
set search_path = ''
as $$
declare v_payload jsonb;
begin
  select c.payload into v_payload
  from private.hot_categories_cache c
  where c.id = 1 and c.computed_at > now() - interval '10 minutes';

  if v_payload is null and pg_try_advisory_xact_lock(hashtext('get_hot_categories')) then
    with weekly as (
      select r.category, count(*)::bigint as cnt
      from public.requests r
      where r.created_at >= now() - interval '7 days'
      group by r.category
    ), alltime as (
      select r.category, count(*)::bigint as cnt
      from public.requests r
      group by r.category
    ), ranked as (
      select w.category, w.cnt, 0 as grp from weekly w
      union all
      select a.category, a.cnt, 1 as grp from alltime a
      where not exists (select 1 from weekly w where w.category = a.category)
    )
    select coalesce(jsonb_agg(jsonb_build_object('category', x.category, 'cnt', x.cnt)
                              order by x.grp, x.cnt desc), '[]'::jsonb)
      into v_payload
    from (select * from ranked order by grp, cnt desc limit 5) x;

    insert into private.hot_categories_cache (id, computed_at, payload)
    values (1, now(), v_payload)
    on conflict (id) do update set computed_at = excluded.computed_at, payload = excluded.payload;
  end if;

  if v_payload is null then
    select c.payload into v_payload from private.hot_categories_cache c where c.id = 1;
  end if;

  return query
    select (e->>'category')::text, (e->>'cnt')::bigint
    from jsonb_array_elements(coalesce(v_payload, '[]'::jsonb)) e;
end;
$$;

-- ---------- دالة جديدة: قائمة المحادثات المخفية للمستخدم الحالي ----------
create or replace function public.get_my_hidden_conversations()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select p.hidden_conversations from public.profiles p where p.id = auth.uid()), '[]'::jsonb);
$$;

-- ---------- صلاحيات EXECUTE ----------
revoke all on function public.archive_old_requests()               from public, anon, authenticated;
grant execute on function public.archive_old_requests()            to service_role;
revoke all on function public.delete_auth_user_on_profile_delete() from public, anon, authenticated;
revoke all on function public.handle_new_user()                    from public, anon, authenticated;
revoke all on function public.check_duplicate_offer()              from public, anon, authenticated;
revoke all on function public.check_message_rate_limit()           from public, anon, authenticated;
revoke all on function public.check_request_rate_limit()           from public, anon, authenticated;
revoke all on function public.update_followers_count()             from public, anon, authenticated;
revoke all on function public.update_offers_count()                from public, anon, authenticated;
revoke all on function public.update_provider_rating()             from public, anon, authenticated;
-- update_provider_rating(uuid) تستدعيها الواجهة بعد التقييم (index.html ~4102): للمسجلين فقط
revoke all on function public.update_provider_rating(uuid)         from public, anon;
grant execute on function public.update_provider_rating(uuid)      to authenticated;
revoke all on function public.increment_request_views(bigint)      from public;
grant execute on function public.increment_request_views(bigint)   to anon, authenticated;
revoke all on function public.get_hot_categories()                 from public;
grant execute on function public.get_hot_categories()              to anon, authenticated;
revoke all on function public.get_my_hidden_conversations()        from public, anon;
grant execute on function public.get_my_hidden_conversations()     to authenticated;

-- =====================================================================
-- ROLLBACK: انظر supabase/rollbacks/20261123000700_functions_hardening.down.sql
-- (يحتوي النصوص الأصلية الكاملة للدوال كما قرأتها من pg_proc)
-- =====================================================================

-- Q-T1: المشغلات القديمة INSERT فقط؛ نربط معالجة UPDATE/DELETE الفعلية.
drop trigger if exists on_offer_created on public.offers;
create trigger on_offer_created after insert or delete or update of request_id on public.offers
 for each row execute function public.update_offers_count();
drop trigger if exists on_review_created on public.reviews;
create trigger on_review_created after insert or delete or update of rating, provider_id on public.reviews
 for each row execute function public.update_provider_rating();
