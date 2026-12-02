-- =====================================================================
-- 0002 — search_terms: إزالة الكتابة المفتوحة + عدّاد عبر دالة محمية
-- المرحلة: A (آمنة قبل النشر — الواجهة الحالية تستدعي log_search_term أصلاً)
-- يعتمد على: 0001
-- ---------------------------------------------------------------------
-- المشكلة (مؤكد من pg_policies):
--   anyone_update_search_terms  UPDATE using(true)   → أي زائر يعدّل/يصفّر كل الصفوف
--   anyone_insert_search_terms  INSERT check(true)   → سبام كلمات تظهر في "الأكثر بحثاً"
--   log_search_term: SECURITY DEFINER بلا search_path ثابت، وبلا حدود للطول أو المعدل.
-- الإصلاح:
--   * حذف سياستي INSERT/UPDATE وسحب صلاحيات الكتابة من anon/authenticated.
--   * إبقاء SELECT العام (الواجهة تعرض الأكثر بحثاً).
--   * إعادة كتابة log_search_term: search_path='' + تطبيع + طول 2..60 + رفض الروابط/الوسوم
--     + حد 20 بحثاً/دقيقة لكل IP أو مستخدم + احتساب الكلمة نفسها مرة كل 10 دقائق لكل زائر.
--   * الدالة تتجاهل بصمت ما يتجاوز الحد (لا ترمي خطأ) حتى لا يتغير سلوك الواجهة.
-- ما الذي قد ينكسر:
--   * أي كود خارجي (غير index.html) يكتب مباشرة في search_terms عبر REST — لم أجد شيئاً في المستودع.
--   * إن كانت ترويسة x-forwarded-for غير متاحة سيُجمع كل الزوار في دلو 'unknown'
--     (20 بحثاً/دقيقة للجميع). اختبر private.client_ip() من الواجهة على مشروع النسخة أولاً.
--   * ON CONFLICT (term) يتطلب قيداً فريداً على term (الدالة الحالية تعتمد عليه، فهو موجود غالباً — محتمل).
-- الاختبار قبل التطبيق:
--   1) على مشروع النسخة: select public.log_search_term('تصميم شعار'); ثم
--      select * from public.search_terms where term='تصميم شعار';   → search_count=1
--   2) استدعِها مرة ثانية فوراً → يبقى 1 (احتساب مرة/10 دقائق).
--   3) بمفتاح anon عبر REST: PATCH /rest/v1/search_terms?term=eq.x  → يجب أن يفشل (401/403).
--   4) افتح الموقع وابحث: قائمة "الأكثر بحثاً" تظهر كما كانت.
-- =====================================================================

drop policy if exists anyone_update_search_terms on public.search_terms;
drop policy if exists anyone_insert_search_terms on public.search_terms;

revoke insert, update, delete, truncate on public.search_terms from anon, authenticated;

create or replace function public.log_search_term(p_term text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_term   text;
  v_client text;
begin
  v_term := lower(btrim(regexp_replace(coalesce(p_term, ''), '\s+', ' ', 'g')));
  if char_length(v_term) < 2 or char_length(v_term) > 60 then
    return;
  end if;
  if v_term ~ '[<>{}\[\]\\`"]' or v_term ~* '(https?:|www\.|@|\.com|\.net)' then
    return;
  end if;

  v_client := coalesce(auth.uid()::text, private.client_ip());

  if not private.hit_rate_limit('search:' || v_client, 20, 60) then
    return;
  end if;
  if not private.hit_rate_limit('search_term:' || md5(v_term || '|' || v_client), 1, 600) then
    return;
  end if;

  insert into public.search_terms as st (term, search_count, last_searched_at)
  values (v_term, 1, now())
  on conflict (term) do update
    set search_count = st.search_count + 1,
        last_searched_at = now();
end;
$$;

revoke all on function public.log_search_term(text) from public;
grant execute on function public.log_search_term(text) to anon, authenticated;

-- =====================================================================
-- ROLLBACK
-- ---------------------------------------------------------------------
-- create policy anyone_insert_search_terms on public.search_terms for insert to public with check (true);
-- create policy anyone_update_search_terms on public.search_terms for update to public using (true);
-- grant insert, update on public.search_terms to anon, authenticated;
-- create or replace function public.log_search_term(p_term text)
--  returns void language sql security definer as $f$
--   insert into public.search_terms (term, search_count, last_searched_at)
--   values (lower(trim(p_term)), 1, now())
--   on conflict (term) do update set search_count = search_terms.search_count + 1, last_searched_at = now();
-- $f$;
-- =====================================================================
