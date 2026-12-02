-- 0019 — تسلسل آمن بدلاً من العشوائي، يحافظ على الأرقام القائمة.
-- Q-F2: RETURNS trigger، لا اعتماد خاص سوى requests.ad_number؛ أرقام العرض القديمة تبقى.
-- ما قد ينكسر: الأرقام الجديدة 6 خانات أو أكثر. ينفّذ داخل معاملة.
-- اختبار: تعريف الدالة يستخدم nextval؛ التسلسل يبدأ أعلى من أقصى رقم في الجدولين.
lock table public.requests, public.requests_archive in share row exclusive mode;
create sequence if not exists public.ad_number_seq as integer start 100000;
do $$
declare v_next bigint; v_last bigint;
begin
 select greatest(100000,coalesce((select max(ad_number)::bigint+1 from public.requests),100000),
   coalesce((select max(ad_number)::bigint+1 from public.requests_archive),100000)) into v_next;
 select last_value into v_last from public.ad_number_seq;
 perform setval('public.ad_number_seq',greatest(v_next,v_last+1),false);
end $$;
create or replace function public.generate_ad_number()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.ad_number is null then new.ad_number := nextval('public.ad_number_seq'); end if;
 return new;
end $$;
revoke all on sequence public.ad_number_seq from public,anon,authenticated;
revoke all on function public.generate_ad_number() from public,anon,authenticated;
-- ROLLBACK: restore original function first, then drop the new sequence (no user table DROP).
